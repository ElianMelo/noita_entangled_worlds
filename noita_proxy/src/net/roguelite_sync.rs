//! Keeps the upgrade tree the same for everyone. The host has the save file, and is the only one who changes it.

use std::{path::PathBuf, sync::atomic::Ordering};

use rustc_hash::FxHashSet;
use tangled::Reliability;
use tracing::info;

use super::{
    NetInnerState, NetManager, RunInfo, messages::NetMsg, omni::OmniPeerId, ws_encode_proxy,
};
use crate::{
    DefaultSettings, GameSettings,
    roguelite::{Earned, Levels, Progress, Reset, Roguelite, RogueliteRun, values_for_mod},
};

/// Names of levels come from other players.
const MAX_LEVEL_NAME_LEN: usize = 64;

pub(crate) fn is_enabled(settings: &GameSettings) -> bool {
    settings
        .roguelite
        .unwrap_or(DefaultSettings::default().roguelite)
}

impl NetManager {
    /// Loads the tree, has to be called by the host before others can join.
    pub(crate) fn host_roguelite(&self, save_path: PathBuf) {
        let roguelite = Roguelite::load(save_path);
        let save_state = &self.init_settings.save_state;
        let continues_run = save_state.load::<RunInfo>().is_some();
        let run_levels = if continues_run {
            save_state.load().map(|run: RogueliteRun| run.levels)
        } else {
            None
        };
        self.settings.lock().unwrap().roguelite_levels =
            run_levels.unwrap_or_else(|| roguelite.progress.levels.clone());
        self.roguelite_run_started
            .store(continues_run, Ordering::SeqCst);
        *self.roguelite.lock().unwrap() = roguelite;
    }

    pub(crate) fn is_roguelite_enabled(&self) -> bool {
        is_enabled(&self.settings.lock().unwrap())
    }

    /// Everything the lobby needs to show the tree: is it on, the progress, and upgrades that work in this run.
    pub(crate) fn roguelite_view(&self) -> (bool, Progress, Levels) {
        let settings = self.settings.lock().unwrap();
        let progress = self.roguelite.lock().unwrap().progress.clone();
        (
            is_enabled(&settings),
            progress,
            settings.roguelite_levels.clone(),
        )
    }

    pub(crate) fn buy_upgrade(&self, id: &str) -> bool {
        self.change_roguelite(|roguelite| roguelite.buy(id))
    }

    pub(crate) fn reset_upgrades(&self, reset: Reset) -> bool {
        self.change_roguelite(|roguelite| roguelite.reset(reset))
    }

    /// `change` returns `false` if it didn't do anything.
    fn change_roguelite(&self, change: impl FnOnce(&mut Roguelite) -> bool) -> bool {
        if !self.is_host() {
            return false;
        }
        {
            let mut settings = self.settings.lock().unwrap();
            let mut roguelite = self.roguelite.lock().unwrap();
            if !change(&mut roguelite) {
                return false;
            }
            if !self.roguelite_run_started.load(Ordering::SeqCst) {
                settings.roguelite_levels = roguelite.progress.levels.clone();
            }
        }
        self.publish_roguelite(0);
        true
    }

    /// Unlike other settings, this one can still be changed for the current run if nobody has started it yet.
    pub(crate) fn set_roguelite_enabled(&self, enabled: Option<bool>) {
        self.pending_settings.lock().unwrap().roguelite = enabled;
        if !self.is_host() || self.roguelite_run_started.load(Ordering::SeqCst) {
            return;
        }
        let was_enabled = {
            let mut settings = self.settings.lock().unwrap();
            let was_enabled = is_enabled(&settings);
            settings.roguelite = enabled;
            was_enabled != is_enabled(&settings)
        };
        if was_enabled {
            self.publish_roguelite(0);
        }
    }

    pub(super) fn roguelite_state(&self, gained: u32) -> NetMsg {
        let (enabled, progress, run_levels) = self.roguelite_view();
        NetMsg::RogueliteState {
            enabled,
            progress,
            run_levels,
            gained,
        }
    }

    fn publish_roguelite(&self, gained: u32) {
        let _sending = self.roguelite_sending.lock().unwrap();
        let msg = self.roguelite_state(gained);
        self.broadcast(&msg, Reliability::Reliable);
        // The host's game shows coins too.
        self.send(self.peer.my_id(), &msg, Reliability::Reliable);
    }

    pub(super) fn handle_roguelite_state(
        &self,
        state: &mut NetInnerState,
        src: OmniPeerId,
        enabled: bool,
        progress: Progress,
        run_levels: Levels,
        gained: u32,
    ) {
        if src != self.peer.host_id() {
            return;
        }
        state.try_ms_write(&ws_encode_proxy(
            "roguelite_coins",
            format!("{} {gained}", progress.coins),
        ));
        if !self.is_host() {
            let mut settings = self.settings.lock().unwrap();
            settings.roguelite = Some(enabled);
            settings.roguelite_levels = run_levels;
            self.roguelite.lock().unwrap().progress = progress;
        }
    }

