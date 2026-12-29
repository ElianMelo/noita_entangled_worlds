//! Upgrade tree that is kept between runs.
//!
//! The team earns coins while playing, and the host spends them on upgrades. Both are saved on the host's computer, in
//! a file of its own: `SaveState` is wiped when a run ends, and this has to survive that.
//!
//! The mod gets the values of the upgrades (like "20% more mana") and not their levels, so this is the only place that
//! has to be changed to rebalance them. What they do is in `quant.ew/files/system/roguelite`.

use std::{
    collections::BTreeMap,
    fs, io,
    path::{Path, PathBuf},
    time::{Duration, Instant},
};

use bitcode::{Decode, Encode};
use serde::{Deserialize, Serialize};
use tracing::{error, info, warn};

use crate::bookkeeping::save_state::SaveStateEntry;

mod icons;
pub(crate) mod tree_ui;

/// Bought levels by the id of the upgrade.
pub(crate) type Levels = BTreeMap<String, u32>;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) enum Branch {
    Root,
    Magic,
    Body,
    Combat,
    Fortune,
    Coins,
}

pub(crate) struct Node {
    pub(crate) id: &'static str,
    pub(crate) branch: Branch,
    /// Has to be bought before this one. Only the root doesn't have it, that one is unlocked from the start.
    pub(crate) parent: Option<&'static str>,
    /// Place in the tree. The root is at (0, 0), y goes down.
    pub(crate) pos: (i8, i8),
    /// How much one level adds to the value that is sent to the mod.
    pub(crate) per_level: u32,
    /// Price of each level.
    pub(crate) costs: &'static [u32],
}

const fn node(
    id: &'static str,
    branch: Branch,
    parent: &'static str,
    pos: (i8, i8),
    per_level: u32,
    costs: &'static [u32],
) -> Node {
    Node {
        id,
        branch,
        parent: Some(parent),
        pos,
        per_level,
        costs,
    }
}

/// Ids are used in the save file, in translations (`tree_<id>`) and in the mod (`roguelite_<id>`).
#[rustfmt::skip]
pub(crate) const NODES: &[Node] = {
    use Branch::*;
    &[
        Node { id: "wand_offer", branch: Root, parent: None, pos: (0, 0), per_level: 1, costs: &[] },

        node("offer_choices", Magic, "wand_offer", (1, -1), 1, &[15, 40]),
        node("offer_tier", Magic, "offer_choices", (2, -2), 1, &[30, 75, 160]),
        node("start_spells", Magic, "offer_choices", (1, -2), 1, &[25, 60, 120]),
        node("mana_max", Magic, "wand_offer", (0, -1), 10, &[10, 20, 35, 55, 80]),
        node("mana_charge", Magic, "mana_max", (-1, -2), 10, &[15, 30, 50, 75, 110]),
        node("cast_speed", Magic, "mana_max", (0, -2), 5, &[20, 40, 65, 95, 130]),
        node("wand_slots", Magic, "cast_speed", (0, -3), 1, &[120, 260]),

        node("max_health", Body, "wand_offer", (-1, 0), 10, &[10, 15, 25, 35, 50, 70, 95, 125]),
        node("resist", Body, "max_health", (-2, 0), 4, &[20, 40, 65, 95, 130]),
        node("levitation", Body, "max_health", (-2, -1), 15, &[15, 35, 60]),
        node("move_speed", Body, "max_health", (-2, 1), 5, &[15, 35, 60]),
        node("start_potion", Body, "resist", (-3, 0), 1, &[15, 45]),

        node("damage", Combat, "wand_offer", (1, 0), 5, &[15, 30, 50, 75, 110, 150]),
        node("crit", Combat, "damage", (2, 0), 3, &[25, 50, 80, 115, 160]),
        node("bounty", Combat, "damage", (2, 1), 1, &[40, 100]),

        node("start_gold", Fortune, "wand_offer", (0, 1), 50, &[10, 20, 35, 55, 80]),
        node("gold_bonus", Fortune, "start_gold", (1, 2), 10, &[20, 40, 65, 95, 130]),
        node("perk_reroll", Fortune, "start_gold", (-1, 2), 1, &[40, 100]),
        node("extra_perk", Fortune, "perk_reroll", (-1, 3), 1, &[80, 200]),
        node("start_perk", Fortune, "extra_perk", (-2, 3), 1, &[150, 300]),

        node("coin_gain", Coins, "start_gold", (0, 2), 10, &[15, 35, 60, 90, 125]),
        node("level_coins", Coins, "coin_gain", (0, 3), 2, &[20, 45, 90]),
    ]
};

