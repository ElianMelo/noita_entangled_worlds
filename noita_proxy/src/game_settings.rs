use bitcode::{Decode, Encode};
use serde::{Deserialize, Serialize};

use eframe::egui::{Color32, DragValue, Slider, TextEdit, Ui};

use std::fmt::Display;
use std::str::FromStr;

use super::tr;
use crate::roguelite::Levels;

#[derive(Debug, Decode, Encode, Clone, Serialize, Deserialize, PartialEq, Default)]
#[serde(default)]
pub struct GameSettings {
    pub seed: u64,
    pub world_num: u16,
    pub debug_mode: Option<bool>,
    pub use_constant_seed: bool,
    pub duplicate: Option<bool>,
    pub enemy_hp_mult: Option<f32>,
    pub game_mode: Option<GameMode>,
    pub friendly_fire: Option<bool>,
    pub randomize_perks: Option<bool>,
    pub progress: Vec<String>,
    pub max_players: Option<u32>,
    pub health_per_player: Option<u32>,
    pub health_lost_on_revive: Option<u32>,
    pub no_material_damage: Option<bool>,
    pub global_hp_loss: Option<bool>,
    pub perk_ban_list: Option<String>,
    pub disabled_globals: Option<String>,
    pub spell_ban_list: Option<String>,
    pub physics_damage: Option<bool>,
    pub share_gold: Option<bool>,
    pub sell_items: Option<bool>,
    pub sell_price_percent: Option<u32>,
    pub drop_gold: Option<bool>,
    pub custom_potions: Option<bool>,
    pub custom_potion_chance: Option<u32>,
    pub gun_drops: Option<bool>,
    pub gun_drop_chance: Option<u32>,
    pub classes: Option<bool>,
    pub class_drop_chance: Option<u32>,
    pub pets: Option<bool>,
    pub boss_arenas: Option<bool>,
    pub nice_terraforming: Option<bool>,
    pub same_loadout: Option<bool>,
    pub disable_kummitus: Option<bool>,
    pub give_host_sampo: Option<bool>,
    pub home_on_players: Option<bool>,
    pub pvp_kill_steal: Option<u32>,
    pub dont_steal: Option<bool>,
    pub wait_on_players: Option<bool>,
    pub time_in_hm: Option<u32>,
    pub time_out_hm: Option<u32>,
    pub chest_on_win: Option<bool>,
    pub wait_for_time: Option<bool>,
    pub timed: Option<bool>,
    pub local_health_alternate_dont_run: Option<bool>,
    pub revive_on_drop: Option<bool>,
    pub revive_time: Option<u32>,
    pub self_revive_time: Option<u32>,
    pub starting_health: Option<u32>,
    pub roguelite: Option<bool>,
    /// Upgrades that are active in the run. Filled by the host from its own save file.
    #[serde(skip)]
    pub roguelite_levels: Levels,
}

pub struct DefaultSettings {
    pub debug_mode: bool,
    //item_dedup: bool,
    pub enemy_hp_mult: f32,
    pub game_mode: GameMode,
    pub friendly_fire: bool,
    pub randomize_perks: bool,
    pub max_players: u32,
    pub health_per_player: u32,
    pub health_lost_on_revive: u32,
    pub no_material_damage: bool,
    pub global_hp_loss: bool,
    pub perk_ban_list: String,
    pub disabled_globals: String,
    pub spell_ban_list: String,
    pub physics_damage: bool,
    pub share_gold: bool,
    pub sell_items: bool,
    pub sell_price_percent: u32,
    pub drop_gold: bool,
    pub custom_potions: bool,
    pub custom_potion_chance: u32,
    pub gun_drops: bool,
    pub gun_drop_chance: u32,
    pub classes: bool,
    pub class_drop_chance: u32,
    pub pets: bool,
    pub boss_arenas: bool,
    pub nice_terraforming: bool,
    pub same_loadout: bool,
    pub duplicate: bool,
    pub disable_kummitus: bool,
    pub give_host_sampo: bool,
    pub home_on_players: bool,
    pub pvp_kill_steal: u32,
    pub dont_steal: bool,
    pub wait_on_players: bool,
    pub time_in_hm: u32,
    pub time_out_hm: u32,
    pub chest_on_win: bool,
    pub wait_for_time: bool,
    pub timed: bool,
    pub local_health_alternate_dont_run: bool,
    pub revive_on_drop: bool,
    pub revive_time: u32,
    pub self_revive_time: u32,
    pub starting_health: u32,
    pub roguelite: bool,
}