    pub(super) fn handle_roguelite_earned(&self, flags: &mut FxHashSet<String>, earned: Earned) {
        if !self.is_host() {
            return;
        }
        let settings = self.settings.lock().unwrap();
        if !is_enabled(&settings) {
            return;
        }
        // Everyone reports levels, and flags are cleared with the run.
        if let Earned::Level(name) = &earned
            && (name.len() > MAX_LEVEL_NAME_LEN || !flags.insert(format!("roguelite_level {name}")))
        {
            return;
        }
        self.roguelite
            .lock()
            .unwrap()
            .earn(&earned, &settings.roguelite_levels);
    }

    /// Has to be called before reading the settings that are sent to the mod.
    pub(super) fn roguelite_noita_connected(&self) {
        if self.is_host() {
            self.lock_roguelite_run();
        } else {
            self.send(
                self.peer.host_id(),
                &NetMsg::RogueliteRunStarted,
                Reliability::Reliable,
            );
        }
    }

    pub(super) fn lock_roguelite_run(&self) {
        if !self.roguelite_run_started.swap(true, Ordering::SeqCst) {
            info!("The run has started, new upgrades will work in the next one");
        }
        let levels = self.settings.lock().unwrap().roguelite_levels.clone();
        // Does nothing until the host's game connects, there is no run to continue before that.
        self.init_settings.save_state.save(&RogueliteRun { levels });
    }

    pub(super) fn send_roguelite_options(
        &self,
        state: &mut NetInnerState,
        settings: &GameSettings,
    ) {
        let enabled = is_enabled(settings);
        state.try_ws_write_option("roguelite", enabled);
        if enabled {
            let coins = self.roguelite.lock().unwrap().progress.coins;
            state.try_ws_write_option("roguelite_coins", coins);
            for (key, value) in values_for_mod(&settings.roguelite_levels) {
                state.try_ws_write_option(&key, value);
            }
        }
    }

    /// Everything that was bought during the last run starts working.
    pub(super) fn roguelite_new_run(&self, settings: &mut GameSettings) {
        settings.roguelite_levels = self.roguelite.lock().unwrap().progress.levels.clone();
        self.roguelite_run_started.store(false, Ordering::SeqCst);
    }

    pub(super) fn update_roguelite(&self) {
        if !self.is_host() {
            return;
        }
        let gained = {
            let mut roguelite = self.roguelite.lock().unwrap();
            roguelite.save_if_needed();
            roguelite.take_gain()
        };
        if let Some(gained) = gained {
            self.publish_roguelite(gained);
        }
    }
}

#[cfg(test)]
mod tests {
    use std::{
        fs,
        net::{SocketAddr, UdpSocket},
        path::Path,
        sync::Arc,
        thread::{self, JoinHandle},
        time::{Duration, Instant},
    };

    use shared::{NoitaInbound, NoitaOutbound, message_socket::MessageSocket};
    use tangled::Peer;

    use super::*;
    use crate::{
        AudioSettings,
        bookkeeping::save_state::SaveState,
        net::{NetManagerInit, NetManagerPaths, omni::PeerVariant},
        player_cosmetics::PlayerPngDesc,
    };

    const TIMEOUT: Duration = Duration::from_secs(30);

    fn wait_for(what: &str, mut is_done: impl FnMut() -> bool) {
        let start = Instant::now();
        while !is_done() {
            assert!(start.elapsed() < TIMEOUT, "timed out: {what}");
            thread::sleep(Duration::from_millis(5));
        }
    }

    fn copy_dir(from: &Path, to: &Path) {
        fs::create_dir_all(to).unwrap();
        for entry in fs::read_dir(from).unwrap() {
            let entry = entry.unwrap();
            let to = to.join(entry.file_name());
            if entry.file_type().unwrap().is_dir() {
                if entry.file_name() != "tmp" {
                    copy_dir(&entry.path(), &to);
                }
            } else {
                fs::copy(entry.path(), to).unwrap();
            }
        }
    }

    struct Player {
        netman: Arc<NetManager>,
        thread: Option<JoinHandle<()>>,
    }

