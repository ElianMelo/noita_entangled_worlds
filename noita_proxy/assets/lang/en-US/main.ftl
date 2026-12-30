connect_steam = Connect using steam
connect_steam_create = Create lobby
connect_steam_connect = Connect to lobby in clipboard
connect_steam_workaround_label = Connect by pasting lobby id in this field: (In case you are using Wayland and the normal way doesn't work)
connect_steam_connect_2 = Connect to lobby in the text field
connect_steam_connect_invalid_lobby_id = Clipboard does not contain a lobby code

connect_ip = Connect using ip

lang_picker = Choose a language

button_confirm = Confirm
button_continue = Continue
button_retry = Retry
button_select_again = Select again
button_back = Back

button_set_lang = Select language
button_open_discord = Discord server

modman = Mod manager
modman_found_automatically = Found a path automatically:
modman_use_this = Use this one
modman_select_manually = Select manually
modman_path_to_exe = Select path to noita.exe
modman_invalid_path = This path is not valid
modman_downloading = Downloading mod...
modman_receiving_rel_info = Receiving release info...
modman_unpacking = Unpacking mod...
modman_installed = Mod has been installed!
modman_will_install_to = Proxy will install the mod to:
modman_another_path = Select a different path

player_host = Host
player_me = Me
player_player = Player

version_latest = (latest)
version_check_failed = (could not check for updates)
version_checking = (checking for updates)
version_new_available = Update available to { $new_version }

selfupdate = Self update
selfupdate_confirm = Confirm update
selfupdate_receiving_rel_info = Receiving release info...
selfupdate_updated = Proxy updated! Restart it now.
selfupdate_unpacking = Unpacking...

noita_not_yet = Not yet ready. Please wait before starting noita.
noita_can_connect = Awaiting Noita connection. It's time to start new game in Noita now!
noita_connected = Local Noita instance connected.

netman_save_lobby = Save lobby id to clipboard
netman_show_settings = Show settings screen
netman_apply_settings = Apply settings to be used in the next run
apply_default_settings = Resets settings to default

ip_note = Note: steam networking is more reliable. Use it, if possible.
ip_connect = Connect to IP
ip_host = Create a server

error_occured = An error occured:
error_missing_version_field = Lobby does not have a version field. The lobby was created by an old proxy version.
error_version_mismatch = Lobby was created by proxy with a different version: { $remote_version }. You have { $current_version } currently installed.
error_lobby_does_not_exist = Lobby does not exist. ensure your steam networking settings above mina color picker in main menu match the hosts.

launcher_already_started = Noita is already started.
launcher_no_command = Can't start noita: no launch command.
launcher_no_command_2 = Launch command can be specified with --launch-cmd <command> option.
launcher_no_command_3 = You can put `noita_proxy --launch-cmd "%command%"` in steam's launch options to intercept whatever command steam uses to start the game.
launcher_start_game = Start noita
launcher_end_run = End run
launcher_end_run_confirm = Confirm
launcher_only_when_awaiting = Can only launch the game in "waiting for noita connection" state.

connect_settings = Game settings
connect_settings_debug = Debug settings
connect_settings_debug_en = Debug/cheat mode
connect_settings_debug_fixed_seed = Use fixed seed
connect_settings_seed = Seed:
connect_settings_max_players = Max players
connect_settings_wsv = World sync version to use:
connect_settings_player_tether = Player tether enabled
connect_settings_player_tether_desc = Player tether: Teleports clients to host if they get far enough.
connect_settings_player_tether_length = Tether length
connect_settings_item_dedup = Deduplicate (sync) items spawned by world generation.
connect_settings_enemy_hp_scale = Enemy hp scale.
connect_settings_local = Local settings
connect_settings_autostart = Start the game automatically

## Game settings

Player-have-same-starting-loadout = Players have the same starting loadout
connect_settings_spacewars = Allow using steam networking even if you don't have the game on steam, in case you have the gog version of the game. All players need this ticked to work, restart proxy to take effect
Health-per-player = Health per player
Enable-friendly-fire = Enable friendly fire, allows picking teams in game settings
Have-perk-pools-be-independent-of-each-other = Have perk pools be independent of each other
Amount-of-chunks-host-has-loaded-at-once-synced-enemies-and-physics-objects-need-to-be-loaded-in-by-host-to-be-rendered-by-clients = Amount of chunks host has loaded at once, synced enemies and physics objects need to be loaded in by host to be rendered by clients
local_health_desc_1 = Every player has their own health, run ends when all player are dead.
local_health_desc_2 = There is a respawn mechanic.
Health-percent-lost-on-reviving = Percent of Max HP lost on reviving
global_hp_loss = Lose HP globally
local_health_alternate_dont_run = Reviving statue does not run
revive_on_drop = Revive player anywhere when dropping heart
revive_on_spot_desc = Dead players leave a heart where they died, and it never moves. A living teammate can revive them there by standing next to it for long enough. If nobody comes, they can come back by themselves after some time, at the last Holy Mountain they were in, or at the start. They return with the starting health, and don't lose any max health. This only works while another player is alive: when the last one dies, the run ends.
revive_time = Seconds needed to revive
self_revive_time = Seconds until dead players can come back by themselves
self_revive_time_desc = After this time they can press R to come back at the last Holy Mountain they were in, or at the start. This isn't possible during a boss fight, or when nobody else is alive. The key can be changed in the mod settings in Noita.
gun_drops = Enemies with guns can drop them
gun_drops_desc = Hiisi with guns sometimes drop them: rifles, shotguns, sniper rifles, pistols, SMGs and revolvers. Every gun has its own fire rate and a magazine, press R to reload. Guns that drop later do more damage. They only take spells that change shots. With classes on, they leave drop bags instead of guns.
gun_drop_chance = Drop chance
pets = Pets
pets_desc = Every player has a horse that follows them, and flies when it can't walk. It's only for looks. Press P to hide or call yours. The key can be changed in the mod settings in Noita.
drop_gold = Allow dropping gold for teammates
drop_gold_desc = Press H to drop 10 gold, or hold it to drop more. Whoever touches the gold first gets it. The key can be changed in the mod settings in Noita.
custom_potions = Custom potions
custom_potions_desc = Adds two new liquids to random potions. Jumpscare: whoever touches it gets a scary face with a loud noise. Heal: restores the health of whoever touches it.
custom_potion_chance = Chance of random potions being custom
classes = Classes
classes_desc = At the start of a run everyone picks a class, and is then offered only things made for it. Warrior: eight types of melee weapons that also break blocks, parts for them (B), a dash (Q), much more health and less damage taken. Attacks use stamina. Mage: stronger wands and spells. Gunner: guns with elements like fire, electricity or black holes, skins, and attachments for them. Summoner: staffs that call creatures to fight for you. Horse tamer: eight breeds of horses to ride, each with its own attack, and nothing can hurt you while they dash or leap. Druid: staffs that turn you into eight animals, each with its own health, resistances, attack, way to move and second ability (Q). When an animal has no health left you are human again until it has recovered. Weapons are weak and have few slots at first, buy levels with more damage and slots, and parts for them (B). Other spells in melee weapons, staffs, horses and animals are cast by every hit. Perks in Holy Mountains are also picked for your class. Enemies leave drop bags with something for the class of whoever opens them. The class can't be changed during the run.
class_drop_chance = Chance of enemies leaving a drop bag
class_drop_chance_desc = There is only one bag for the whole team, and whoever opens it gets something for their class: a melee weapon, a staff, a wand, a spell, a horse or a gun. It can be thrown to a teammate. Strong enemies leave bags twice as often, bosses always. Enemies with guns use the drop chance of guns if that is higher.
boss_arenas = Boss arenas
boss_arenas_desc = Every level gets a gate to a boss arena, close to the portal to the Holy Mountain. One player at the gate is enough to start the fight, all living players are pulled into the arena. Bosses get stronger with every level and with more players. Beating one gives everyone gold and a new item to choose, and revives those who died. You can skip the arenas.
sell_items = Allow selling items and potions
sell_items_desc = Hold G for a second to sell the wand, potion or item in your hand for gold. The key can be changed in the mod settings in Noita.
sell_price_percent = Sell price
sell_price_percent_desc = How much of its value an item is sold for. Potions are worth less when they aren't full.
starting_health = Starting health
starting_health_desc = Only applies to new runs. With shared health, this is the health for the first player, and "Health per player" is added for everyone else.
no_material_damage = No material damage
perma_death = Perma death
physics_damage = Physics damage
shared_health_desc_1 = Health is shared, but scales with player count.
shared_health_desc_2 = Percentage-based damage and full heals are adjusted.
shared_health_desc_3 = The original mode.
Local-health = Local health
Local-health-alt = Local health alternate
Local-health-revive-on-spot = Local health, revive where you died
Local-health-perma = Local health perma death
Shared-health = Shared health
Game-mode = Game mode
world-sync-is-pixel-sync-note = Note: World sync refers to the part that syncs pixels(materials) of the world. Enemies and other entities aren't affected by this.
Higher-values-result-in-less-performance-impact = Higher values result in less performance impact.
World-will-be-synced-every-this-many-frames = World will be synced every this many frames.

## Savestate

New-game = New game
Continue = Continue
savestate_desc = Savestate from a previous run has been detected. Do you wish to continue that run, or to start a new game (and reset the savestate)?
An-in-progress-run-has-been-detected = An in-progress run has been detected.

## Player appearance

Gem = Gem
Amulet = Amulet
Crown = Crown
Cape-edge-color = Cape edge color
Cape-color = Cape color
Forearm-color = Forearm color
Arm-color = Arm color
Alt-color = Alt color
Main-color = Main color
Reset-colors-to-default = Reset colors to default
Shift-hue = Shift hue

## Connected

Show-debug-info = Show debug/connection info
hint_spectate = Use [',' or d-pad-left] and ['.' or d-pad-right] keys to spectate over other players. '/' for self
hint_ping = [Middle mouse button or right thumb stick] spawns a ping
Show-debug-plot = Show debug plot
Record-everything-sent-to-noita = Record EVERYTHING sent to noita.

## IP Connect

ip_could_not_connect = Could not connect
ip_wait_for_connection = Connecting to ip...
## Info

info_stress_tests = We're doing public lobbies (a.k.a stress tests) every saturday, 18:00 UTC. Join our discord for more info.
Info = Info
## Local settings

connect_settings_random_ports = Don't use a predetermined port. Makes things a bit more robust and allows multiple proxies to be launched on the same computer, but Noita will have to be launched through the proxy.

## UX settings

ping-note = Ping arrow parameters
ping-lifetime = Ping arrow lifetime in seconds.
ping-scale = Ping arrow size.
ping-lifetime-tooltip = This parameter changes how much frames (seconds*60, since game is supposed to run 60 fps?) ping arrow lives. Range: 0-60 seconds.
ping-scale-tooltip = This parameter changes size of ping arrow. I dont know which units it is, but range is 0-1.5 units.

hide-cursors-checkbox = Disable others' cursors
hide-cursors-checkbox-tooltip = Sometimes you can confuse your friends' cursors with yours. In that case, you can disable them altogether with this checkbox.
## Steam connect

Switch-mode-and-restart = Switch mode and restart
Make-lobby-public = Make lobby public
## Lobby list

Open-lobby-list = Open lobby list
Only-EW-lobbies = Only EW lobbies
Join = Join
Not-Entangled-Worlds-lobby = Not Entangled Worlds lobby
No-public-lobbies-at-the-moment = No public lobbies at the moment :(
Lobby-list-pending = Lobby list pending...
Refresh = Refresh
Lobby-list = Lobby list

## Gamemode names

game_mode_Shared = Shared health
game_mode_LocalNormal = Local health
game_mode_LocalPermadeath = Local health (Permadeath)
game_mode_LocalAlternate = Local health (Alternate)
game_mode_LocalReviveOnSpot = Local health (Revive where you died)
game_mode_PvP = PvP


## Upgrade tree

roguelite = Use the upgrade tree
roguelite_desc = Everyone earns coins for the team: for killing enemies, picking up wands, taking perks, buying things in shops and reaching new levels. The host spends them on upgrades that make every next run easier. Coins and upgrades are saved on the host's computer, and aren't lost when a run ends.
tree_title = Upgrade Tree
tree_upgrades = Upgrades
tree_total_earned = Coins earned so far
tree_use = Use the tree in this lobby
tree_reset_view = Center the view
tree_reset = Reset the tree
tree_reset_ask = What do you want to reset?
tree_reset_upgrades = Upgrades, and get { $v } coins back
tree_reset_upgrades_desc = Removes all upgrades and gives back the coins that were paid for them, so you can pick others.
tree_reset_everything = Everything, coins too
tree_reset_everything_desc = Starts over with no upgrades and no coins. The old tree is kept next to the save file, as roguelite.ron.before_reset.
tree_reset_cancel = Cancel
tree_off = The tree is off: this run doesn't use upgrades and doesn't give coins. You can still turn it on.
tree_off_until_next_run = The tree is off in this run. If you turn it on now, it starts working in the next one.
tree_off_client = The host hasn't turned the tree on for this run.
tree_client = This is the host's tree. Everyone earns coins for it, and the host picks the upgrades.
tree_next_run = The run has already started. What you buy now starts working in the next one.
tree_before_run = Click an upgrade to buy it. Drag to move around, scroll to zoom.
tree_now = Now
tree_next = Next level
tree_pending = Starts working in the next run
tree_max = MAX
tree_max_desc = Highest level reached
tree_unlocked = Everybody has it from the start
tree_buy = Click to buy for { $v } coins
tree_cost = Costs { $v } coins
tree_locked = Needs { $v } first
tree_missing = { $v ->
    [one] You need { $v } more coin
   *[other] You need { $v } more coins
}

tree_wand_offer = Wand Offering
tree_wand_offer_desc = Every player can pick one of several random wands at the start of a run.
tree_wand_offer_effect = pick 1 of 3 wands
tree_offer_choices = More Choices
tree_offer_choices_desc = More wands to pick from at the start.
tree_offer_choices_effect = +{ $v } { $v ->
    [one] wand
   *[other] wands
}
tree_offer_tier = Finer Wands
tree_offer_tier_desc = What is offered is like things found deeper in the world. Only one upgrade counts in the first level of a run, two in the second one, and so on.
tree_offer_tier_effect = wands from { $v } { $v ->
    [one] level
   *[other] levels
} deeper
tree_start_spells = Spell Pouch
tree_start_spells_desc = Everyone starts with random spells in their inventory.
tree_start_spells_effect = { $v } { $v ->
    [one] spell
   *[other] spells
}
tree_mana_max = Deep Mana
tree_mana_max_desc = Wands get more mana when somebody picks them up for the first time.
tree_mana_max_effect = +{ $v }% max mana
tree_mana_charge = Mana Flow
tree_mana_charge_desc = Wands recharge mana faster, starting from the first time somebody picks them up.
tree_mana_charge_effect = +{ $v }% mana charge speed
tree_cast_speed = Quick Hands
tree_cast_speed_desc = Less waiting between shots, with all wands.
tree_cast_speed_effect = -{ $v }% cast delay and recharge time
tree_wand_slots = Longer Wands
tree_wand_slots_desc = Wands get more slots for spells when somebody picks them up for the first time.
tree_wand_slots_effect = +{ $v } { $v ->
    [one] slot
   *[other] slots
}
tree_max_health = Vitality
tree_max_health_desc = Everyone starts with more health.
tree_max_health_effect = +{ $v } max health
tree_resist = Thick Robe
tree_resist_desc = Everyone takes less damage.
tree_resist_effect = -{ $v }% damage taken
tree_levitation = Light Feet
tree_levitation_desc = Levitation lasts longer.
tree_levitation_effect = +{ $v }% levitation
tree_move_speed = Swift Boots
tree_move_speed_desc = Everyone runs faster.
tree_move_speed_effect = +{ $v }% movement speed
tree_start_potion = Alchemist's Gift
tree_start_potion_desc = Everyone starts with random potions, on top of the usual one.
tree_start_potion_effect = +{ $v } { $v ->
    [one] potion
   *[other] potions
}
tree_damage = Raw Power
tree_damage_desc = Everything shot by players deals more damage.
tree_damage_effect = +{ $v }% damage
tree_crit = Weak Spots
tree_crit_desc = Everything shot by players has a higher chance of a critical hit.
tree_crit_effect = +{ $v }% critical hit chance
tree_bounty = Bounty Hunter
tree_bounty_desc = Harder enemies and bosses give more coins.
tree_bounty_effect = +{ $v } { $v ->
    [one] coin
   *[other] coins
} for each
tree_start_gold = Inheritance
tree_start_gold_desc = Everyone starts with some gold.
tree_start_gold_effect = { $v } gold
tree_gold_bonus = Golden Touch
tree_gold_bonus_desc = Gold nuggets are worth more.
tree_gold_bonus_effect = +{ $v }% gold
tree_perk_reroll = Friendly Gods
tree_perk_reroll_desc = Rerolling perks starts at a lower price. It still doubles every time.
tree_perk_reroll_effect = { $v ->
    [1] half of the price
   *[other] a quarter of the price
}
tree_extra_perk = Generous Gods
tree_extra_perk_desc = More perks to choose from in every Holy Mountain.
tree_extra_perk_effect = +{ $v } { $v ->
    [one] perk
   *[other] perks
} to choose from
tree_start_perk = Blessed
tree_start_perk_desc = Every player can pick one of three perks at the start of a run.
tree_start_perk_effect = pick 1 of 3 perks{ $v ->
    [one] {""}
   *[other] , { $v } times
}
tree_coin_gain = Greed
tree_coin_gain_desc = Everything gives more coins for this tree.
tree_coin_gain_effect = +{ $v }% coins
tree_level_coins = Pathfinder
tree_level_coins_desc = Reaching a new level gives more coins.
tree_level_coins_effect = +{ $v } coins for each level