pub(crate) fn get_node(id: &str) -> Option<&'static Node> {
    NODES.iter().find(|node| node.id == id)
}

impl Node {
    pub(crate) fn max_level(&self) -> u32 {
        if self.is_root() {
            1
        } else {
            self.costs.len() as u32
        }
    }

    pub(crate) fn is_root(&self) -> bool {
        self.parent.is_none()
    }

    pub(crate) fn level(&self, levels: &Levels) -> u32 {
        if self.is_root() {
            return 1;
        }
        // The file could have been edited by hand, or saved by a version with more levels.
        levels
            .get(self.id)
            .copied()
            .unwrap_or(0)
            .min(self.max_level())
    }

    pub(crate) fn value(&self, levels: &Levels) -> u32 {
        self.level(levels) * self.per_level
    }
}

fn value(id: &str, levels: &Levels) -> u32 {
    get_node(id).map_or(0, |node| node.value(levels))
}

/// Things that give coins. Sent by the player it happened to, the host decides what it's worth.
#[derive(Debug, Clone, PartialEq, Encode, Decode)]
pub(crate) enum Earned {
    Kill {
        /// Max health, as shown in the game.
        hp: u32,
        boss: bool,
    },
    Wand,
    Perk,
    Purchase,
    /// Somebody got to a new level. The text tells levels of the same run apart, they give coins only once.
    Level(String),
}

