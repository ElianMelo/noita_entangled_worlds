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
| Revive where you died, at portals and in safe rooms | `revive_on_spot`, `local_health`, `player_tether` | `revive_time`, `revive_at_checkpoint`, `revive_in_safe_room` |
| Starting health, also the health after a revive in that mode | `util.lua`, `revive_on_spot` | `starting_health` |
| Watching teammates while dead | `spectate`, `revive_on_spot` | none, `auto_spectate` in the mod settings |
| Selling the held item (hold G) | `sell_items` | `sell_items`, `sell_price_percent` |
| Enemies drop their guns | `gun_drops`, `entity_sync_helper` | `gun_drops`, `gun_drop_chance` |
| Mage with a gun: elements, skins and attachments for dropped guns (press B) | `gun_drops` | `mage_with_a_gun`, off by default |
| Pistol, SMG and revolver, which have to be reloaded (press R) | `gun_drops/magazines.lua` | same as the other guns |
| Classes: warrior, mage, gunner, summoner | `classes` | `classes`, off by default |
| Boss arenas next to the portals | `boss_arenas` | `boss_arenas`, off by default |
| Dropping gold for teammates (press H) | `drop_gold` | `drop_gold`, always off when gold is shared |
| Jumpscare and heal potions | `custom_potions` | `custom_potions`, off by default, `custom_potion_chance` |
| Upgrade tree, kept between runs | `roguelite` in the mod, `roguelite.rs`, `roguelite/` and `net/roguelite_sync.rs` in the proxy | `roguelite` |

In the revive where you died mode, max health is never lost. The user asked for that. Hearts must never stay where nobody can get to them: `update_marker_place` moves them to a teammate if everyone alive is past that holy mountain, or if someone was near for 10 seconds without reaching it.

# Adding a lobby setting

1. Add it to `GameSettings`, `DefaultSettings` and the editor in `noita_proxy/src/game_settings.rs`.
2. Send it to the mod in `noita_proxy/src/net.rs` with `try_ws_write_option`. Lua reads it as `ctx.proxy_opt.<name>`.
3. Add its texts to `noita_proxy/assets/lang/en-US/main.ftl` and `pt-BR/main.ftl`.

Health in Lua is in units of 25: 4 is shown as 100.

# Mage with a gun

Elements, attachments and the shot are all spells in the gun, that's how they are synced and saved. The element is in the first slot and the shot in the last one. All numbers and prices are in `gun_drops/parts.lua`, elements in `gun_drops/elements.lua`.

To add an element: add it to `elements.lua`, with files for what it does to enemies in `gun_drops/elements/`, and add its colors to `ELEMENTS` in `scripts/make_class_art.py`. Weapons of warriors use the same elements, but `classes/melee.lua` applies them there.

To add an attachment: add it to `ATTACHMENTS` in `parts.lua`, draw its icon in `scripts/make_gun_art.py` (it draws the skins too), and run that script. Don't rename ids, they are in saved guns.

New guns are drawn in that script too. Whoever holds a gun counts its rounds, they are saved in the gun.

# Classes

`classes/info.lua` has all weapons of warriors, summoned creatures, class perks and numbers. Melee weapons, staffs and guns are wands with one frozen spell in the last slot. `scripts/make_class_art.py` draws the weapons and staffs. Don't rename ids, they are in saved wands.

The spell of a melee weapon only creates an invisible projectile (`blade.xml`). `classes/melee.lua` sees it and does the attack: it moves the pictures and finds out who is hit, for all players in every game. What is seen has to be what hits, like in Terraria, the user asked for that: the tip of the picture and the edge of the trail are always at the `reach` of the weapon. `classes/warrior.lua` has fury, the dash and healing for kills.

Every game simulates shots of all players, so bonuses on damage have to be applied by everyone (`on_projectile_fired_post`), and everyone has to know the class of the others. A summoned creature is created only by the game of its summoner, and `ew_synced` lets the others see it.

# Boss arenas

`boss_arenas/bosses.lua` has health, gold and attacks of the bosses, `places.lua` where the arenas are. `scripts/make_arena_art.py` draws the rooms. There is one arena for every level, and `core/stages.lua` tells which level a position belongs to. Every game knows the whole state of the fights, so anything that is sent has to be safe to receive twice.

# Upgrade tree

Only the host saves it, in `roguelite.ron` next to the proxy settings. Resetting it keeps the old file as `roguelite.ron.before_reset`. The upgrades of a run are fixed when somebody starts the game, what is bought later works in the next run. The first upgrade (`wand_offer`) has no price, everybody has it when the tree is on. Everyone in the lobby sees the host's tree while it's on, only the host buys.

To add an upgrade: add it to `NODES` in `roguelite.rs`, draw its icon in `roguelite/icons.rs`, and add `tree_<id>`, `tree_<id>_desc` and `tree_<id>_effect` to both `main.ftl` files. Lua reads its value as `ctx.proxy_opt.roguelite_<id>`, nothing is sent when it wasn't bought. Don't rename ids, they are in the save file.

# Working here

- More than one chat can work in this folder. Run `git status` and `git log` before editing or committing, and commit only your own files.
- The repository is public. Commit with the GitHub no-reply address, not the real email from the git config.
- Run `cargo fmt` and `cargo test --lib` in `noita_proxy` after changing it. Clippy reports `large_enum_variant` in `src/app.rs`, that comes from the original project.
- The new features passed simulated tests, but as of v1.6.805 they haven't been confirmed in a real game.