impl Default for DefaultSettings {
    fn default() -> Self {
        DefaultSettings {
            debug_mode: false,
            //item_dedup: true,
            randomize_perks: true,
            enemy_hp_mult: 1.0,
            game_mode: GameMode::LocalHealth(LocalHealthMode::Normal),
            friendly_fire: false,
            max_players: 250,
            health_per_player: 100,
            health_lost_on_revive: 0,
            no_material_damage: false,
            global_hp_loss: false,
            perk_ban_list: String::new(),
            disabled_globals: String::new(),
            spell_ban_list: String::new(),
            physics_damage: true,
            share_gold: false,
            sell_items: true,
            sell_price_percent: 50,
            drop_gold: true,
            custom_potions: false,
            custom_potion_chance: 40,
            gun_drops: true,
            gun_drop_chance: 30,
            classes: false,
            class_drop_chance: 12,
            pets: true,
            boss_arenas: false,
            nice_terraforming: true,
            same_loadout: false,
            duplicate: false,
            disable_kummitus: false,
            give_host_sampo: false,
            home_on_players: false,
            pvp_kill_steal: 50,
            dont_steal: true,
            wait_on_players: true,
            time_in_hm: 300,
            time_out_hm: 600,
            chest_on_win: true,
            wait_for_time: false,
            timed: true,
            local_health_alternate_dont_run: false,
            revive_on_drop: false,
            revive_time: 3,
            self_revive_time: 30,
            starting_health: 100,
            roguelite: false,
        }
    }
}

#[derive(Debug, Decode, Encode, Clone, Serialize, Deserialize, PartialEq, Eq, Copy)]
pub enum LocalHealthMode {
    Normal,
    Alternate,
    PermaDeath,
    PvP,
    ReviveOnSpot,
}

#[derive(Debug, Decode, Encode, Clone, Serialize, Deserialize, PartialEq, Eq, Copy)]
pub enum GameMode {
    SharedHealth,
    LocalHealth(LocalHealthMode),
    // MestariMina, // TODO later
}
impl GameMode {
    pub fn color(&self) -> Color32 {
        match self {
            GameMode::SharedHealth => Color32::LIGHT_BLUE,
            GameMode::LocalHealth(LocalHealthMode::Normal) => Color32::GOLD,
            GameMode::LocalHealth(LocalHealthMode::Alternate) => Color32::GREEN,
            GameMode::LocalHealth(LocalHealthMode::PermaDeath) => Color32::ORANGE,
            GameMode::LocalHealth(LocalHealthMode::PvP) => Color32::RED,
            GameMode::LocalHealth(LocalHealthMode::ReviveOnSpot) => Color32::LIGHT_GREEN,
        }
    }
}

impl Display for GameMode {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        let desc = match self {
            GameMode::SharedHealth => "Shared",
            GameMode::LocalHealth(LocalHealthMode::Normal) => "LocalNormal",
            GameMode::LocalHealth(LocalHealthMode::Alternate) => "LocalAlternate",
            GameMode::LocalHealth(LocalHealthMode::PermaDeath) => "LocalPermadeath",
            GameMode::LocalHealth(LocalHealthMode::PvP) => "PvP",
            GameMode::LocalHealth(LocalHealthMode::ReviveOnSpot) => "LocalReviveOnSpot",
        };
        write!(f, "{desc}")
    }
}

impl FromStr for GameMode {
    type Err = ();

    fn from_str(s: &str) -> Result<Self, Self::Err> {
        match s {
            "Shared" => Ok(GameMode::SharedHealth),
            "LocalNormal" => Ok(GameMode::LocalHealth(LocalHealthMode::Normal)),
            "LocalAlternate" => Ok(GameMode::LocalHealth(LocalHealthMode::Alternate)),
            "LocalPermadeath" => Ok(GameMode::LocalHealth(LocalHealthMode::PermaDeath)),
            "PvP" => Ok(GameMode::LocalHealth(LocalHealthMode::PvP)),
            "LocalReviveOnSpot" => Ok(GameMode::LocalHealth(LocalHealthMode::ReviveOnSpot)),
            _ => Err(()),
        }
    }
}