impl Earned {
    /// Reads a message from the mod.
    pub(crate) fn parse<'a>(mut words: impl Iterator<Item = &'a str>) -> Option<Self> {
        Some(match words.next()? {
            "kill" => Self::Kill {
                hp: words.next()?.parse().ok()?,
                boss: words.next()? == "1",
            },
            "wand" => Self::Wand,
            "perk" => Self::Perk,
            "purchase" => Self::Purchase,
            "level" => Self::Level(words.next()?.to_string()),
            _ => return None,
        })
    }

    /// `levels` are the upgrades that are active in the run.
    fn coins(&self, levels: &Levels) -> u32 {
        match self {
            Self::Kill { hp, boss } => {
                let coins = match hp {
                    _ if *boss => 20,
                    0..60 => 1,
                    60..150 => 2,
                    150..400 => 3,
                    _ => 5,
                };
                if coins > 1 {
                    coins + value("bounty", levels)
                } else {
                    coins
                }
            }
            Self::Wand | Self::Perk | Self::Purchase => 1,
            Self::Level(_) => 5 + value("level_coins", levels),
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) enum CantBuy {
    MaxLevel,
    /// Needs this upgrade first.
    Locked(&'static str),
    NotEnoughCoins {
        missing: u32,
    },
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) enum Reset {
    /// Coins that were paid for them are given back.
    Upgrades,
    Everything,
}

/// What is saved between runs.
#[derive(Debug, Clone, Default, PartialEq, Encode, Decode, Serialize, Deserialize)]
#[serde(default)]
pub(crate) struct Progress {
    pub(crate) coins: u32,
    pub(crate) total_earned: u32,
    /// Hundredths of a coin that are left over from percentage bonuses.
    fraction: u32,
    pub(crate) levels: Levels,
}

impl Progress {
    /// Returns the price of the next level.
    pub(crate) fn can_buy(&self, node: &Node) -> Result<u32, CantBuy> {
        let level = node.level(&self.levels);
        let Some(cost) = node.costs.get(level as usize).copied() else {
            return Err(CantBuy::MaxLevel);
        };
        if let Some(parent) = node.parent
            && !self.is_bought(parent)
        {
            return Err(CantBuy::Locked(parent));
        }
        if self.coins < cost {
            return Err(CantBuy::NotEnoughCoins {
                missing: cost - self.coins,
            });
        }
        Ok(cost)
    }

    pub(crate) fn is_bought(&self, id: &str) -> bool {
        get_node(id).is_some_and(|node| node.level(&self.levels) > 0)
    }

    /// Coins that were paid for the upgrades.
    pub(crate) fn spent(&self) -> u32 {
        NODES
            .iter()
            .flat_map(|node| node.costs.iter().take(node.level(&self.levels) as usize))
            .sum()
    }

    pub(crate) fn is_empty(&self) -> bool {
        *self == Self::default()
    }

    fn reset(&mut self, reset: Reset) {
        *self = match reset {
            Reset::Upgrades => Self {
                coins: self.coins.saturating_add(self.spent()),
                levels: Levels::new(),
                ..self.clone()
            },
            Reset::Everything => Self::default(),
        };
    }

    fn buy(&mut self, node: &Node) -> Result<(), CantBuy> {
        self.coins -= self.can_buy(node)?;
        let level = node.level(&self.levels) + 1;
        self.levels.insert(node.id.to_string(), level);
        Ok(())
    }

    /// Returns how many coins it gave. `run_levels` are the upgrades that are active in the run.
    fn earn(&mut self, earned: &Earned, run_levels: &Levels) -> u32 {
        let percent = 100 + value("coin_gain", run_levels);
        let hundredths = earned.coins(run_levels) * percent + self.fraction % 100;
        let coins = hundredths / 100;
        self.fraction = hundredths % 100;
        self.coins = self.coins.saturating_add(coins);
        self.total_earned = self.total_earned.saturating_add(coins);
        coins
    }

    fn load(path: &Path) -> io::Result<Self> {
        let text = match fs::read_to_string(path) {
            Ok(text) => text,
            Err(err) if err.kind() == io::ErrorKind::NotFound => return Ok(Self::default()),
            Err(err) => return Err(err),
        };
        match ron::from_str(&text) {
            Ok(progress) => Ok(progress),
            Err(err) => {
                // It would be overwritten otherwise, and somebody may still want to repair it.
                let broken = path.with_extension("ron.broken");
                error!(
                    "Can't read {}: {err}. Moving it to {}",
                    path.display(),
                    broken.display()
                );
                fs::rename(path, broken)?;
                Ok(Self::default())
            }
        }
    }

    fn save(&self, path: &Path) -> io::Result<()> {
        let text =
            ron::ser::to_string_pretty(self, Default::default()).map_err(io::Error::other)?;
        // Coins of many runs are in this file, so don't leave half of it there if something goes wrong.
        let temporary = path.with_extension("ron.tmp");
        fs::write(&temporary, text)?;
        fs::rename(&temporary, path)
    }
}

/// Upgrades of the run that is going on. New ones start working in the next run, even if this one is continued later.
#[derive(Encode, Decode)]
pub(crate) struct RogueliteRun {
    pub(crate) levels: Levels,
}

impl SaveStateEntry for RogueliteRun {
    const FILENAME: &'static str = "roguelite_run";
}

/// Values of bought upgrades for the mod, and of the one that everybody has.
pub(crate) fn values_for_mod(levels: &Levels) -> impl Iterator<Item = (String, u32)> + '_ {
    NODES
        .iter()
        .map(|node| (format!("roguelite_{}", node.id), node.value(levels)))
        .filter(|(_, value)| *value > 0)
}

/// The host's progress, or a copy of it for other players.
#[derive(Default)]
pub(crate) struct Roguelite {
    pub(crate) progress: Progress,
    /// Only the host has it.
    path: Option<PathBuf>,
    /// Coins others weren't told about yet.
    pending_gain: u32,
    last_publish: Option<Instant>,
    /// Since when there are changes that aren't in the file.
    unsaved_since: Option<Instant>,
}

impl Roguelite {
    pub(crate) fn load(path: PathBuf) -> Self {
        match Progress::load(&path) {
            Ok(progress) => {
                info!(
                    "Upgrade tree: {} coins, saved to {}",
                    progress.coins,
                    path.display()
                );
                Self {
                    progress,
                    path: Some(path),
                    ..Default::default()
                }
            }
            Err(err) => {
                // Without the path nothing is saved, so the file that we couldn't read stays as it is.
                error!("Can't load {}: {err}", path.display());
                Self::default()
            }
        }
    }

    pub(crate) fn buy(&mut self, id: &str) -> bool {
        let Some(node) = get_node(id) else {
            return false;
        };
        match self.progress.buy(node) {
            Ok(()) => {
                info!("Bought {id}, {} coins left", self.progress.coins);
                self.save();
                true
            }
            Err(err) => {
                warn!("Can't buy {id}: {err:?}");
                false
            }
        }
    }

    /// Leaves a copy of the old file next to it, in case somebody regrets it.
    pub(crate) fn reset(&mut self, reset: Reset) -> bool {
        if self.progress.is_empty() {
            return false;
        }
        if let Some(path) = &self.path {
            let backup = path.with_extension("ron.before_reset");
            if let Err(err) = self.progress.save(&backup) {
                error!("Can't save {}: {err}", backup.display());
                return false;
            }
        }
        self.progress.reset(reset);
        // Otherwise others could be told about coins that aren't there anymore.
        self.pending_gain = 0;
        info!("The tree was reset, {} coins left", self.progress.coins);
        self.save();
        true
    }

    pub(crate) fn earn(&mut self, earned: &Earned, run_levels: &Levels) {
        self.pending_gain += self.progress.earn(earned, run_levels);
        self.unsaved_since.get_or_insert_with(Instant::now);
    }

    /// Coins to tell others about, if it's time to do it. Many enemies can die at once.
    pub(crate) fn take_gain(&mut self) -> Option<u32> {
        let too_soon = self
            .last_publish
            .is_some_and(|last| last.elapsed() < Duration::from_millis(100));
        if self.pending_gain == 0 || too_soon {
            return None;
        }
        self.last_publish = Some(Instant::now());
        Some(std::mem::take(&mut self.pending_gain))
    }

    pub(crate) fn save_if_needed(&mut self) {
        if self
            .unsaved_since
            .is_some_and(|since| since.elapsed() > Duration::from_secs(5))
        {
            self.save();
        }
    }

    pub(crate) fn save(&mut self) {
        self.unsaved_since = None;
        if let Some(path) = &self.path
            && let Err(err) = self.progress.save(path)
        {
            error!("Can't save {}: {err}", path.display());
        }
    }
}

impl Drop for Roguelite {
    fn drop(&mut self) {
        if self.unsaved_since.is_some() {
            self.save();
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::lang::tr;
    use std::collections::HashSet;

    fn levels(list: &[(&str, u32)]) -> Levels {
        list.iter().map(|(id, n)| (id.to_string(), *n)).collect()
    }

    fn kill(hp: u32) -> Earned {
        Earned::Kill { hp, boss: false }
    }

    fn test_dir(name: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!("ew_roguelite_{name}_{}", std::process::id()));
        fs::remove_dir_all(&dir).ok();
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn tree_is_connected_and_nothing_overlaps() {
        let mut ids = HashSet::new();
        let mut places = HashSet::new();
        for node in NODES {
            // Parents are listed first, so all nodes can be reached from the root.
            match node.parent {
                Some(parent) => assert!(ids.contains(parent), "{}", node.id),
                None => assert_eq!(node.id, "wand_offer"),
            }
            assert_eq!(node.costs.is_empty(), node.is_root(), "{}", node.id);
            assert!(ids.insert(node.id), "{}", node.id);
            assert!(places.insert(node.pos), "{}", node.id);
            assert!(node.costs.is_sorted(), "{}", node.id);
            assert!(node.per_level > 0, "{}", node.id);
        }
    }

    #[test]
    fn all_nodes_have_texts_and_icons() {
        for node in NODES {
            for id in [
                format!("tree_{}", node.id),
                format!("tree_{}_desc", node.id),
            ] {
                assert_ne!(tr(&id), id);
            }
            let id = format!("tree_{}_effect", node.id);
            for level in 1..=node.max_level() {
                let text = tree_ui::tr_value(&id, level * node.per_level);
                assert!(text != id && !text.contains(['{', '\n']), "{text:?}");
            }
            assert!(
                icons::ICONS.iter().any(|(id, _)| *id == node.id),
                "{}",
                node.id
            );
        }
    }

    #[test]
    fn harder_enemies_give_more_coins() {
        let none = Levels::new();
        // A miner, an alchemist, a giant, a worm.
        for (hp, coins) in [(25, 1), (75, 2), (150, 3), (500, 5)] {
            assert_eq!(kill(hp).coins(&none), coins);
        }
        assert_eq!(
            Earned::Kill {
                hp: 250,
                boss: true
            }
            .coins(&none),
            20
        );
        for earned in [Earned::Wand, Earned::Perk, Earned::Purchase] {
            assert_eq!(earned.coins(&none), 1);
        }
        assert_eq!(Earned::Level("0_0".into()).coins(&none), 5);
    }

    #[test]
    fn coin_upgrades_give_more_coins() {
        let bought = levels(&[("bounty", 2), ("level_coins", 3)]);
        assert_eq!(kill(25).coins(&bought), 1);
        assert_eq!(kill(75).coins(&bought), 4);
        assert_eq!(Earned::Level("0_0".into()).coins(&bought), 11);

        // 10% more, which is one more for every 10 coins.
        let mut progress = Progress::default();
        let bought = levels(&[("coin_gain", 1)]);
        let gained: u32 = (0..20).map(|_| progress.earn(&kill(25), &bought)).sum();
        assert_eq!(
            (gained, progress.coins, progress.total_earned),
            (22, 22, 22)
        );
    }

    #[test]
    fn upgrades_cost_coins_and_need_their_parent() {
        let mut progress = Progress {
            coins: 26,
            ..Default::default()
        };
        let [offer, mana, speed] =
            ["wand_offer", "mana_max", "cast_speed"].map(|id| get_node(id).unwrap());

        // Everybody has the first one.
        assert!(progress.is_bought(offer.id));
        assert_eq!(progress.buy(offer), Err(CantBuy::MaxLevel));
        assert_eq!(progress.buy(speed), Err(CantBuy::Locked("mana_max")));
        assert_eq!(progress.buy(mana), Ok(()));
        assert_eq!(progress.coins, 16);
        assert_eq!(
            progress.buy(mana),
            Err(CantBuy::NotEnoughCoins { missing: 4 })
        );
        assert_eq!(progress.coins, 16);
        assert_eq!(progress.levels, levels(&[("mana_max", 1)]));
    }

    #[test]
    fn mod_gets_values_of_bought_upgrades() {
        let bought = levels(&[
            ("mana_max", 3),
            ("start_gold", 2),
            // More than there is, and from a version that doesn't exist yet.
            ("wand_slots", 99),
            ("from_the_future", 1),
        ]);
        let mut values: Vec<_> = values_for_mod(&bought).collect();
        values.sort();
        assert_eq!(
            values,
            [
                ("roguelite_mana_max".to_string(), 30),
                ("roguelite_start_gold".to_string(), 100),
                ("roguelite_wand_offer".to_string(), 1),
                ("roguelite_wand_slots".to_string(), 2),
            ]
        );
        let first_run: Vec<_> = values_for_mod(&Levels::new()).collect();
        assert_eq!(first_run, [("roguelite_wand_offer".to_string(), 1)]);
    }

    #[test]
    fn messages_from_the_mod_are_read() {
        let parse = |text: &str| Earned::parse(text.split_ascii_whitespace());
        assert_eq!(parse("kill 75 0"), Some(kill(75)));
        assert_eq!(
            parse("kill 1000 1"),
            Some(Earned::Kill {
                hp: 1000,
                boss: true
            })
        );
        assert_eq!(parse("wand"), Some(Earned::Wand));
        assert_eq!(
            parse("level 0_0_1198"),
            Some(Earned::Level("0_0_1198".into()))
        );
        for broken in ["", "kill", "kill x 0", "kill 5", "level", "money 1000"] {
            assert_eq!(parse(broken), None, "{broken}");
        }
    }

    #[test]
    fn progress_is_saved_between_runs() {
        let dir = test_dir("saved");
        let path = dir.join("roguelite.ron");
        let mut roguelite = Roguelite::load(path.clone());
        assert_eq!(roguelite.progress, Progress::default());
        for _ in 0..3 {
            roguelite.earn(&Earned::Level("a".into()), &levels(&[("coin_gain", 1)]));
        }
        assert!(!roguelite.buy("cast_speed"));
        assert!(roguelite.buy("mana_max"));
        let progress = roguelite.progress.clone();
        assert_eq!((progress.coins, progress.fraction), (6, 50));
        assert_eq!(Roguelite::load(path.clone()).progress, progress);

        // Coins that were earned right before closing the lobby aren't lost either.
        roguelite.earn(&Earned::Wand, &Levels::new());
        drop(roguelite);
        assert_eq!(Roguelite::load(path).progress.coins, 7);
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn upgrades_can_be_reset() {
        let dir = test_dir("reset");
        let path = dir.join("roguelite.ron");
        let mut roguelite = Roguelite::load(path.clone());
        assert!(!roguelite.reset(Reset::Everything), "nothing to reset");

        for _ in 0..30 {
            roguelite.earn(&Earned::Level("a".into()), &Levels::new());
        }
        for id in ["mana_max", "mana_max", "cast_speed", "start_gold"] {
            assert!(roguelite.buy(id), "{id}");
        }
        assert_eq!(
            (roguelite.progress.coins, roguelite.progress.spent()),
            (90, 60)
        );
        let before = roguelite.progress.clone();

        assert!(roguelite.reset(Reset::Upgrades));
        let progress = &roguelite.progress;
        assert_eq!((progress.coins, progress.total_earned), (150, 150));
        assert!(progress.levels.is_empty());
        assert_eq!(&Roguelite::load(path.clone()).progress, progress);
        let backup = Roguelite::load(dir.join("roguelite.ron.before_reset"));
        assert_eq!(backup.progress, before);

        assert!(roguelite.reset(Reset::Everything));
        assert_eq!(roguelite.progress, Progress::default());
        assert_eq!(roguelite.take_gain(), None);
        assert_eq!(Roguelite::load(path).progress, Progress::default());
        drop(roguelite);
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn broken_file_is_kept() {
        let dir = test_dir("broken");
        let path = dir.join("roguelite.ron");
        fs::write(&path, "(coins: 500, levels: {").unwrap();
        let mut roguelite = Roguelite::load(path.clone());
        assert_eq!(roguelite.progress, Progress::default());
        roguelite.earn(&Earned::Wand, &Levels::new());
        roguelite.save();
        assert_eq!(Roguelite::load(path).progress.coins, 1);
        let broken = fs::read_to_string(dir.join("roguelite.ron.broken")).unwrap();
        assert_eq!(broken, "(coins: 500, levels: {");
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn files_of_other_versions_load() {
        let progress: Progress =
            ron::from_str("(coins: 7, levels: {\"mana_max\": 1}, something_new: 5)").unwrap();
        assert_eq!(progress.coins, 7);
        assert!(progress.is_bought("mana_max"));
        assert!(!progress.is_bought("damage"));
    }

    #[test]
    fn gains_are_sent_together() {
        let mut roguelite = Roguelite::default();
        assert_eq!(roguelite.take_gain(), None);
        roguelite.earn(&kill(25), &Levels::new());
        assert_eq!(roguelite.take_gain(), Some(1));
        for _ in 0..5 {
            roguelite.earn(&kill(75), &Levels::new());
        }
        // Not with real time in between, the computer that runs this can be slow.
        roguelite.last_publish = Some(Instant::now() + Duration::from_secs(60));
        assert_eq!(roguelite.take_gain(), None);
        roguelite.last_publish = Some(Instant::now() - Duration::from_millis(100));
        assert_eq!(roguelite.take_gain(), Some(10));
        assert_eq!(roguelite.take_gain(), None);
    }
}
