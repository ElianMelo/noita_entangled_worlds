# Releases

- **Windows only.** Build and upload only the Windows files. Ignore Linux and macOS: don't add build jobs for them to `.github/workflows/release.yml`, and don't wait for or fix builds for them.
- The mod is compiled on a Linux runner, and the publishing step runs on one too. Both are part of the Windows release, so keep them.
- Pushing a `v*` tag builds and publishes the release. Branch pushes don't build one, keep it that way.
- Before tagging: set the version in `noita_proxy/Cargo.toml` and `noita_proxy/Cargo.lock`, and write `last_release_notes.md` (it becomes the release text, and the launcher shows the part above "## Installation"). Tag from `custom-revive-and-health`, and check first that the tag doesn't exist yet.
- The release has four files: `noita_proxy-win.zip`, `quant.ew.zip`, `noita_ew_launcher.exe` and `launcher.json`. The launcher reads `launcher.json` from the latest release to find updates. `scripts/ci_launcher_manifest.py` writes it.
- Players on different versions can't play together, so every release makes everyone update. Prefer one release with several changes.

# Project

Custom fork of [Noita Entangled Worlds](https://github.com/IntQuant/noita_entangled_worlds) (based on v1.6.8), for playing with friends.

- `quant.ew/`: the Noita mod, in Lua. Systems are in `quant.ew/files/system/<name>/<name>.lua` and are loaded in `quant.ew/init.lua`.
- `noita_proxy/`: the lobby and networking app, in Rust.
- `launcher/`: installs and updates the proxy, the mod and itself, in Rust.
- `ewext/`: native part of the mod, in Rust. It syncs enemies and items.

The folder is inside the Noita install. `../mods/quant.ew` and `../noita_proxy` are the installed copies that the user plays with. Don't change them, and don't start or close Noita or the proxy, unless the user asks.

# What this fork adds

| Feature | Where | Lobby settings |
| --- | --- | --- |
| Revive where you died, or by yourself at the last holy mountain (press R) | `revive_on_spot`, `local_health` | `revive_time`, `self_revive_time` |
| Starting health, also the health after a revive in that mode | `util.lua`, `revive_on_spot` | `starting_health` |
| Watching teammates while dead | `spectate`, `revive_on_spot` | none, `auto_spectate` in the mod settings |
| Selling the held item (hold G) | `sell_items` | `sell_items`, `sell_price_percent` |
| Enemies drop their guns, or drop bags with classes on | `gun_drops`, `entity_sync_helper` | `gun_drops`, `gun_drop_chance` |
| Elements, skins and attachments of guns (press B) | `gun_drops` | `classes` |
| Magazines and fire modes of all guns (press R) | `gun_drops/magazines.lua` | same as `gun_drops` |
| Levels of guns, melee weapons, horses, druid staffs and staffs, and buying them (press B) | `core/item_level.lua`, `gun_drops/gunsmith.lua` | none |
| Classes: warrior, mage, gunner, summoner, horse tamer, druid | `classes` | `classes`, off by default |
| Drop bags with something for the class of whoever opens them | `classes/drops.lua` | `class_drop_chance` |
| Horses that follow players (press P) | `pets` | `pets` |
| Shelves of shops in Holy Mountains, also when they were built in another player's game | `shop_shelves`, `wang_hooks` | none |
| Boss arenas next to the portals | `boss_arenas` | `boss_arenas`, off by default |
| Dropping gold for teammates (press H) | `drop_gold` | `drop_gold`, always off when gold is shared |
| Jumpscare and heal potions | `custom_potions` | `custom_potions`, off by default, `custom_potion_chance` |
| Dropping perks: hover over a perk icon | `core/perk_removal.lua`, `perk_drop` | none, always on |
| Upgrade tree, kept between runs | `roguelite` in the mod, `roguelite.rs`, `roguelite/` and `net/roguelite_sync.rs` in the proxy | `roguelite` |

In the revive where you died mode, max health is never lost. The user asked for that. Hearts never move and dead players are never teleported to teammates, the user asked for that too, as it caused stuck hearts. Whoever isn't revived in time comes back at their own safe point: where they first stood in the last holy mountain, or the start of the world. `settle` has to follow every revive, dead players can watch somebody far away and the world around their heart isn't loaded then. Nobody can come back unless somebody else is alive and connected, the run ends then like in the original, the user asked for that. `is_anyone_alive` in `local_health` decides it, use it for every new way to revive.

# The ending

It ends with a fight between the players, the last one alive wins. That comes from the original project (`ending`, `end_fight`). `revive_for_ending` in `local_health` brings everyone who is dead into it, and nobody may come back once `ending_game_completed` is set, or the fight never ends. Check that for every new way to revive.

In a game with v1.6.813, a player with full health was deleted during that fight. What did it isn't known, but some things in the game do that, whatever the health is (`convert_entities` in `MagicConvertMaterialComponent`, like the touch spells). The player had no body then, and the others still counted them as alive, so the fight never ended. `replace_lost_body` in `local_health` makes the body again from a copy that is up to 5 seconds old, and it dies normally.

# Adding a lobby setting

1. Add it to `GameSettings`, `DefaultSettings` and the editor in `noita_proxy/src/game_settings.rs`.
2. Send it to the mod in `noita_proxy/src/net.rs` with `try_ws_write_option`. Lua reads it as `ctx.proxy_opt.<name>`.
3. Add its texts to `noita_proxy/assets/lang/en-US/main.ftl` and `pt-BR/main.ftl`.

Health in Lua is in units of 25: 4 is shown as 100.

# Guns

With classes on, guns have elements, skins, slots and attachments. There was a separate "mage with a gun" option for that before, it's gone. Without classes, enemies drop simple guns.

Elements, attachments and the shot are all spells in the gun, that's how they are synced and saved. The element is in the first slot and the shot in the last one. All numbers and prices are in `gun_drops/parts.lua`, elements in `gun_drops/elements.lua`.

To add an element: add it to `elements.lua`, with files for what it does to enemies in `gun_drops/elements/`, and add its colors to `ELEMENTS` in `scripts/make_class_art.py`. Melee weapons, horses and animals of druids use the same elements, but `classes/melee.lua` applies them there. An element with `only_for` is only for `guns` or `weapons`, `instead` is what old weapons with it get. Nothing on melee weapons may hurt players, the user asked for that, so they have a shockwave instead of explosions.

To add an attachment: add it to `ATTACHMENTS` in `parts.lua`, draw its icon in `scripts/make_gun_art.py` (it draws the skins too), and run that script. Don't rename ids, they are in saved guns.

New guns are drawn in that script too. Whoever holds a gun counts its rounds, they are saved in the gun. How a gun shoots (`delay`, `magazine`, `mode`) is in `SHOTS` in `parts.lua`, every gun has to feel different, the user asked for that.

Guns only take spells that change shots, `weapon_lock.lua` puts everything else on the ground. Attachments and spells can't make a gun more than `MAX_FASTER` percent faster, and bonuses of the game's damage spells are smaller for weak shots.

# Damage of weapons

The user asked for low, fixed damage that players improve themselves. Numbers in `gun_drops/parts.lua` and `classes/info.lua` are for level 1 and should stay low, and nothing may grow by itself with every stage: levels are bought in the shop, the other bonuses come from parts, elements and spells in the slots. `core/item_level.lua` has the prices, how much every level adds, which level is found, and which one can be bought. The limit is how far the player has got.

At first, weapons should be about as weak as the starting wand of the game (7 to 10 damage per second), with few slots and often without an element, the user asked for that. Every bought level adds damage and one slot, up to `MAX_SLOTS`. `get_slots` and `roll_element` in `item_level.lua` decide what weapons have when they are found. The "Finer Wands" upgrade counts step by step (`get_tier` in `wand_offer.lua`), as it gave strong weapons at the start of a run before.

- Damage of a gun is in `parts.lua` and in the file of its bullet, both have to be the same. Guards and riflemen of summoners shoot these bullets too.
- Staffs can't be improved in the shop, so creatures still get stronger with every stage and with the level of the staff.
- Guns without slots (when classes are off) have the level of the stage, as nothing can be bought for them.

# Classes

`classes/info.lua` has all weapons of warriors, summoned creatures, class perks and numbers. Melee weapons, staffs, horses, druid staffs and guns are wands with one frozen spell in the last slot. `scripts/make_class_art.py` draws the weapons and staffs. Don't rename ids, they are in saved wands.

Perks of the game that change the slots of wands don't know that the last slot is the weapon itself. `gun_drops/perks.lua` replaces what they do, and `gun_drops/weapon_repair.lua` repairs weapons that have lost that spell. Check new ways to change slots for the same problem.

The spell of a melee weapon only creates an invisible projectile (`blade.xml`). `classes/melee.lua` sees it and does the attack: it moves the pictures and finds out who is hit, for all players in every game. What is seen has to be what hits, like in Terraria, the user asked for that: the tip of the picture and the edge of the trail are always at the `reach` of the weapon. `classes/warrior.lua` has fury, the dash and healing for kills.

Attacks cost stamina (`stamina.lua`, the player's own game counts it) and break blocks (`dig` in `melee.lua`). Parts for melee weapons are in `melee_parts.lua`, with the same functions as `gun_drops/parts.lua`, so `fitting.lua` and the shop work with both. To add a part: add it there, draw its icon in `scripts/make_melee_part_art.py`, and run that script. `part_kit.lua` has what parts of melee weapons and horses share.

Other spells in melee weapons, staffs, horses and druid staffs are cast by every hit, not one after another like in a wand, the user asked for that. `gun.lua` keeps them out of the game's deck, `spell_caster.lua` runs the game's own code for them, and `on_hit.lua` decides what a hit casts, with mana and a short wait. Spells that change shots make the hit itself stronger. Only the game of the attacker decides, the others are told.

Whoever holds a horse rides it: `riding.lua` moves the picture and changes how fast its rider is, attacks and trampling are in `horse_attacks.lua`. Every breed has its own attack, the user asked for that, so a new breed needs a new one. Riders are only protected while the horse runs over enemies in an attack, not during kicks or the swarm. What goes on without the rider (wild horses, waves, images, flames) is an effect there, and what a breed does all the time (movement bar, swarm, hopping, images) is in `habits`. Every game works that out by itself from what it sees, `read_power` sends the parts where a small difference would matter. Breeds are in `info.HORSES`, their parts in `horse_parts.lua`, and `scripts/make_horse_art.py` draws all of it.

Enemies leave drop bags, never finished weapons. There is one bag for the whole team, and the class is read when it's opened. The user asked for that, more things can go into bags later: `items.create_drop` decides what comes out. Same as with dropped gold, everyone has their own copy of the bag, and only the host decides who gets it. The host also saves the bags.

Whoever holds a druid staff is its animal. This isn't the game's polymorph, the user asked for something different: they stay the same player, `druid.lua` only hides their body and draws the animal. Animals are in `info.FORMS`, and every one needs its own click attack (`types` in `form_attacks.lua`), ability for Q (`abilities`) and way to move (`habits`), the user asked for that. Horses and animals share `attack_tools.lua` for attacks and `speed.lua` for how fast their player is. An animal has its own health and resistances: `forms/absorb.lua` takes damage from it before the player's own health, and nothing changes max health. Without health left the player is human until the staff has recovered to `FORM_RECOVERED`, also while it isn't held. The player's own game counts that and saves it in the staff, others are only told who is human. Damage in the name of the world entity is never absorbed, the mod itself uses it. `druid_parts.lua` has no parts, only levels can be bought, and they also give health. `scripts/make_druid_art.py` draws the animals (every sheet needs the same eight animations), staffs and effects. Offers have many lines, check that the cards still fit on the screen after adding text.

`outlines.lua` draws the line around summoned creatures from the game's own pictures when the game starts, nothing of it is in the repository.

Every game simulates shots of all players, so bonuses on damage have to be applied by everyone (`on_projectile_fired_post`), and everyone has to know the class of the others. A summoned creature is created only by the game of its summoner, and `ew_synced` lets the others see it.

# Boss arenas

`boss_arenas/bosses.lua` has health, gold and attacks of the bosses, `places.lua` where the arenas are. `scripts/make_arena_art.py` draws the rooms. There is one arena for every level, but a gate at each of its portals, and all of them have to work. `core/stages.lua` tells which level a position belongs to. Arenas are in the solid bricks right of every holy mountain, each one within a single 512x512 chunk of the world. The sky doesn't work: the room was gone when players arrived. One player at the gate starts the fight and everyone is pulled in, the user asked for that. Every game knows the whole state of the fights, so anything that is sent has to be safe to receive twice.

# World sync

Burning worlds full of gas made the game slow for everybody, so `world_model.rs` sends changes between air, gas and fire only twice a second per chunk (`AIRY_INTERVAL`), everything else at once. Updates from others are merged until the game has read the last ones, with a limit per frame (`MAX_NOITA_PIXELS` in `world.rs`). Nothing may be dropped there, only sent later. The native module reads components of an entity again when one is gone (`refresh` in `noita_api`), without that it logged an error in every frame.

# Pets

Every game moves all horses by itself, only hiding one is sent. `scripts/make_pet_art.py` draws them.

# Upgrade tree

Only the host saves it, in `roguelite.ron` next to the proxy settings. Resetting it keeps the old file as `roguelite.ron.before_reset`. The upgrades of a run are fixed when somebody starts the game, what is bought later works in the next run. The first upgrade (`wand_offer`) has no price, everybody has it when the tree is on. Everyone in the lobby sees the host's tree while it's on, only the host buys.

`start_perk` lets every player pick 1 of 3 perks (`perk_offer.lua`), menus are shown one after another.

To add an upgrade: add it to `NODES` in `roguelite.rs`, draw its icon in `roguelite/icons.rs`, and add `tree_<id>`, `tree_<id>_desc` and `tree_<id>_effect` to both `main.ftl` files. Lua reads its value as `ctx.proxy_opt.roguelite_<id>`, nothing is sent when it wasn't bought. Don't rename ids, they are in the save file.

# Dropping perks

`perk_drop` draws the perk icons of the player instead of the game. Hovering over one shows a button that drops it at once, without asking. Every perk can be dropped, from anywhere, the user asked for that, so it isn't part of the upgrade tree and has no setting.

`core/perk_removal.lua` takes back exactly one perk. It doesn't use `func_remove` of the game, that would also reset what classes and upgrades changed, so every perk of the game needs an entry in `UNDO`. Max health from perks is taken back, what perks did to wands or put on the ground stays. Perks for the whole team are only dropped for the player, `get_dropped` stops the team from giving them back.

# Working here

- More than one chat can work in this folder. Run `git status` and `git log` before editing or committing, and commit only your own files.
- The repository is public. Commit with the GitHub no-reply address, not the real email from the git config.
- Run `cargo fmt` and `cargo test --lib` in `noita_proxy` after changing it. Clippy reports `large_enum_variant` in `src/app.rs`, that comes from the original project.
- The new features passed simulated tests, but as of v1.6.814 only parts of them have been confirmed in a real game.