impl GameSettings {
    pub fn show_editor(&mut self, ui: &mut Ui, enabled: bool) {
        ui.add_enabled_ui(enabled, |ui| {
            let def = DefaultSettings::default();
            let game_settings = self;
            ui.horizontal(|ui| {
                ui.vertical(|ui| {
                    let mut temp = game_settings.game_mode.unwrap_or(def.game_mode);
                    ui.label(tr("Game-mode"));
                    if ui
                        .radio_value(&mut temp, GameMode::SharedHealth, tr("Shared-health"))
                        .changed()
                        || ui
                            .radio_value(
                                &mut temp,
                                GameMode::LocalHealth(LocalHealthMode::Normal),
                                tr("Local-health"),
                            )
                            .changed()
                        || ui
                            .radio_value(
                                &mut temp,
                                GameMode::LocalHealth(LocalHealthMode::Alternate),
                                tr("Local-health-alt"),
                            )
                            .changed()
                        || ui
                            .radio_value(
                                &mut temp,
                                GameMode::LocalHealth(LocalHealthMode::ReviveOnSpot),
                                tr("Local-health-revive-on-spot"),
                            )
                            .changed()
                        || ui
                            .radio_value(
                                &mut temp,
                                GameMode::LocalHealth(LocalHealthMode::PermaDeath),
                                tr("Local-health-perma"),
                            )
                            .changed()
                        || ui
                            .radio_value(
                                &mut temp,
                                GameMode::LocalHealth(LocalHealthMode::PvP),
                                "PvP",
                            )
                            .changed()
                    {
                        game_settings.game_mode = Some(temp)
                    }
                });
                ui.vertical(|ui| {
                    ui.set_height(220.0);
                    match game_settings.game_mode.unwrap_or(def.game_mode) {
                        GameMode::SharedHealth => {
                            ui.label(tr("shared_health_desc_1"));
                            ui.label(tr("shared_health_desc_2"));
                            ui.label(tr("shared_health_desc_3"));
                            ui.add_space(5.0);
                            ui.label(tr("Health-per-player"));
                            let mut temp = game_settings
                                .health_per_player
                                .unwrap_or(def.health_per_player);
                            if ui.add(Slider::new(&mut temp, 0..=1000)).changed() {
                                game_settings.health_per_player = Some(temp)
                            }
                        }
                        GameMode::LocalHealth(mode) => match mode {
                            LocalHealthMode::Normal => {
                                ui.label(tr("local_health_desc_1"));
                                ui.add_space(5.0);
                                ui.label(tr("Health-percent-lost-on-reviving"));
                                {
                                    let mut temp = game_settings
                                        .health_lost_on_revive
                                        .unwrap_or(def.health_lost_on_revive);
                                    if ui.add(Slider::new(&mut temp, 0..=100)).changed() {
                                        game_settings.health_lost_on_revive = Some(temp)
                                    }
                                }
                                {
                                    let mut temp =
                                        game_settings.global_hp_loss.unwrap_or(def.global_hp_loss);
                                    if ui.checkbox(&mut temp, tr("global_hp_loss")).changed() {
                                        game_settings.global_hp_loss = Some(temp)
                                    }
                                }
                                {
                                    let mut temp = game_settings
                                        .no_material_damage
                                        .unwrap_or(def.no_material_damage);
                                    if ui.checkbox(&mut temp, tr("no_material_damage")).changed() {
                                        game_settings.no_material_damage = Some(temp)
                                    }
                                }
                                ui.add_space(1.0);
                                {
                                    let mut temp =
                                        game_settings.physics_damage.unwrap_or(def.physics_damage);
                                    if ui.checkbox(&mut temp, tr("physics_damage")).changed() {
                                        game_settings.physics_damage = Some(temp)
                                    }
                                }
                            }
                            LocalHealthMode::Alternate => {
                                ui.label(tr("local_health_desc_1"));
                                ui.add_space(5.0);
                                ui.label(tr("Health-percent-lost-on-reviving"));
                                {
                                    let mut temp = game_settings
                                        .health_lost_on_revive
                                        .unwrap_or(def.health_lost_on_revive);
                                    if ui.add(Slider::new(&mut temp, 0..=100)).changed() {
                                        game_settings.health_lost_on_revive = Some(temp)
                                    }
                                }
                                {
                                    let mut temp =
                                        game_settings.global_hp_loss.unwrap_or(def.global_hp_loss);
                                    if ui.checkbox(&mut temp, tr("global_hp_loss")).changed() {
                                        game_settings.global_hp_loss = Some(temp)
                                    }
                                }
                                {
                                    let mut temp =
                                        game_settings.local_health_alternate_dont_run.unwrap_or(def.local_health_alternate_dont_run);
                                    if ui.checkbox(&mut temp, tr("local_health_alternate_dont_run")).changed() {
                                        game_settings.local_health_alternate_dont_run = Some(temp)
                                    }
                                }
                                {
                                    let mut temp =
                                        game_settings.revive_on_drop.unwrap_or(def.revive_on_drop);
                                    if ui.checkbox(&mut temp, tr("revive_on_drop")).changed() {
                                        game_settings.revive_on_drop = Some(temp)
                                    }
                                }
                            }
                            LocalHealthMode::ReviveOnSpot => {
                                ui.label(tr("local_health_desc_1"));
                                ui.label(tr("revive_on_spot_desc"));
                                ui.add_space(5.0);
                                ui.label(tr("revive_time"));
                                {
                                    let mut temp =
                                        game_settings.revive_time.unwrap_or(def.revive_time);
                                    if ui.add(Slider::new(&mut temp, 1..=30)).changed() {
                                        game_settings.revive_time = Some(temp)
                                    }
                                }
                                ui.label(tr("self_revive_time"))
                                    .on_hover_text(tr("self_revive_time_desc"));
                                {
                                    let mut temp = game_settings
                                        .self_revive_time
                                        .unwrap_or(def.self_revive_time);
                                    if ui.add(Slider::new(&mut temp, 5..=180)).changed() {
                                        game_settings.self_revive_time = Some(temp)
                                    }
                                }
                                ui.add_space(5.0);
                                game_settings.show_starting_health(ui, def.starting_health);
                            }
                            LocalHealthMode::PermaDeath => {
                                ui.label(tr("local_health_desc_1"));
                            }

                            LocalHealthMode::PvP => {
                                ui.label("round based pvp mode");
                                ui.add_space(5.0);
                                {
                                    ui.label("% money stolen on kill");
                                    let mut temp =
                                        game_settings.pvp_kill_steal.unwrap_or(def.pvp_kill_steal);
                                    if ui.add(Slider::new(&mut temp, 0..=100)).changed() {
                                        game_settings.pvp_kill_steal = Some(temp)
                                    }
                                }
                                {
                                    let mut temp =
                                        game_settings.dont_steal.unwrap_or(def.dont_steal);
                                    if ui
                                        .checkbox(&mut temp, "just gain money instead of stealing")
                                        .changed()
                                    {
                                        game_settings.dont_steal = Some(temp)
                                    }
                                }
                                {
                                    let mut temp =
                                        game_settings.chest_on_win.unwrap_or(def.chest_on_win);
                                    if ui.checkbox(&mut temp, "spawns chest on win").changed() {
                                        game_settings.chest_on_win = Some(temp)
                                    }
                                }
                                let mut timed = game_settings.timed.unwrap_or(def.timed);
                                if ui.checkbox(&mut timed, "timed rounds/hm").changed() {
                                    game_settings.timed = Some(timed)
                                }
                                if timed {
                                    {
                                        let mut temp = game_settings
                                            .wait_for_time
                                            .unwrap_or(def.wait_for_time);
                                        if ui
                                            .checkbox(&mut temp, "wait on time to finish round")
                                            .changed()
                                        {
                                            game_settings.wait_for_time = Some(temp)
                                        }
                                    }
                                    {
                                        ui.label("time in hm");
                                        let mut temp =
                                            game_settings.time_in_hm.unwrap_or(def.time_in_hm);
                                        if ui.add(Slider::new(&mut temp, 30..=1200)).changed() {
                                            game_settings.time_in_hm = Some(temp)
                                        }
                                    }
                                    {
                                        ui.label("time in round");
                                        let mut temp =
                                            game_settings.time_out_hm.unwrap_or(def.time_out_hm);
                                        if ui.add(Slider::new(&mut temp, 30..=1200)).changed() {
                                            game_settings.time_out_hm = Some(temp)
                                        }
                                    }
                                } else {
                                    let mut temp = game_settings
                                        .wait_on_players
                                        .unwrap_or(def.wait_on_players);
                                    if ui
                                        .checkbox(
                                            &mut temp,
                                            "wait on players to finish round to start next round",
                                        )
                                        .changed()
                                    {
                                        game_settings.wait_on_players = Some(temp)
                                    }
                                }
                            }
                        },
                    }
                });
            });
            if cfg!(debug_assertions) {
                ui.add_space(10.0);
                ui.label(tr("connect_settings_debug"));
                {
                    let mut temp = game_settings.debug_mode.unwrap_or(def.debug_mode);
                    if ui
                        .checkbox(&mut temp, tr("connect_settings_debug_en"))
                        .changed()
                    {
                        game_settings.debug_mode = Some(temp)
                    }
                }
            }
            ui.add_space(10.0);
            ui.label("World generation");
            ui.horizontal(|ui| {
                ui.checkbox(
                    &mut game_settings.use_constant_seed,
                    tr("connect_settings_debug_fixed_seed"),
                );
                ui.add_space(10.0);
                if game_settings.use_constant_seed {
                    ui.label(tr("connect_settings_seed"));
                    ui.add(DragValue::new(&mut game_settings.seed));
                }
            });
            {
                let mut temp = game_settings.duplicate.unwrap_or(def.duplicate);
                if ui
                    .checkbox(&mut temp, "duplicate synced entities")
                    .changed()
                {
                    game_settings.duplicate = Some(temp)
                }
            }
            {
                let mut temp = game_settings
                    .nice_terraforming
                    .unwrap_or(def.nice_terraforming);
                if ui
                    .checkbox(
                        &mut temp,
                        "fix blackholes/explosions to work in unseen chunks",
                    )
                    .changed()
                {
                    game_settings.nice_terraforming = Some(temp)
                }
            }
            {
                let mut temp = game_settings
                    .disable_kummitus
                    .unwrap_or(def.disable_kummitus);
                if ui
                    .checkbox(&mut temp, "disable kummitus on non hosts")
                    .changed()
                {
                    game_settings.disable_kummitus = Some(temp)
                }
            }
            {
                let mut temp = game_settings.give_host_sampo.unwrap_or(def.give_host_sampo);
                if ui
                    .checkbox(&mut temp, "give host sampo on collection")
                    .changed()
                {
                    game_settings.give_host_sampo = Some(temp)
                }
            }
            {
                let mut temp = game_settings.enemy_hp_mult.unwrap_or(def.enemy_hp_mult);
                if ui
                    .add(
                        Slider::new(&mut temp, 1.0..=1000.0)
                            .logarithmic(true)
                            .text(tr("connect_settings_enemy_hp_scale")),
                    )
                    .changed()
                {
                    game_settings.enemy_hp_mult = Some(temp)
                }
            }
            {
                let mut temp = game_settings
                    .spell_ban_list
                    .clone()
                    .unwrap_or(def.spell_ban_list);
                ui.label("spell ban list, by internal names, comma separated");
                if ui
                    .add_sized(
                        [ui.available_width() - 30.0, 20.0],
                        TextEdit::singleline(&mut temp),
                    )
                    .changed()
                {
                    game_settings.spell_ban_list = Some(temp)
                }
            }
            ui.add_space(10.0);
            {
                let mut temp = game_settings.custom_potions.unwrap_or(def.custom_potions);
                if ui
                    .checkbox(&mut temp, tr("custom_potions"))
                    .on_hover_text(tr("custom_potions_desc"))
                    .changed()
                {
                    game_settings.custom_potions = Some(temp)
                }
                if temp {
                    ui.horizontal(|ui| {
                        ui.label(tr("custom_potion_chance"));
                        let mut temp = game_settings
                            .custom_potion_chance
                            .unwrap_or(def.custom_potion_chance);
                        if ui
                            .add(Slider::new(&mut temp, 5..=100).suffix("%"))
                            .changed()
                        {
                            game_settings.custom_potion_chance = Some(temp)
                        }
                    });
                }
            }
            {
                let mut temp = game_settings.classes.unwrap_or(def.classes);
                if ui
                    .checkbox(&mut temp, tr("classes"))
                    .on_hover_text(tr("classes_desc"))
                    .changed()
                {
                    game_settings.classes = Some(temp)
                }
                if temp {
                    ui.horizontal(|ui| {
                        ui.label(tr("class_drop_chance"));
                        let mut temp = game_settings
                            .class_drop_chance
                            .unwrap_or(def.class_drop_chance);
                        if ui
                            .add(Slider::new(&mut temp, 0..=100).suffix("%"))
                            .on_hover_text(tr("class_drop_chance_desc"))
                            .changed()
                        {
                            game_settings.class_drop_chance = Some(temp)
                        }
                    });
                }
            }
            {
                let mut temp = game_settings.boss_arenas.unwrap_or(def.boss_arenas);
                if ui
                    .checkbox(&mut temp, tr("boss_arenas"))
                    .on_hover_text(tr("boss_arenas_desc"))
                    .changed()
                {
                    game_settings.boss_arenas = Some(temp)
                }
            }
            {
                let mut temp = game_settings.pets.unwrap_or(def.pets);
                if ui
                    .checkbox(&mut temp, tr("pets"))
                    .on_hover_text(tr("pets_desc"))
                    .changed()
                {
                    game_settings.pets = Some(temp)
                }
            }
            ui.add_space(10.0);
            ui.label(tr("tree_title"));
            {
                let mut temp = game_settings.roguelite.unwrap_or(def.roguelite);
                if ui
                    .checkbox(&mut temp, tr("roguelite"))
                    .on_hover_text(tr("roguelite_desc"))
                    .changed()
                {
                    game_settings.roguelite = Some(temp)
                }
            }
            ui.add_space(10.0);
            ui.label("Player settings");
            ui.horizontal(|ui| {
                ui.label(tr("connect_settings_max_players"));
                let mut temp = game_settings.max_players.unwrap_or(def.max_players);
                if ui.add(Slider::new(&mut temp, 2..=250)).changed() {
                    game_settings.max_players = Some(temp)
                }
            });
            // Players are revived with it in this mode, so it's shown next to other revive settings.
            if game_settings.game_mode.unwrap_or(def.game_mode)
                != GameMode::LocalHealth(LocalHealthMode::ReviveOnSpot)
            {
                game_settings.show_starting_health(ui, def.starting_health);
            }
            {
                let mut temp = game_settings.friendly_fire.unwrap_or(def.friendly_fire);
                if ui.checkbox(&mut temp, tr("Enable-friendly-fire")).changed() {
                    game_settings.friendly_fire = Some(temp)
                }
            }
            {
                let mut temp = game_settings.share_gold.unwrap_or(def.share_gold);
                if ui.checkbox(&mut temp, "Share Gold").changed() {
                    game_settings.share_gold = Some(temp)
                }
            }
            // Everyone has the same gold when it's shared, there is nobody to drop it for.
            if !game_settings.share_gold.unwrap_or(def.share_gold) {
                let mut temp = game_settings.drop_gold.unwrap_or(def.drop_gold);
                if ui
                    .checkbox(&mut temp, tr("drop_gold"))
                    .on_hover_text(tr("drop_gold_desc"))
                    .changed()
                {
                    game_settings.drop_gold = Some(temp)
                }
            }
            {
                let mut temp = game_settings.sell_items.unwrap_or(def.sell_items);
                if ui
                    .checkbox(&mut temp, tr("sell_items"))
                    .on_hover_text(tr("sell_items_desc"))
                    .changed()
                {
                    game_settings.sell_items = Some(temp)
                }
                if temp {
                    ui.horizontal(|ui| {
                        ui.label(tr("sell_price_percent"))
                            .on_hover_text(tr("sell_price_percent_desc"));
                        let mut temp = game_settings
                            .sell_price_percent
                            .unwrap_or(def.sell_price_percent);
                        if ui
                            .add(Slider::new(&mut temp, 10..=100).suffix("%"))
                            .changed()
                        {
                            game_settings.sell_price_percent = Some(temp)
                        }
                    });
                }
            }
            {
                let mut temp = game_settings.gun_drops.unwrap_or(def.gun_drops);
                if ui
                    .checkbox(&mut temp, tr("gun_drops"))
                    .on_hover_text(tr("gun_drops_desc"))
                    .changed()
                {
                    game_settings.gun_drops = Some(temp)
                }
                if temp {
                    ui.horizontal(|ui| {
                        ui.label(tr("gun_drop_chance"));
                        let mut temp = game_settings.gun_drop_chance.unwrap_or(def.gun_drop_chance);
                        if ui
                            .add(Slider::new(&mut temp, 1..=100).suffix("%"))
                            .changed()
                        {
                            game_settings.gun_drop_chance = Some(temp)
                        }
                    });
                }
            }
            {
                let mut temp = game_settings.same_loadout.unwrap_or(def.same_loadout);
                if ui
                    .checkbox(&mut temp, tr("Player-have-same-starting-loadout"))
                    .changed()
                {
                    game_settings.same_loadout = Some(temp)
                }
            }
            {
                let mut temp = game_settings.home_on_players.unwrap_or(def.home_on_players);
                if ui
                    .checkbox(&mut temp, "have homing home on players")
                    .changed()
                {
                    game_settings.home_on_players = Some(temp)
                }
            }
            ui.add_space(10.0);
            ui.label("Perks");
            {
                let mut temp = game_settings.randomize_perks.unwrap_or(def.randomize_perks);
                if ui
                    .checkbox(
                        &mut temp,
                        tr("Have-perk-pools-be-independent-of-each-other"),
                    )
                    .changed()
                {
                    game_settings.randomize_perks = Some(temp)
                }
            }
            {
                let mut temp = game_settings
                    .perk_ban_list
                    .clone()
                    .unwrap_or(def.perk_ban_list);
                ui.label("perk ban list, by internal names, comma separated");
                if ui
                    .add_sized(
                        [ui.available_width() - 30.0, 20.0],
                        TextEdit::singleline(&mut temp),
                    )
                    .changed()
                {
                    game_settings.perk_ban_list = Some(temp)
                }
            }
            {
                let mut temp = game_settings
                    .disabled_globals
                    .clone()
                    .unwrap_or(def.disabled_globals);
                ui.label("global perks to ignore, by internal names, comma separated, will cause undefined behaviour do not report issues, find list in perk_fns.lua");
                if ui
                    .add_sized(
                        [ui.available_width() - 30.0, 20.0],
                        TextEdit::singleline(&mut temp),
                    )
                    .changed()
                {
                    game_settings.disabled_globals = Some(temp)
                }
            }
            if ui.button(tr("apply_default_settings")).clicked() {
                *game_settings = GameSettings::default()
            }
        });
    }
}