    impl Player {
        fn new(dir: &Path, name: &str, peer: PeerVariant, save: &Path) -> Self {
            let install = dir.join(name);
            copy_dir(
                &Path::new(env!("CARGO_MANIFEST_DIR")).join("../quant.ew"),
                &install,
            );
            let spritesheet = crate::player_path(install.clone());
            let init = NetManagerInit {
                my_nickname: name.to_string(),
                save_state: SaveState::new(save),
                cosmetics: (true, true, true),
                paths: NetManagerPaths {
                    noita_quantew_install: install,
                    noita_quantew_player_spritesheet: spritesheet.clone(),
                    noita_save: None,
                },
                player_png_desc: PlayerPngDesc::default(),
                noita_port: 0,
            };
            let audio = AudioSettings {
                disabled: true,
                ..Default::default()
            };
            Self {
                netman: NetManager::new(peer, init, audio),
                thread: None,
            }
        }

        fn start(&mut self) {
            let netman = self.netman.clone();
            let spritesheet = netman
                .init_settings
                .paths
                .noita_quantew_player_spritesheet
                .clone();
            self.thread = Some(netman.start(spritesheet));
        }

        /// Connects like the mod does.
        fn open_game(&self) -> Game {
            wait_for("proxy to listen", || {
                self.netman.actual_noita_port.load(Ordering::Relaxed) != 0
                    && self.netman.accept_local.load(Ordering::Relaxed)
            });
            let port = self.netman.actual_noita_port.load(Ordering::Relaxed);
            let mut game = Game {
                socket: MessageSocket::connect(&SocketAddr::from(([127, 0, 0, 1], port))).unwrap(),
                messages: Vec::new(),
            };
            game.wait_for("proxy_opt progress");
            game
        }

        fn view(&self) -> (bool, Progress, Levels) {
            self.netman.roguelite_view()
        }
    }

    impl Drop for Player {
        fn drop(&mut self) {
            self.netman.continue_running.store(false, Ordering::Relaxed);
            if let Some(thread) = self.thread.take() {
                thread.join().ok();
            }
        }
    }

    struct Game {
        socket: MessageSocket<NoitaInbound, NoitaOutbound>,
        messages: Vec<String>,
    }

    impl Game {
        fn read(&mut self) {
            while let Some(message) = self.socket.try_read().unwrap() {
                if let NoitaInbound::RawMessage(data) = message
                    && data[0] == 2
                {
                    self.messages
                        .push(String::from_utf8_lossy(&data[1..]).into_owned());
                }
            }
        }

        fn wait_for(&mut self, start: &str) {
            wait_for(start, || {
                self.read();
                self.messages.iter().any(|msg| msg.starts_with(start))
            });
        }

        fn has(&self, part: &str) -> bool {
            self.messages.iter().any(|msg| msg.contains(part))
        }

        fn earn(&mut self, what: &str) {
            let mut data = vec![1];
            data.extend(format!("roguelite {what}").bytes());
            self.socket.write(&NoitaOutbound::Raw(data)).unwrap();
            self.socket.flush().unwrap();
        }
    }

