## Noita Entangled Worlds v1.6.814 (custom build)

Custom version of [Noita Entangled Worlds](https://github.com/IntQuant/noita_entangled_worlds) by IntQuant and contributors, based on v1.6.8.

**Everyone in the lobby needs this version.** It can't connect to the official one, or to older custom versions.

## What's new

**Drop any perk, anywhere.** Your perks are always shown in the lower right corner now. Move the mouse over one and click **[Drop it]**, and it's gone at once.

- This works for every perk, also for those from the start of the run. There is no setting for it, and the upgrade tree isn't needed.
- Extra max health from a perk is taken back. Better wands and items that a perk gave you stay.
- Perks that the whole team shares are only dropped for you.
- The **[Discard perks]** button in the inventory is gone.

**The ending can't get stuck like before:**

- The game could delete a player with full health during the "Fight for the spoils". They had no character anymore, but still counted as alive, so the fight never ended. Now they die normally, everywhere in the game.
- Nobody can be revived during that fight anymore, that also kept it from ending.
- Players who are dead when the ending starts are brought back for it.
- Players who lost the connection don't stop the others from winning. The game waits 15 seconds for them.

**Weapons do a bit more damage** at level 1, and so also at every other level:

- **Guns**: 15% to 40% more. The sniper rifle, the SMG, the rifle and the shotgun gained the most.
- **Melee weapons**: 8% to 24% more, the spear and the broadsword gained the most.
- **Horses**: 14% to 25% more, except for the pegasus.
- **Animals of druids**: 15% to 33% more for the wolf, the bat, the frog and the mole.
- Summoned guards and riflemen shoot the same bullets, so they are stronger too.

## Added in v1.6.813

**Every gate to a boss arena works.** A level can have up to three portals with a red gate next to them, but only one of these gates let you in. The others had no label and did nothing. Now you can use any of them.

**Less work for the game when the world burns:**

- Changes between air, gas and fire are sent twice a second to the others, instead of all the time. Everything else is still sent at once.
- A game that can't keep up gets fewer, combined updates, and only a limited amount in every frame.
- An error that could repeat in every frame for some enemies and items shouldn't do that anymore.

**Weapons are weaker at first, and get better step by step:**

- **Guns, melee weapons, horses, animals of druids and summoned creatures do about 35% less damage** at level 1. They are about as weak as the wand you start with.
- **Every level you buy adds a slot**, up to 8 in total, and 75% of the damage of level 1 instead of 40%. The first level costs 200 gold instead of 150, and the next few also cost a bit more.
- **The first weapons have fewer slots**, and more than half of them have no element. What you find later has more slots, and nearly always an element.
- **Finer Wands** in the upgrade tree counts step by step: one upgrade in the first level of a run, two in the second one, and so on. Before, a run could start with weapons from far below.
- Weapons with many levels are also weaker than before. Bosses have the same health.

## Added in v1.6.812

**New class: Druid.** With classes on, druids get staffs, and every staff turns you into another animal while you hold it. This isn't the polymorph potion: you keep your inventory, your perks and your own health. Click to attack, press **Q** for the second ability:

- **Wolf**: gets faster and bites harder while it runs. Bites bleed, every third one is a pounce. **Q** calls two spirit wolves.
- **Bear**: two swipes, then a slam that sends rocks through the ground. Deep falls hurt everyone below. **Q** roars, which scares enemies, heals the bear and halves damage for a few seconds.
- **Bat**: flies as long as it wants, dives through enemies and drinks their blood. **Q** is a screech that goes through walls and confuses enemies.
- **Spider**: climbs walls and ceilings, and spits venom. Drops that miss become webs. **Q** shoots a thread that pulls it to walls and enemies.
- **Frog**: can't fly, but jumps three more times in the air and stomps on enemies. Its tongue pulls them, weak ones are eaten. **Q** leaps away from a toxic cloud.
- **Mole**: hold the button to dig tunnels in every direction. **Q** hides in the ground, press it again to burst out.
- **Panther**: slashes, or leaps to your cursor if it's further away. Runs up walls, and nobody sees it after a while without a fight: the next attack does three times as much damage. **Q** vanishes at once.
- **Turtle**: its shell stops shots from behind. It rolls, and hits harder every time it bounces. **Q** hides in the shell and sends shots back, press it again to burst.

**Health of the animals:**

- Every animal has its own health, resistances and weaknesses. The bar for it is below you, and your own health is only used when it's empty.
- Without health left you are human again until the staff has recovered half of it. That also happens while you use another staff, so it's good to have several.
- Druids have animals with 25% more health that recover 50% faster, can use **Q** 20% sooner, and heal a bit when they change into another animal. Other classes can use the staffs too.

**Staffs of druids** come in offers and drop bags, and can have the same elements as melee weapons. Press **B** to buy levels, they give the animal more damage and more health. Every hit casts the spells in the free slots.

## Added in v1.6.811

**Every horse attacks in its own way now, and there are two new ones.** Before, all of them did the same charge:

- **Mustang**: kicks everyone in front of it. Every third kick in a row is stronger and calls a wild herd that runs over enemies.
- **Draft horse**: every step fills a bar below you. Click to kick with the hind legs, the kick uses the whole bar: an empty one does almost nothing, a full one hits very hard, throws enemies far away and sends waves of rock through the ground.
- **Racehorse**: gallops as long as you hold the button, and hits harder the faster it gets. Aim to the other side to turn around.
- **Pegasus**: four small winged horses follow you like drones. Click to send them to your cursor, they attack everyone there while you do something else. Flying takes less energy with a pegasus.
- **Nightmare**: rides through enemies as a shadow and marks them. Dark flames burst out of all of them a moment later, which also hurts enemies next to them.
- **Unicorn**: after a short charge, light comes out of its horn. It goes through every enemy in line, heals you for each of them, and heals teammates it touches.
- **Coil horse** (new): hops instead of running. Click to leap to your cursor. When its coils are pressed together, the leap is higher and does four times as much damage. Hold down to move without hopping.
- **Ghost horse** (new): leaves images behind wherever it goes, they hurt enemies who touch them. Click to dash, then all images charge at once.
- Nothing can hurt you while your horse dashes, gallops or leaps. Kicks and the swarm don't protect you.

**Fixes:**

- **The perk "High Mana, Low Capacity" doesn't break weapons anymore.** Horses, melee weapons, staffs and guns turned into normal wands without a spell, because the perk threw out their attack. Now they keep their attack, their element and the parts you bought, and only free slots are halved. Spells that don't fit anymore lie on the ground.
- **Weapons that are already broken get repaired** when you hold them in your inventory.
- The perk that adds slots to wands works with these weapons too.

## Added in v1.6.810

**Reviving, in the "Local health, revive where you died" mode:**

- **Hearts never move anymore.** Your heart stays where you died, and a living teammate can revive you there as before. Hearts don't follow teammates to Holy Mountains or through portals now, which was where they got stuck.
- **Come back by yourself**: if nobody has revived you after 30 seconds, press **R** (A on a gamepad) to come back at the last Holy Mountain you were in, or at the start of the world. The host can change the time, and the key can be changed in the mod settings in Noita.
- This isn't possible during a boss fight, but winning the fight revives everyone.
- Both only work while another player is alive. When the last living player dies, nobody can come back and the run ends, like before. If you play alone, dying ends the run.
- Players who left or lost the connection don't count as alive. If the last living player loses the connection, the run waits 15 seconds for them.
- After every revive you are held in place until the world around you is there, and never come back inside of a wall.

**Drop bags, with classes on:**

- Enemies leave a **bag** instead of a finished weapon. There is only one for the whole team: whoever opens it first gets what's inside, and **it's always something for their class**.
- Press the button for picking up items to open it. If you already carry four wands, the weapon lies on the ground.
- You can still throw any weapon to a teammate.
- The chance is 12%, strong enemies leave them twice as often, bosses always. Enemies with guns use the drop chance of guns, 30%. The host can change both.

**"Mage with a gun" is part of the classes now:**

- The option is gone. With classes on, guns have elements, skins, slots and attachments. With classes off, enemies drop simple guns like in v1.6.805.

**New class: Horse tamer:**

- You ride whatever horse you hold in your hand. Click to attack. You run over everyone in your way, and **nothing can hurt you while you do**. Enemies are also trampled while you ride through them, with less damage.
- There are different breeds, found and dropped like the weapons of other classes. Their attacks are described above.
- The class has 25% more health and 30% more stamina, and rides 15% faster.
- Horses can have the same elements as melee weapons, and wear a blanket in its color. Press **B** to buy horseshoes, saddles, bridles, barding, manes and charms, there are 20.

**Spells on hits:**

- **Other spells in melee weapons, staffs and horses are cast by every hit** now: a sword swing, every touch of the yoyo, a bite of your wolf, or running somebody over. They fly on from the enemy that was hit and use mana. Before, they were cast one after another like in a wand.
- Spells that change shots make the hits themselves stronger.

**Upgrade tree:**

- **Blessed**: every player picks 1 of 3 perks instead of getting random ones, or discards all three. With classes on, there are no perks that were made for another class.
- **Discarding perks**: you can get rid of a perk you have, see above.

**Fixes:**

- **Shops in Holy Mountains** have all of their shelves again, so the things for sale don't lie on the floor in a pile.
- **Explosive melee weapons are gone**, as they hurt their owner more than enemies. The new element is **Shockwave**: every hit also damages the enemies around whoever was hit and throws them back, and never hurts players. Explosive weapons you already have turn into it. Guns can still be explosive.

**Pets:**

- Every player has a horse that follows them. It walks and runs, and grows wings when it can't get to you on the ground. There are six coats.
- Press **P** to hide or call yours. The host can turn pets off in the game settings. The key can be changed in the mod settings in Noita.

**Guns:**

- **All guns have a magazine now**, also the rifle, the shotgun and the sniper rifle. Press **R** to reload.
- **Every gun shoots in its own way**: the rifle fires bursts of three, the SMG sprays, the pistol and the revolver shoot once per click, the shotgun loads its shells one by one, and the sniper rifle has one strong shot at a time.
- **Guns stay what they are**: guns only take spells that change shots. Shots of other guns and other projectiles can't be put into them anymore.
- Spells and attachments can't make fast guns extremely strong anymore.

**Levels and damage:**

- **Guns, melee weapons and horses do much less damage** than in v1.6.809, and it doesn't grow by itself anymore. How strong yours gets depends on what you put into it: levels, parts, elements and spells.
- **Buy more damage**: press **B** with the weapon in your hand and choose **Damage**. Every level adds 40% of the damage it had at level 1. The first one costs 150 gold, and each one costs more than the one before.
- You can go up to level 2 at first, and one level further after every Holy Mountain. The best level is 10. Gold spent on levels doesn't come back.
- Weapons that you find later start with a somewhat higher level, and have more slots.
- **Classes pay 25% less for levels**: warriors for melee weapons, gunners for guns, and horse tamers for horses.
- **Attachments and parts cost twice as much**. Removing one still returns half of its price.
- **Summoned creatures** do about half of the damage too. Staffs can't be improved in the shop, better ones are found later.

**Melee weapons:**

- **Stamina**: attacks use it, the bar is below you. It comes back when you stop for a moment. If you use all of it, you have to catch your breath. Warriors have 40% more.
- **They break blocks** where they hit them. Heavy weapons make larger holes.
- **Parts**: press **B** with a melee weapon in your hand to buy blades, edges, guards, handles, pommels and runes with gold. There are 23, with the same rules as attachments of guns.

**Drops and summoned creatures:**

- Enemies leave drop bags, see above.
- Summoned creatures have a **green outline**, so you can tell them apart from enemies.

**Boss arenas:**

- **They work now**: arenas are carved into the rock next to the Holy Mountain, instead of being far away in the sky. If one doesn't load, you are brought back to where you were.
- **One player at the gate is enough** to start the fight, after four seconds. All living players are pulled in, and get back to where they were after it.
- If you already carry four wands when you choose your reward, you can pick which one to drop for it.

## Added in v1.6.809

**Classes (optional, off by default):**

- The host turns on **Classes** in the game settings. At the start of a run everyone picks a class, and is then only offered things made for it. Perks in Holy Mountains are picked for the class too.
- **Warrior**: fights up close, with 50% more health and 25% less damage taken. See below.
- **Mage**: gets better wands and two spells with each of them, and 25% more mana in all wands.
- **Gunner**: gets guns with random elements, skins and slots, can buy attachments with **B**, and reloads 40% faster.
- **Summoner**: gets staffs that call wolves, Hiisi or flying skulls. They fight for the team and follow their summoner.

**Weapons of warriors:**

- There are eight types, and each one attacks in its own way:
  - **Broadsword**: two wide swings, then a lunge. Sends enemy shots back.
  - **Dagger**: very fast stabs, 2.5x damage from behind.
  - **Spear**: pokes far through everyone in a line, 1.5x damage at the tip.
  - **Greataxe**: hits everyone around you, and destroys enemy shots.
  - **War hammer**: hold to wind up, release to smash. Shakes the ground and breaks rock.
  - **Flail**: hold to spin it around you, release to throw it.
  - **Boomerang**: flies through enemies, and hits them again on the way back.
  - **Yoyo**: hold to let it follow the cursor.
- **Fury**: every attack that hits adds 4% damage, up to 40%. It ends after four seconds without a hit.
- **Dash**: press **Q** to dash to where you aim, nothing hurts you during it. The key can be changed in the mod settings in Noita.
- Killing enemies with these weapons heals 3% of max health.

**More elements and skins:**

- **Mage with a gun** has nine more elements: electricity, water, nature, earth, wind, acid, light, void and black hole. Weapons of warriors can have all of them too.
- There are twelve more skins: desert, jungle, digital camo, carbon fiber, gold, rusted, tiger, lava, galaxy, neon, frozen and dragon scales.

**Boss arenas (optional, off by default):**

- The host turns on **Boss arenas** in the game settings. Every level then has a red gate next to the portal to the Holy Mountain.
- There are seven bosses, and they are stronger with more players.
- Beating one gives everyone gold and a new item to choose, and revives those who died. You can also skip the arenas.

**New guns:**

- Hiisi can also drop a **pistol**, an **SMG** and a **revolver**. The revolver only reloads when you press **R**, the others also when they are empty. The key can be changed in the mod settings in Noita.

**Other changes:**

- **Upgrade tree**: the host can reset it, either only the upgrades with all coins back, or everything.
- **Custom potions**: they are much more common now, 40% of random potions. The host can change the chance.
- **Hearts** in the revive where you died mode don't get stuck anymore: they move to a teammate if nobody can get back to them, or if something blocks the way.

## Added in v1.6.808

**Mage with a gun (optional, off by default):**

- The host turns on **Mage with a gun** in the game settings, under "Enemies with guns can drop them". It changes the guns that enemies drop.
- **Elements**: every gun has either regular, poison, fire, ice or explosive shots.
- **Slots**: guns have 3 to 8 slots. One is for the element, one for the shot, and the others are for attachments or your own spells.
- **Attachments**: press **B** with a gun in your hand to buy them with gold. There are 28 in six groups: optics, muzzle, barrel, underbarrel, magazine and ammo, and receiver. A gun can have one of each group, and up to 100 points in total. Removing one returns half of its price. The key can be changed in the mod settings in Noita.
- **Skins**: standard, camo, winter, metallic, painted or engraved.

**Fixes:**

- Upgrade tree: players who join while the lobby is starting always get the current tree and settings of the host.

## Added in v1.6.807

**Dropping gold for teammates, in all modes:**

- Press **H** to throw 10 gold where you aim, or hold it to drop more. The key can be changed in the mod settings in Noita.
- Everyone sees the gold, and whoever touches it first gets it. You have to walk away from your own gold before you can take it back.
- The host can turn it off. It's always off when gold is shared.

**Custom potions (optional, off by default):**

- The host turns on **Custom potions** in the game settings. It adds two new liquids to random potions.
- **Jumpscare potion**: whoever touches or drinks it gets a scary face on the whole screen with a loud noise.
- **Heal potion**: heals 10% of max health per second while it's on you, or after drinking it. Puddles disappear after 15 seconds.

## Added in v1.6.806

**Upgrade tree, kept between runs (optional, off by default):**

- The host turns it on in the game settings or in the new **Upgrade Tree** tab of the lobby.
- The team earns coins while playing: 1 to 5 for each enemy depending on how tough it is, 20 for bosses, 1 for each new wand, perk and shop purchase, and 5 for each new level.
- The host spends them on 22 upgrades: health, mana, cast speed, damage, gold, perks and more. Upgrades bought during a run start working in the next one.
- From the very first run, every player picks 1 of 3 random wands at the start.
- Everyone in the lobby sees the host's tree and coins while it's on. Only the host can buy.
- Progress is saved on the host's computer, separately from the run, so it stays when the run ends.

## Added in v1.6.805

**Gun drops, in all modes:**

- Hiisi with rifles, shotguns and sniper rifles can drop their weapon when they die. It works like a wand, and every shot uses mana.
- The host can change the drop chance (30% by default), or turn drops off.

## Added in v1.6.804

**Watching teammates while dead, in the "Local health, revive where you died" mode:**

- Two seconds after you die, the camera moves to the closest living teammate, and to another one if they die too.
- Switch players with `,` and `.`, or go back to your heart with `/`. The camera returns to you when you are revived.
- The automatic part can be turned off in the mod settings in Noita.

## Added in v1.6.803

**Selling, in all modes:**

- Hold **G** for a second to sell the wand, potion or item in your hand for gold. The key can be changed in the mod settings in Noita.
- Potions are priced by what's in them and how full they are, wands by their stats and spells.
- Carried teammates, the Sampo and eggs made by spells can't be sold.
- The host can change the sell price (50% of the value by default), or turn selling off.

**Reviving, in the "Local health, revive where you died" mode:**

- **Revive at the portal**: dead players come back as soon as a living teammate enters the portal to a Holy Mountain, right next to that teammate. Each Holy Mountain can do this once for each player.
- **Revive in the safe room**: while a living teammate is inside of a Holy Mountain, hearts of dead players move there. Stand next to one to revive the player.
- Both can be turned on and off separately in the game settings.
- **Starting health** is now next to the other revive settings, as it's also the health that revived players return with.

## Installation

1. Download `noita_ew_launcher.exe` and run it. Windows may warn that it's from an unknown publisher, as it isn't signed: choose "More info", then "Run anyway".
2. Close Noita and press **Install**. If the launcher can't find Noita, it asks where `noita.exe` is.
3. Press **Play**. Use the launcher from now on to get updates.

Without the launcher: download `noita_proxy-win.zip`, unpack it into a new folder, launch the proxy, and confirm when it asks to install the mod.

To go back to the official version, launch the official proxy and let it install the mod again.