impl GameSettings {
    fn show_starting_health(&mut self, ui: &mut Ui, default: u32) {
        ui.horizontal(|ui| {
            ui.label(tr("starting_health"))
                .on_hover_text(tr("starting_health_desc"));
            let mut temp = self.starting_health.unwrap_or(default);
            let mut changed = false;
            for preset in [100, 200] {
                changed |= ui
                    .selectable_value(&mut temp, preset, preset.to_string())
                    .changed();
            }
            changed |= ui.add(Slider::new(&mut temp, 10..=1000)).changed();
            if changed {
                self.starting_health = Some(temp)
            }
        });
    }
}

#[cfg(test)]
mod test {
    use super::{DefaultSettings, GameMode, GameSettings, LocalHealthMode};
    use crate::lang::tr;
    use eframe::egui::{
        CentralPanel, Context, Event, Modifiers, PointerButton, Pos2, RawInput, Shape,
    };

    fn collect_texts(shape: &Shape, texts: &mut Vec<(String, Pos2)>) {
        match shape {
            Shape::Text(text) => texts.push((
                text.galley.text().to_string(),
                text.visual_bounding_rect().center(),
            )),
            Shape::Vec(shapes) => shapes.iter().for_each(|s| collect_texts(s, texts)),
            _ => {}
        }
    }