    #[test]
    fn coins_and_upgrades_are_the_same_for_everyone() {
        let runtime = tokio::runtime::Runtime::new().unwrap();
        let _guard = runtime.enter();
        let dir = std::env::temp_dir().join(format!("ew_roguelite_{}", std::process::id()));
        fs::remove_dir_all(&dir).ok();
        fs::create_dir_all(&dir).unwrap();
        let file = dir.join("roguelite.ron");
        fs::write(&file, "(coins: 100, total_earned: 100)").unwrap();
        let port = UdpSocket::bind("127.0.0.1:0")
            .unwrap()
            .local_addr()
            .unwrap()
            .port();
        let addr = SocketAddr::from(([127, 0, 0, 1], port));

        let peer = PeerVariant::Tangled(Peer::host(addr, None).unwrap());
        let mut host = Player::new(&dir, "host", peer, &dir.join("host_run"));
        host.netman.settings.lock().unwrap().roguelite = Some(true);
        host.netman.host_roguelite(file.clone());
        *host.netman.pending_settings.lock().unwrap() =
            host.netman.settings.lock().unwrap().clone();

        let peer = Peer::connect(addr, None).unwrap();
        wait_for("client to connect", || peer.my_id().is_some());
        let peer = PeerVariant::Tangled(peer);
        let mut client = Player::new(&dir, "client", peer, &dir.join("client_run"));
        client.start();
        // Somebody can join while the lobby is still starting, what the host does then has to stay.
        host.start();
        wait_for("client to get the tree", || {
            client.view().1.coins == 100 && client.view().0
        });

        // The host can still change it, and others see it right away.
        for enabled in [false, true] {
            host.netman.set_roguelite_enabled(Some(enabled));
            wait_for("client to see if it's on", || {
                client.netman.is_roguelite_enabled() == enabled
            });
        }

        // Before the run it can be changed freely.
        assert!(host.netman.buy_upgrade("mana_max"));
        assert_eq!(host.view().2["mana_max"], 1);
        assert!(!client.netman.reset_upgrades(Reset::Everything));
        assert!(host.netman.reset_upgrades(Reset::Upgrades));
        assert_eq!(host.view().1.coins, 100);
        wait_for("client to see the reset", || client.view() == host.view());
        assert!(client.view().2.is_empty());

        // Bought before the run, so everyone has it.
        assert!(!host.netman.buy_upgrade("wand_offer"));
        assert!(host.netman.buy_upgrade("max_health"));
        assert!(!client.netman.buy_upgrade("max_health"));
        wait_for("client to get upgrades", || client.view() == host.view());
        assert_eq!(client.view().1.coins, 90);
        let mut client_game = client.open_game();
        wait_for("host to know that the run has started", || {
            host.netman.roguelite_run_started.load(Ordering::SeqCst)
        });
        let mut host_game = host.open_game();
        for game in [&client_game, &host_game] {
            for expected in [
                "proxy_opt_bool roguelite true",
                "proxy_opt_num roguelite_coins 90",
                "proxy_opt_num roguelite_max_health 10",
                "proxy_opt_num roguelite_wand_offer 1",
            ] {
                assert!(game.has(expected), "{expected}: {:?}", game.messages);
            }
        }

        // This one has to wait for the next run.
        assert!(host.netman.buy_upgrade("max_health"));
        host.netman.set_roguelite_enabled(Some(false));
        assert!(host.view().0);
        assert_eq!(host.view().2["max_health"], 1);
        wait_for("client to see what was bought", || {
            client.view().1.levels["max_health"] == 2
        });
        assert_eq!(client.view().2["max_health"], 1);

        client_game.earn("kill 200 0");
        host_game.earn("wand");
        wait_for("coins", || client.view().1.coins == 79);
        // Everyone reports the same level.
        client_game.earn("level 0_0_1198");
        host_game.earn("level 0_0_1198");
        host_game.earn("kill nonsense");
        host_game.earn("perk");
        for game in [&mut client_game, &mut host_game] {
            game.wait_for("roguelite_coins 85 ");
        }
        assert_eq!(host.view().1.coins, 85);
        assert_eq!(client.view().1, host.view().1);

        // Somebody who joins later sees the same tree.
        let peer = Peer::connect(addr, None).unwrap();
        wait_for("late client to connect", || peer.my_id().is_some());
        let peer = PeerVariant::Tangled(peer);
        let mut late = Player::new(&dir, "late", peer, &dir.join("late_run"));
        late.start();
        wait_for("late client to get the tree", || late.view() == host.view());

        host.netman.end_run.store(true, Ordering::Relaxed);
        for player in [&client, &late] {
            wait_for("next run", || player.view().2.get("max_health") == Some(&2));
        }
        assert_eq!(late.view(), host.view());
        assert!(!client.view().0, "it was turned off for this run");
        host_game.earn("wand");
        thread::sleep(Duration::from_millis(200));
        assert_eq!(host.view().1.coins, 85);

        drop((client_game, host_game, late, client, host));
        let saved = Roguelite::load(file);
        assert_eq!(saved.progress.coins, 85);
        assert_eq!(saved.progress.levels["max_health"], 2);
        fs::remove_dir_all(&dir).ok();
    }

    #[test]
    fn continued_run_keeps_its_upgrades() {
        let runtime = tokio::runtime::Runtime::new().unwrap();
        let _guard = runtime.enter();
        let dir = std::env::temp_dir().join(format!("ew_roguelite_run_{}", std::process::id()));
        fs::remove_dir_all(&dir).ok();
        fs::create_dir_all(&dir).unwrap();
        let file = dir.join("roguelite.ron");
        fs::write(&file, r#"(levels: {"max_health": 3})"#).unwrap();
        let run = dir.join("run");
        let host = || {
            let peer = Peer::host(SocketAddr::from(([127, 0, 0, 1], 0)), None).unwrap();
            let host = Player::new(&dir, "host", PeerVariant::Tangled(peer), &run);
            host.netman.host_roguelite(file.clone());
            let is_started = host.netman.roguelite_run_started.load(Ordering::SeqCst);
            (is_started, host.view().2, host)
        };

        let (is_started, levels, new_run) = host();
        assert!(!is_started);
        assert_eq!(levels["max_health"], 3);
        let save_state = &new_run.netman.init_settings.save_state;
        save_state.mark_game_started();
        save_state.save(&RunInfo { seed: 1 });
        save_state.save(&RogueliteRun {
            levels: [("damage".to_string(), 1)].into(),
        });
        drop(new_run);

        let (is_started, levels, continued) = host();
        assert!(is_started);
        assert_eq!(levels, [("damage".to_string(), 1)].into());
        assert_eq!(continued.view().1.levels["max_health"], 3);
        drop(continued);
        fs::remove_dir_all(&dir).ok();
    }
}