    /// Runs a single frame of the editor, returns all texts on the screen and where they are.
    fn show(ctx: &Context, settings: &mut GameSettings, events: Vec<Event>) -> Vec<(String, Pos2)> {
        let input = RawInput {
            events,
            ..Default::default()
        };
        let output = ctx.run(input, |ctx| {
            CentralPanel::default().show(ctx, |ui| settings.show_editor(ui, true));
        });
        let mut texts = Vec::new();
        for clipped in &output.shapes {
            collect_texts(&clipped.shape, &mut texts);
        }
        texts
    }

    fn click(ctx: &Context, settings: &mut GameSettings, text: &str) {
        let texts = show(ctx, settings, Vec::new());
        let (_, pos) = texts
            .iter()
            .find(|(t, _)| t == text)
            .unwrap_or_else(|| panic!("{text:?} isn't on the screen: {texts:?}"));
        for pressed in [true, false] {
            let button = Event::PointerButton {
                pos: *pos,
                button: PointerButton::Primary,
                pressed,
                modifiers: Modifiers::NONE,
            };
            show(ctx, settings, vec![Event::PointerMoved(*pos), button]);
        }
    }

    #[test]
    fn revive_mode_and_starting_health_can_be_picked() {
        let ctx = Context::default();
        let mut settings = GameSettings::default();

        click(&ctx, &mut settings, &tr("Local-health-revive-on-spot"));
        assert_eq!(
            settings.game_mode,
            Some(GameMode::LocalHealth(LocalHealthMode::ReviveOnSpot))
        );
        let texts = show(&ctx, &mut settings, Vec::new());
        assert!(texts.iter().any(|(t, _)| *t == tr("revive_time")));
        let max_hp_loss = tr("Health-percent-lost-on-reviving");
        assert!(!texts.iter().any(|(t, _)| *t == max_hp_loss));

        assert!(texts.iter().any(|(t, _)| *t == tr("self_revive_time")));

        assert_eq!(settings.starting_health, None);
        click(&ctx, &mut settings, "200");
        assert_eq!(settings.starting_health, Some(200));
    }

    #[test]
    fn selling_can_be_turned_off() {
        let ctx = Context::default();
        let mut settings = GameSettings::default();
        let is_price_shown = |settings: &mut GameSettings| {
            let texts = show(&ctx, settings, Vec::new());
            texts.iter().any(|(t, _)| *t == tr("sell_price_percent"))
        };

        assert!(is_price_shown(&mut settings));
        click(&ctx, &mut settings, &tr("sell_items"));
        assert_eq!(settings.sell_items, Some(false));
        assert!(!is_price_shown(&mut settings));
    }

    #[test]
    fn gun_drops_can_be_turned_off() {
        let ctx = Context::default();
        let mut settings = GameSettings::default();
        click(&ctx, &mut settings, &tr("gun_drops"));
        assert_eq!(settings.gun_drops, Some(false));
        let texts = show(&ctx, &mut settings, Vec::new());
        assert!(!texts.iter().any(|(t, _)| *t == tr("gun_drop_chance")));
    }

    #[test]
    fn dropping_gold_can_be_turned_off() {
        let ctx = Context::default();
        let mut settings = GameSettings::default();
        click(&ctx, &mut settings, &tr("drop_gold"));
        assert_eq!(settings.drop_gold, Some(false));

        settings.share_gold = Some(true);
        let texts = show(&ctx, &mut settings, Vec::new());
        assert!(!texts.iter().any(|(t, _)| *t == tr("drop_gold")));
    }

    #[test]
    fn custom_potions_are_off_until_they_are_turned_on() {
        let ctx = Context::default();
        let mut settings = GameSettings::default();
        assert!(!DefaultSettings::default().custom_potions);
        click(&ctx, &mut settings, &tr("custom_potions"));
        assert_eq!(settings.custom_potions, Some(true));
    }

    #[test]
    fn chance_of_custom_potions_is_shown_only_with_them() {
        let ctx = Context::default();
        let mut settings = GameSettings::default();
        let is_chance_shown = |settings: &mut GameSettings| {
            let texts = show(&ctx, settings, Vec::new());
            texts.iter().any(|(t, _)| *t == tr("custom_potion_chance"))
        };
        assert!(!is_chance_shown(&mut settings));
        settings.custom_potions = Some(true);
        assert!(is_chance_shown(&mut settings));
    }

    #[test]
    fn pets_can_be_turned_off() {
        let ctx = Context::default();
        let mut settings = GameSettings::default();
        assert!(DefaultSettings::default().pets);
        click(&ctx, &mut settings, &tr("pets"));
        assert_eq!(settings.pets, Some(false));
    }

    #[test]
    fn chance_of_class_drops_is_shown_only_with_classes() {
        let ctx = Context::default();
        let mut settings = GameSettings::default();
        let is_chance_shown = |settings: &mut GameSettings| {
            let texts = show(&ctx, settings, Vec::new());
            texts.iter().any(|(t, _)| *t == tr("class_drop_chance"))
        };
        assert!(!is_chance_shown(&mut settings));
        settings.classes = Some(true);
        assert!(is_chance_shown(&mut settings));
    }

    #[test]
    fn classes_and_arenas_are_off_until_they_are_turned_on() {
        let ctx = Context::default();
        let mut settings = GameSettings::default();
        assert!(!DefaultSettings::default().classes);
        assert!(!DefaultSettings::default().boss_arenas);
        click(&ctx, &mut settings, &tr("classes"));
        assert_eq!((settings.classes, settings.boss_arenas), (Some(true), None));
        click(&ctx, &mut settings, &tr("boss_arenas"));
        assert_eq!(settings.boss_arenas, Some(true));
    }

    #[test]
    fn upgrade_tree_is_off_until_it_is_turned_on() {
        let ctx = Context::default();
        let mut settings = GameSettings::default();
        assert!(!DefaultSettings::default().roguelite);
        click(&ctx, &mut settings, &tr("roguelite"));
        assert_eq!(settings.roguelite, Some(true));
    }

    /// Lobby list relies on this to show game mode of other lobbies.
    #[test]
    fn game_mode_survives_lobby_data() {
        for mode in [
            GameMode::SharedHealth,
            GameMode::LocalHealth(LocalHealthMode::Normal),
            GameMode::LocalHealth(LocalHealthMode::Alternate),
            GameMode::LocalHealth(LocalHealthMode::PermaDeath),
            GameMode::LocalHealth(LocalHealthMode::PvP),
            GameMode::LocalHealth(LocalHealthMode::ReviveOnSpot),
        ] {
            assert_eq!(mode.to_string().parse(), Ok(mode));
        }
    }

    #[test]
    fn settings_saved_by_official_version_still_load() {
        let settings: GameSettings =
            ron::from_str("(seed: 5, game_mode: Some(LocalHealth(Alternate)))").unwrap();
        assert_eq!(
            settings.game_mode,
            Some(GameMode::LocalHealth(LocalHealthMode::Alternate))
        );
        assert_eq!(settings.starting_health, None);
        assert_eq!(settings.revive_time, None);
    }

    #[test]
    fn settings_with_removed_options_still_load() {
        let settings: GameSettings = ron::from_str(
            "(revive_time: Some(5), revive_at_checkpoint: Some(false), \
             revive_in_safe_room: Some(true), mage_with_a_gun: Some(true), classes: Some(true))",
        )
        .unwrap();
        assert_eq!(settings.revive_time, Some(5));
        assert_eq!(settings.self_revive_time, None);
        assert_eq!(settings.classes, Some(true));
    }

    #[test]
    fn new_settings_reach_other_players() {
        let settings = GameSettings {
            game_mode: Some(GameMode::LocalHealth(LocalHealthMode::ReviveOnSpot)),
            revive_time: Some(7),
            self_revive_time: Some(45),
            starting_health: Some(200),
            sell_items: Some(false),
            sell_price_percent: Some(75),
            drop_gold: Some(false),
            custom_potions: Some(true),
            custom_potion_chance: Some(65),
            gun_drops: Some(false),
            gun_drop_chance: Some(80),
            classes: Some(true),
            class_drop_chance: Some(35),
            pets: Some(false),
            boss_arenas: Some(true),
            roguelite: Some(true),
            roguelite_levels: [("mana_max".to_string(), 1)].into(),
            ..Default::default()
        };
        let received: GameSettings = bitcode::decode(&bitcode::encode(&settings)).unwrap();
        assert_eq!(received, settings);
    }
}
