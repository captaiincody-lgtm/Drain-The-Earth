# Drain the Earth

There are 1.335 quintillion cubic meters of water in Earth's oceans. Somebody has to get rid of it. You are a small robot.

An incremental game in Godot 4: scoop water at the shore, carry it up the boardwalk, pour it into the depot, buy better pumps, tanks, machines and a flying umbrella, and keep going until the deepest trench (10,935 m, to scale) is dry.

## Running it

1. Install **Godot 4.3** (standard build, not .NET).
2. Open `project.godot` in the editor and press **F5**.

The project uses the **Compatibility** renderer (OpenGL 3), so it runs on almost any GPU.

## Controls

| Key | Action |
| --- | --- |
| W A S D | Move and swim |
| Shift | Sprint |
| Space | Jump (let go early for a short hop), double-jump, swim up. Press it again in the air and hold to fly the Heli-brella |
| E | In the air: dive (belly-slide when you land). Hold to pump; pour at the depot; change station at the radio; sit in a beach chair; talk to visitors |
| R | Aqua Jet under water (Explorer gear) |
| T | Treasure Sonar ping (Explorer gear) |
| C | Crouch, swim down |
| F | Place or pick up a field pump |
| E at a zip line tower / G | Zip down / winch back up (Space lets go mid-ride, A/D swing) |
| E at a cliff slide | Ride the chute (A/D lean into the turns, Space jumps out) |
| E at the boat / B | Drive the Speed Boat (W/S throttle, A/D steer, Shift full throttle, F water intake, Space jumps off) / call it over |
| N | Pin the next Field Notebook entry (its marker stays on screen) |
| E near the Robot Squad | Join them: they haul three times as much and your pump gets a boost |
| Q | Pocket Portal (send your tank home, at least half full) |
| Tab | Workshop |
| Esc | Pause menu (settings, save, quit) |
| M | Music on/off |
| Drag / scroll | Camera |

Walk into a cliff to climb it.

## Extras

- **Pets** (Workshop › Robot › Pets): Clawdia the crab and Slimothy the slug. Your pet follows you, helps you pump in the water, cheers when you pour and can learn to fetch treasure. Jump or crouch a few times and Clawdia does the crab rave (Slimothy has his own moves). Old saves with Quackers get Clawdia.
- **Day and night**: an 18-minute day with sunrise and sunset, painted clouds, and at night a moon, stars, the galaxy and the odd shooting star. The surf glows with plankton at night. The robot's headlamps come on in the dark and in the deep.
- **Beach chairs** in front of the shack: press E to lie back with a drink (straw, tiny umbrella, the occasional sip).
- **The deep**: treasure chests on the sea floor, 30 shipwrecks (some with a skeleton aboard and always a big chest), 18 relics that each give a small permanent boost, clams (some with pearls), glowing anemones, sea turtles, glowing plankton, and fish that gather around your depth and scatter when you get close. Now and then the robot puts a little fish on his face.
- **Gems**: the spinning diamonds, pearls and some chests give gems. Spend them in Workshop › Explorer on Fin Kit, Aqua Jet, Brighter Lamps and Treasure Sonar.
- **Map** (Workshop › Map): the whole basin in 3D, to scale, with the Mariana Trench marked.
- **The boardwalk** is solid now, and grows with the depot: rope rails, lanterns, a proper deck, then string lights, planters and benches.
- **Camera**: tilt down to look straight up at the sky; scroll all the way in for first person.
- **A living world** (`scripts/world_life.gd`): surf you hear from the shore, wind up high, gulls by day, crickets and crackling torches at night, creaking wrecks and far-off whales in the deep; crabs that scuttle into their burrows; gulls that land, hop and fly off (one is a thief: catch it while it's low to get your money back, doubled); Wind Waker-style wind streaks; misty dawns, pink sunsets and a double rainbow after the rain. Depot upgrades get fireworks, a fanfare and a camera swoop; relics get a fanfare. Coins picked up in a row climb a scale, and the depot sings brighter as it fills. The music quietens at night and picks up a shaker when you're moving fast.
- **The ending**: once every drop is gone, the button at the bottom of the Mariana Trench lights up. Press it.
- **Visitors**: Uncle Bolt, Granny Gears (knits you a beanie, an antenna mitten, a scarf, charms that swing about, leg warmers), Professor Sprocket (gems and ocean facts), DJ Woofer (a minute-long beach party: double cash, his own house track on the radio, fireworks the whole way through, and everyone dances: you, your interns and Woofer) and Postbot (letters with money orders).
- **Back to the shack**: a button in the Workshop header teleports you home.
- **Lucky Bubbles**: about every minute a coloured bubble floats up near you and waits up to 90 s. Popping it gives a short boost: Double Cash, Double Pump, Turbo Legs, Moon Jump, Big Gulp (double tank). Rainbow bubbles give them all. The same boost twice adds its time; with Compound Interest, cash, pump and tank boosts also double again (up to 8×). Active boosts are listed on the left. Upgrades in Workshop › Robot › Lucky Bubbles.
- **Pump arm parts**: every pump has three parts: Impeller (speed), Wide Mouth (bigger tank, thicker stream) and Mineral Filter (more Robo-Dollars). Each impeller level is sized so the next pump matches this one at about four impellers (80% upgraded), and four impellers cost well under the next pump: upgrade, then move up. Tanks work the same way (six of their eight liner/compressor levels reach the next tank).
- **Lucky Gulp** (Workshop › Robot › Pumping): works with every pump. Up to a 10% chance each second you pump that five seconds' worth shoots straight to the depot, paid double; your own tank keeps filling.
- **Wall Run** (Workshop › Robot › Climbing, after fully upgraded Climbing Claws): hold Shift into a cliff to sprint up it, three times as fast as the claws.
- **Supply drops**: every few minutes (at random; about every six on average) a flying pirate ship ("You can do it!") parachutes a crate onto the island near the shack (or, when you're far out, into the water near you). A crate waits 2½ minutes, then sinks; at most three wait at once, each with its own marker and timer. The ship is big and its banner faces you.
- **Events and visitors**, scheduled by an encounter director (`scripts/director.gd`): a visitor every 4–8 minutes of active play and weather every 8–15, one at a time, never while you're in the Workshop or a beach chair, and a missed visitor comes back. Join the Robot Squad (E) and they haul three times as much; ride the tsunami in if you're in the water when it hits; Postbot drops your parcel somewhere nearby. The events: Rainstorm, Waterspout, Tsunami, Robot Squad, Meteor Shower, Bottles Ashore, Uncle Bolt (your rich robot uncle buys you one of two pricey upgrades), Fallen Star (carry an alien water bottle to the depot), Granny Gears, Professor Sprocket, DJ Woofer and Postbot.
- **Cannonball Scoop** (Workshop › Robot › Tricks): land in the water hard enough and the splash fills your tank.
- **Hats and trails** (Workshop › Customize): party hat, flower crown, captain's hat, propeller beanie, royal crown; sparkle, bubble and rainbow trails.

## The look

Soft toon: lit materials use Godot's toon diffuse and specular (soft because they're rough) with a
rim light, and opaque ones get an inverted-hull outline as a second pass (`scripts/toon.gd`,
`shaders/outline.gdshader`; the robot's is thicker). The environment adds a little saturation,
contrast and bloom. Particles are cartoon shapes (`shaders/particle.gdshader`): rimmed blobs with a highlight for
water, foam and sand, four-point sparkles for treasure and gold, lobed two-tone clouds for smoke and dust, ringed
bubbles and fluttering confetti; rain falls in crisp white streaks and the waterspout is cel-banded.
The Workshop window is a submarine's: deep water behind it (`shaders/ui_panel.gdshader`: slow caustics, light
shafts, a faint hull-plate hex pattern, bubbles rising up the sides), a brass rim with corner brackets and rivets
down every edge, a riveted brass nameplate under the title, a wave strung with bubbles under the tabs, and the open
tab lit like a glass hatch (`ui.gd` `Deco`, `WaveRule`). The HUD cards carry little brass rivets too.

Quests are main goals only: two starter orders (learn the trip, fill the Bathtub) and one goal per chapter; the
Field Notebook adds one nearby lead. Everything else is an achievement (`achievements.gd`, Records → Achievements):
49 of them across draining, money, depth, treasure, sights and friends (riding whales, dolphins and the
leviathan, an octopus's poke), getting about and the campaign, each adding a small permanent bonus to one stat
(pump speed, tank size, Robo-Dollars, walking, swimming, jumping, climbing or jetpack fuel), on top of relics
through `G.relic`.

Robo-Dollars and gems are icons, not words: `fonts/icons.ttf` (built by `tools/make_icons.py`) is a tiny colour
font (COLR/CPAL, flat layers) with a gold gear-rimmed coin on "Ɍ" and a cut teal gem on U+E000 (`G.GM`), placed
in front of every UI font's fallbacks, so any text the game prints shows them, in their own colours. They spin
in place (`spin_icons.gd`: each frame narrows and widens their glyph quads in the font's cache and redraws the
labels showing them).

The interface is chunky and trimmed to match: buttons are pills with a darker lip they sink into when pressed,
HUD cards have a soft light trim and a drop shadow, and the menu window has a gold rim. The beach sand has wind ripples, grains, shells and a wet band at the waterline
(`shaders/terrain.gdshader`).

## How it's put together

| Path | What it is |
| --- | --- |
| `scripts/g.gd` | Autoload `G`: the numbers and economy, the world (heights, relief), lakes, save/load, collision |
| `scripts/main.gd` | Boot, input, camera, the frame loop |
| `scripts/player.gd` | Movement, swimming, climbing, Heli-brella, pumping and pouring |
| `scripts/robot.gd`, `face.gd` | The robot, its tools and tanks, its animation and its face screen |
| `scripts/world.gd` + `shaders/terrain`, `water`, `sky` | The basin floor, the detailed patch around you, every lake and the sea, sky and fog |
| `scripts/props.gd` | Rocks, coral, kelp and the rest, streamed in 48 m chunks |
| `scripts/life.gd` | Sea life (11 species) |
| `scripts/depot.gd` | Depot stages, machines, radio, secrets, field pumps |
| `scripts/fun.gd` | Quackers, lucky bubbles and boosts, trails |
| `scripts/drops.gd` | The pirate supply ship and crates |
| `scripts/events.gd` | Events (one every 4–8 minutes of play, never the same kind twice in a row) and visitors |
| `scripts/orders.gd` | The starter work orders and the "next upgrade" suggestion |
| `scripts/chapters.gd` | The six chapters: when each opens, its commissioning tasks, which machines it commissions |
| `scripts/regions.gd` | Trapped lakes grouped into regions: surveying, clearing, rewards |
| `scripts/notebook.gd` | The Field Notebook card: recommended project, two optional leads, pins, the purchase you're saving for |
| `scripts/director.gd` | The encounter director: when visitors and weather happen, cooldowns, reachability, missed visitors |
| `scripts/rides.gd` | Zip lines (towers planned from the shack to the trench) and cliff slides |
| `scripts/boat.gd` | The Speed Boat: buoyancy on the real waves, driving, riders on deck |
| `tools/sim.gd` | Headless economy runner (see below) |
| `scripts/fx.gd` | Particles, ripples, streams, whirlpool, footprints, underwater effects |
| `scripts/audio.gd` | Procedural music (9 songs) and sound effects, synthesized at runtime |
| `scripts/ui.gd` | HUD, Workshop, intro and ending screens |
| `data/` | Baked world data (see below) |
| `web/index.html` | The original browser version (three.js), kept for reference |

### The data folder

`data/` is generated from the web version so both games share the same world and models:

- `node tools/bake.js` writes the heightmap, terrain colours, the relief lattice, the lake drainage tree, hypsometry and small textures.
- `python3 tools/export_scene.py` (needs Playwright) loads `web/index.html` in a headless browser and exports every hand-built model (robot, tools, tanks, depot stages, shack, landmarks, props, sea life) to `data/scene.json`.

You only need these if you change the world generation or the models in the web version.

## Clean the Earth (the second game)

The game opens on a **title menu** over the island (the camera slowly circles the robot): **New Game**, **Load Game**, **Settings** and **Quit** (`ui.show_title`; the actions are `main.gd`'s `new_game`, `play_save`, `to_title` and `quit_game`). The menus are brass-and-rivet windows like the Workshop's (`ui._brass_window`). New Game shows a picture of each game (`assets/ui/mode_drain.jpg`, `mode_clean.jpg`, rendered in-game) above its description and Start button: **Drain the Earth** (recommended) or **Clean the Earth**, which unlocks once you've finished Drain the Earth (or if you already have a Clean world). Starting over a game that has a save asks first. Load Game lists each game's save with its play time, progress and when you last played. The pause menu (Esc) has a Main menu button that saves and comes back here.

Settings → **Display** (`display.gd`, saved in `user://display.cfg` for the computer, not the save): windowed, borderless or exclusive fullscreen; the window size; the 3D render resolution (50–100%, upscaled with FSR on Forward+); the UI scale (automatic grows it with the window, which matters on big and Retina screens: the UI was laid out for 1600 × 900, and it never grows past what leaves it that much room); and VSync.

The two games share the island, the robot and the Workshop, but nothing else: each has its own save (`user://drain_the_earth.json`, `user://clean_the_earth.json`), and `user://mode.cfg` remembers which one you last played, whether Clean the Earth is unlocked, and (for one launch) what the title menu asked for before restarting into the other game. Moving between the games saves and restarts (`--mode=clean` on the command line picks one for the test scripts; `--fresh` and `--play` skip the title menu).

In Clean the Earth the sea never moves (`G.take_liters` returns nothing), and there's no scooping and no Machines tab. Instead the world is full of trash (`scripts/clean.gd`, models from `tools/blender/build_trash.py`): cigarette butts, crisp packets, bottles, cups, cans, bags, foam boxes, flip-flops, six-pack rings, fishing line, crates, tyres, steel drums and ghost nets, at their real weights. There's a lot of it (a second, separately seeded draw per cell, `Clean.MORE`, appended after the first so old saves still line up), each piece has the gold interactable outline and catches the light now and then, and when nothing's close an on-screen marker points to the nearest piece you have room for. Walk or swim near a piece (2.4 m, more with the magnet) and your robot sucks it up, several at once, into his tank by weight (1 L of tank holds 1 kg); a tyre, a drum or a net is too heavy until your tank is big enough. Tip it into the depot and it's recycled for Robo-Dollars (more for what came from deeper down).

The trash sits in 48 m cells (128 × 128 of them tile the wrapping world exactly), worked out from a seed per cell, and there's a fixed amount: nine zones (the beach, the shallows, the reef, a floating garbage patch about a kilometre offshore, the shelf, the twilight and midnight zones, the abyss and the trench), each with a health = the share of its harm you've taken out (a ghost net counts for 40 cigarette butts). What you've picked up is a bitmask per cell (`S.cleanGot`). Restoring a zone (90%) pays a bonus and gems. Ocean Health on the HUD is the average of the zones.

How dirty a place is shows: the `sick` shader global (the zone you're in) turns the water murky olive with oily slicks, browns the seagrass and bleaches the coral (`flora.gdshader`), thickens and darkens the underwater fog, and thins out the fish (`life.gd` spawns at 20% where it's filthy, 100% where it's clean). Real facts come up as cards with their sources: the first time you pick up each kind of trash, when you first recycle, and when you restore some zones.

The world around the trash is `scripts/clean_world.gd` (models: `tools/blender/build_people.py`):

- **People** come back to the beach as the beach and shallows get cleaner (none below 20%, all 36 by 95%): sunbathers on towels, people standing about and swimming, kids with buckets. The ones standing turn and wave when the robot comes near, and each says hello once.
- **The Cleanup Crew** (the Workshop's Cleanup Crew tab, in place of Machines): Beach Rake, Skimmer, Reef Diver, Shelf Crawler, Twilight Sub, Deep ROV and Trench Lander, up to five of each. Each works its own zones at a few pieces a minute, taking real pieces from the same finite pool (only what it can lift), and pays you 60% of what they'd fetch by hand. The rakes and skimmers can be seen at work near the depot.
- **Rescues**: eighteen animals in fixed places: ten sea turtles in ghost nets (shallows to shelf), gulls with six-pack rings round their necks and seals with net cutting into their necks on the beach, and dolphins caught in drifting nets out at sea. Hold E beside one to cut it free; it flies, shuffles or swims off.
- **Leaking wrecks**: a coastal tanker on the shelf, a cargo ship of corroding chemical drums in the twilight zone and a wartime tanker in the midnight zone, each with a plume rising from a gash in the hull and a slick on the surface above. Hold E at the leak to fit a hot tap: an orange hose runs up to a recovery barge, which pumps it out on its own (about two and a half minutes) into its own glass tank by the depot (oil black, chemicals green), paid as it comes in. Each wreck is worth 12% of its zone's health, and the slick shrinks as it empties.
- **Wildlife comes back**: in Clean the Earth the whales and dolphin pods are gone at first; each comes home once the ocean's health passes its mark (a pod at 30%, the first humpback at 20%, the last orca at 70%).
- **Records**: Real Facts (every fact you've found, with its source, and how to find the rest), Ocean Health zone by zone, and Clean the Earth's own stats and sixteen achievements (the drain-only achievements are hidden in this game).
- **The end**: when every zone is restored, the beach fills up, fireworks go up, the ending theme plays, the credits roll (with where the facts came from), and you can keep playing in the clean ocean or start a new, filthy world.



## The sea floor

`tools/bake.js` builds it as real sea floors go, by distance from the island: a shelf whose width changes round the coast (wide and shallow in front of the shack), with drowned shorelines (flat benches at old sea levels), sand waves, patch reefs and rocky outcrops; a shelf break, then a continental slope whose steepness and shape vary (an even ramp here, a hard drop there, a long gentle apron elsewhere), with slump benches in some sectors and meandering submarine canyons in others; then the rise and the abyssal plain, with elongated abyssal hills and flat sediment ponds; then seamounts (some flat-topped guyots), the ridge and the trenches. Below the shallows it also adds rough ground at the 100–250 m scale (warped ridges and knolls, bigger the deeper it goes and patchy from region to region), so no shelf, slope or plain is a clean ramp. It also bakes a rockiness map (bare rock or sediment), keeps the Titanic's stretch of plain at about 3,800 m, and levels a platform for Atlantis about 2,600 m down. Saves from an older sea floor (world versions 3 and 4, or any save whose lakes don't fit) are rebuilt on the new one from the water ledger, like the island move was.

Between grid points the floor is a cubic B-spline under water (`G.seabed_at`, `floor_at` in `common.gdshaderinc`), not flat triangles, and `detail_at` adds the small relief: dunes and megaripples on sediment, ridged outcrops broken into ledges with boulder lumps on rock, and below about 25 m knobbly ground at the 10–50 m scale (warped ridges, hummocks and hollows, up to several metres deep in the abyss). It's smoothed away round Atlantis and the sea caves (`G.flat_sites`, the `flat_sites` uniform). The detailed patch (1.5 m grid, 192 m) sits inside a relief ring (4 m grid, 640 m), so the relief shows as far as you can see under water; under water the terrain is shaded with smooth normals from the height field and softer light.

What grows follows the floor (`flora.gd`): coral reefs in patches on hard ground in the shallows, thickest on the knolls; seagrass meadows on shallow sand; kelp forests on rock a little deeper; sponge gardens and sea fans on rocky ledges down the slope; fields of sea pens on soft mud; giant tube worms only round the hydrothermal vents; boulders and rubble where it's rocky; bare sand and mud everywhere else.

## Atlantis, the sea caves and the undersea encounters

**Atlantis** (`atlantis.gd`) lies about 2 km west of the island, 2,600 m down: a domed palace on a low hill, a colonnade, two ring walls with arched gates, four avenues lit by crystal lamps, four temples (a big chest on each doorstep), statues of the sea god, about 90 houses and fallen columns. Sixteen mermaids swim their rounds of the city and chat if you swim up close. The lamps' glow carries through the black water, so you can find it from far off; a mermaid will also tell you the way. Finding it pays out once.

**Six sea caves** (`caves.gd`), one in each depth band from 25 m to 5,000 m, picked on gentle ground (`G.cave_sites`): hollow rock domes with a tunnel mouth facing downhill, crystals lighting the walls, a big chest at the back and three glowing geodes to collect. Their walls are round colliders; the ceiling and the roof are kept by `Caves.collide`, which the player calls after he moves.

**Undersea encounters** (`undersea.gd`): the director's third clock runs only while you're swimming well below the surface, every 2½–5 minutes: a **mermaid** seeks you out, leaves you a gift and tells you the way to Atlantis (or a cave you haven't explored); a **bait ball** of sardines with tuna darting through it (swim into the middle); a **golden fish** to chase down; a **glow bloom** of motes to collect.

**More big fish**, so a long sink always has something to see: bluefin tuna and ocean sunfish near the top, giant groupers on the reefs, oarfish in the twilight, sixgill sharks and glowing siphonophore chains further down, and rattails in the abyss (`life.gd`'s `EXTRA`; models in `build_giants.py`).

Things you can pick up or open (chests, relics, secrets, trinkets, pearls, geodes, the golden fish) have a pulsing gold outline (`highlight.gd`, `shaders/highlight.gdshader`), so they read as interactable at a glance.

## Saves

Progress saves to `user://drain_the_earth.json` (or `user://clean_the_earth.json`) every 8 seconds and when you quit. Machines keep working for up to an hour while you're away. Esc pauses for real: no play time, no machines, no events.

Saves carry a version number (`ver`). Version 2 introduced the water ledger: loading an older save works out how many liters are physically gone from the world and sets the depot total to match.

## The water ledger

Every cubic metre of water in the basin is worth a fixed number of liters, set by how deep it sits (`G._build_ledger`, from the hypsometry and the depth curve). Shallow water is cheap and trench water is worth a great deal, so the total over all the water is exactly 1.335 sextillion L however it's drained. `S.R` is every liter physically taken out; `S.D` is what's banked in the depot.

The ocean keeps its identity as it drops: when it splits at a ridge, the part leading down to the Mariana Trench stays the ocean and the rest become trapped lakes. Machines only pump the ocean. Trapped lakes are cleared by hand or with field pumps (each empties its lake in about a quarter of an hour). Field pumps don't show up in the Workshop until there's a trapped lake to use one on.

Machine water pays the depot-wide bonuses only (relics, refinery); the Mineral Filter and cash boosts apply to water you carry. Treasure, drops and visitors pay from a fixed reference for how far the depot has grown (`G.ref_income`), not from your own income.

## The campaign

Six chapters (`scripts/chapters.gd`): The Salt Shack, The Shallows, Continental Shelf, The Deep, The Abyss and Last Drop. A chapter opens when the ocean has dropped far enough (0, 25, 100, 3,000, 5,000 and 10,000 m) and the one before it is finished. Each has a few commissioning tasks (survey a wreck, ride a zip line, clear lake regions, find a relic...). Finishing them commissions the next machines: a machine tier can't be bought until its chapter is done, so buying machines alone stalls (in the simulator, at about −1,400 m).

Trapped lakes are grouped into regions (`scripts/regions.gd`). Each basin cut off from the ocean is a region; small ones (shelf terraces, rock pools) are grouped by area and depth. Getting close to a region (or a sonar ping) surveys it: puddles under 20 grid cells' worth finish on their own and the real lakes go on the map. Clearing a region pays coins and gems. From the Continental Shelf on, field pumps are networked: when a lake runs dry the pump walks on to the next lake in its region.

The world: you start on an island about 600 × 270 m, with the shack, deck, chairs, radio, torches and a
lot flattened for the depot (big enough for the final "Every Ocean on Earth" silo). There's no beach
ringing the sea: past the island it's open ocean. The map loops: swim or sail off any edge and you come
back on the opposite one (terrain and water are drawn with wrapped copies, so there's no visible seam).
Saves from the old beach world (version 2) move to the island: your drained total is kept and the new
sea is lowered to match; field pumps, the boat's spot, lake regions and waiting crates are reset.

Machines are light automation: up to 16 Intern Bots and one of each bigger machine. Each machine has two upgrades, Overclock (×2 output a level, 8 levels) and Wider Intake (×1.5 a level, 6 levels). Old saves with more than the cap keep about the same output as Overclock levels. A big screen beside the shack shows what your machines are pulling (L/s and Ɍ/s) and each machine's share.

The depot lot: the boardwalk ends before the depot (nothing clips through the deck), the machines' hose is a green garden hose laid beside the boardwalk and on along the beach and sea bed (re-laid every 5 m of sea level, always at least a metre under water), and every pour pops a big "+Ɍ…" over the depot. Depot upgrades:
- **Drain Cart**: a drain grate on a wheeled skid, hosed back to the depot. Step onto the grate with water in your tank and it drains down the hose into the depot, no button needed; drag the cart (hold E at its handle with an empty tank) as far as its hose reaches. Longer Hose (40 m to 2.8 km) sets how far, and Hose Pump how fast a full tank drains (3.3 s at first, down to 0.1 s). It can't drink the sea: you still fetch the water. (Saves with the old fixed Intake Drain get the cart for it, or the 150 back if they already had one.)
- **Pocket Portal**: Q sends your tank home from anywhere; only once the sea is down to −500 m, and dear.

The Workshop tabs (each with an icon): Pumps & Tanks, Upgrades, Robot (movement, tricks, swimming, climbing, Lucky Gulp, Heli-brella, Lucky Bubbles, pets), Machines (a list on the left: build and upgrade each), Depot, Explorer, Records (stats, the depot ladder, relics, sunken treasure, secrets), Map and Customize. The Field Notebook on the left is a checklist: a checkbox for each task, and a star you click (or N) to choose which one the on-screen marker points at.

Getting around: zip lines run from a tower next to the shack down to the bottom of the Mariana Trench (planned once and cached, so every cable clears the ground; two legs are motorised winches over the mid-ocean ridge). A line opens once its start is above water. Cliff slides are chutes down the steepest slopes near the towers. The Speed Boat is free and moored by the depot from the start; it floats on the same waves the water shader draws. Depot-tab upgrades: Bigger Hull (3 levels: more deck, steadier, room for more tanks), Engine (5 levels, +22% speed each) and Water Tanks (5 levels, 4× to 150× your tank). With the intake on (F while driving) the boat fills its tanks from the water under it, and unloads them automatically within 60 m of the depot.

## Money, saves and co-op readiness

Every change to Robo-Dollars and gems goes through `G.earn` / `G.spend` / `G.earn_gems` / `G.spend_gems` / `G.lose`, with a source (kept in `S.books`, for balancing). One-off rewards carry a stable id (`chest:2001`, `region:g1_1`, `task:2:0`, `order:canteen`...) and pay only once, ever (`S.claimed`). Every save key is listed as shared (the world and the crew's project: lakes, depot, machines, chapters, regions, the bank) or personal (each robot's tools, upgrades, look and settings) in `G.SHARED_KEYS` / `G.PERSONAL_KEYS`; `G.state_split()` splits a save that way, and the save tests fail if a new key isn't classified.

Opening balance profiles (`G.PROFILES`): "expedition" (default) and "classic" (the slower opening from before), switchable in Settings.

## Test tools

```
godot --headless --path . res://tools/savetest.tscn            # save integrity (13 checks, exit code 1 on failure)
godot --headless --path . res://tools/opening.tscn -- manual 20 # the opening, played: manual | explorer | machine
godot --headless --path . res://tools/sim.tscn -- hybrid 600 50 # the whole campaign's economy
```

Test scripts (`-- --play --script=steps.json`) can also `goto` wherever an expression says, e.g.
`G.sea_extras.flora.spot("kelp", P, 12.0)` (the nearest kelp at least 12 m down), place creatures with
`G.life.debug_put("octo", pos, n)`, and time the reef with `G.sea_extras.flora.bench()`. `snapcam` jumps the
camera to you; `G.giants.debug_board(P, i)` stands you on whale i, `debug_pod(P, i)` puts you by dolphin i and
`debug_lev(P)` by the leviathan.
`tools/particle_preview.gd` renders the particle shapes.

If a computer plays no sound, Settings → Audio shows the sound driver (a "Dummy" driver means the computer's
audio didn't start) with a Restart sound button; the same line is in the log at startup.

The save tests use their own file, never your game's save. They cover fresh, migrated (version 1), partly drained, offline, paused, maxed-out, overflow, finished, crates, orders and chapters, one-off rewards and state classification. The opening tool plays the first minutes with the real economy and a travel model measured in the game, with lucky bubbles off, and checks the brief's targets (first payout, first purchase, first worthwhile purchase, a new behaviour by 7 minutes, the shack running by 15).

## Balance simulator

```
godot --headless --path . res://tools/sim.tscn -- hybrid 600 50
```

Runs the economy with no rendering: `machine` buys the best-value machine as it goes, `naive` only the cheapest, and `hybrid` also gets each chapter's field tasks done a set number of minutes after the chapter opens; then the number of minutes and the starting coins. Add `timeline` for the sea level every ten minutes, `regions` for the trapped lakes at the end. It prints when each machine tier and depot stage arrives and how much water is left in trapped lakes. Tuning overrides: `cx=32 growth=1.15 mp=2,3.3,3,2.7` (machine upgrade prices: Overclock first price × machine price and growth, Wider Intake the same) `capx=.5`.

## Fonts

Baloo 2 and Inter, both under the SIL Open Font License (see `fonts/`).

## Models

The shack, tiki torches, palms (trunk, fronds, coconuts), boulders and boardwalk planks are built in
Blender from code: `tools/blender/build_assets.py` writes them to `models/*.glb` (run it with Python after
`pip install bpy`). They match the sizes and pivots of the meshes they replaced, so colliders and placements
are unchanged. Material slots are only names; `scripts/assets.gd` holds the palette that colours them.

The 15 depot stages come from `tools/blender/build_stages.py` (`models/stage_N.glb`), sized from each stage's
old meshes in `data/scene.json`: a bottle on a crate, a galvanised pail, a claw-foot tub, a cedar hot tub, a
tiled backyard pool, the Olympic pool's tiled shell (its loungers, umbrellas and lifeguard chair stay), a
riveted reservoir tank with a window, and glass silos with stone plinths, chunky riveted hoops, a striped
lighthouse dome, a lantern and a flag. The rising water is still each stage's own mesh; glass shows it.
`depot.gd` hides the old pieces (`STAGE_KEEP` lists the ones that stay). Rebuild one stage with
`python3 tools/blender/build_stages.py 7`.

The props come from `tools/blender/build_props.py`: the robot's torso, head, caps, boots, soles and mitten
hands (swapped in by geometry index through `SWAP` in `models.gd`, keeping the robot's own colours and
pivots), the beach loungers and parasols (`beach.gd` recolours each one's stripes), the old beach set's
umbrella and chair, the supply crate and its parachute, the Drain Cart and its wheels (and the old Relay Funnel cart), and the Speed
Boat's hull (same hull sections as the old procedural one) and its water drums.

`tools/blender/build_gear.py` adds the robot's gear and the big moving props: the eight back tanks and the
eight pump tools (`robot.gd` hides each exported shell and puts the model in its place, keeping the named
moving parts: the water gauge, the swirl, the fans, the crank and the squeeze bulb), the jointed arm and
shoulder socket (mirrored for the left), the field pump (a pontoon with a motor, a gooseneck riser and the
old glowing sight-glass ball) and the supply ship with its two propellers. Rebuild one with
`python3 tools/blender/build_gear.py tank_3`.

`tools/blender/build_sea.py` makes the underwater set: the treasure chest (its lid hinged at its own origin),
the relic plinth, the shipwreck, the skeleton, Lookout Rock, the clams and glowing anemones (one surface each,
coloured per instance), the sea turtle and its flippers, and the eleven sea-life kinds (`fish_<kind>`). The
sea life keeps the web version's swimming shaders: each model carries vertex colours (linear, turned into
display colours in `life.gd`) and its wiggle weight in UV2, heads toward +z as before.

`tools/blender/build_reef.py` makes the reef and its life (`flora.gd`, one shader: `shaders/flora.gdshader`):
staghorn, brain, table and pillar corals, sea fans, tube sponges, giant kelp, seagrass, sea grapes, feather-duster,
Christmas-tree and giant vent worms, reef anemones and glowing sea pens. Each carries its sway weight in UV2
(and a part flag: worm crowns, anemone tentacles) and is tinted per instance. They grow in 32 m cells around you
by depth and three noise fields (reefs in the shallows, kelp forests a little deeper, seagrass meadows near
shore, sponges and fans down the slopes, sea pens and vent worms in the deep); everything sways in a current
rolling across the floor and reacts to you through the `player_pos` shader global: kelp and grass part around
you, worms whip into their tubes and ease back out, anemones curl shut, sea pens glow brighter. As the sea
drains they're left high and dry: weeds lie flat and brown, corals bleach. It also rebuilds the octopus
(`octo_rig`) with its arms laid out straight, so `life.gd`'s shader can pose them: crawling, trailing behind
as it jets off, or reaching out to touch you.

Sea life has temperaments (`life.gd`): fish scatter when you swim at them and come back to look you over if
you hold still (puffers puff up, squid ink and jet off, shrimp flick backwards, sharks circle at a distance,
mantas don't care); octopuses crawl over, reach out a tentacle and flush with pale ripples of interest, or ink
and jet away if you rush them; crabs scurry in bursts, dig into the sand when you come close, and dance now
and then (more often if you stand and watch). The beach crabs dance too.

`tools/blender/build_giants.py` makes the big ones and the deep-sea kinds: humpback, blue and sperm whales and
orcas (their body profiles go to `data/giants.json`, which `giants.gd` turns into walkable colliders), the
dolphin, giant and colossal squid, the leviathan's head, body segment and tail, and the hatchetfish,
anglerfish, gulper eel, vampire squid, dumbo octopus, sea pig, tripod fish and snailfish, the bigger open-water
fish (tuna, sunfish, grouper, oarfish, sixgill shark, rattail, siphonophore) and three mermaids (UV2 = swim weight,
glow). `tools/blender/build_atlantis.py` makes Atlantis (palace, temple, houses, columns, gate, statue, lamps,
walls, crystals) and the sea cave. `tools/blender/build_titanic.py` makes the Titanic's bow and stern sections and the debris field, and
the twelve sea-floor trinkets.

`giants.gd` runs the whales (cruising loops offshore, surfacing to blow and diving; swim into one's side at
the surface to climb on, and it carries you while you walk about its back), the dolphin pods (porpoising and
leaping; press E beside one to hold its dorsal fin and steer it) and the leviathan (one 180 m serpent in
the trench, harmless, groaning in the dark; you can climb onto its back and it carries you). `deep.gd` places the Titanic at about 3,800 m (bow, stern and
debris, with solid hulls and decks; finding her pays once), drifts marine snow down through the dark below
150 m, and scatters trinkets on the sea floor that are sold the moment you touch them (worth more the
deeper they lay; a jingle of loose change, `make_sfx.py` `change`). The deep kinds live in `life.gd`, each
keeping to its own depths (`zy`). Every creature near you is solid: they queue circles with `G.add_mob` each
frame (`G.col_mob`), which the robot's collision treats like rocks and posts.

`tools/blender/build_misc.py` makes the rest: the zip-line deck, pulley and trolley and the slide's entrance
arch; the beach crabs and gulls; the pets (their moving legs, claws and eye stalks kept); the interns' and
visitors' limbs (with the robot's rounded parts swapped in by geometry) and every visitor's things; the
ending's hatch doors, button pedestal and UFO saucer; the alien bottle's frame; the boardwalk's post caps,
lanterns, planters and benches; the robot's headlamp housings and six hats; the secrets' little chests and
gems; the vents' chimneys; and the shack's radio. The Reservoir Tank (`build_stages.py 6`) has board
cladding, corner posts, a ladder to a railed roof walk, an inflow pipe and a two-tone roof.
The zip-line towers stack 4 m leg sections (`zip_leg`) on concrete footings, with painted beams and
X-braces at every storey; the cliff slides are striped (vertex colours) with a rolled yellow lip along both
edges, stand on stilts with a cradle under the chute, and start from a little plank landing.

`tools/blender/build_extras.py` adds Granny's knits (the ribbed scarf and its swinging ends, the antenna
mitten, the heart, fish and star charms, the leg warmers), the beach-chair drink's hurricane glass and
garnish, and the biggest secrets' one-off landmarks (`sec_*`, swapped in by `depot.gd`'s `SECRET_MODELS`;
the sunken galleon reuses the shipwreck).
It also makes the event pickups (the parcel, the fallen star, the message bottle), the sand castles, the
Speed Boat's wheel and propeller, the intake drain's grate and kerb, the big screen's posts and frame, and
the tsunami: a curling wave with foam along its lip (scaled by `events.gd` as it rolls in).

## Music

All ten songs are recorded arrangements: `tools/music/island_time.py` and `tools/music/songs.py` (the other
nine: a written A and B section each, arranged by role) write one MIDI file per instrument (melody, harmony, bass, guitar skank, marimba, pad, hand percussion), and
`python3 tools/music/render.py <song id ...>` plays them through a SoundFont with FluidSynth, mixes them with
Pedalboard (per-instrument EQ, reverb, delay, chorus, compression; a gentle master chain and limiter),
evens the loudness to -16 LUFS and writes `music/<song id>.ogg` as a seamless loop (reverb tails and ringing
notes past the end are folded back onto the start). `audio.gd` plays a song's OGG when there is one, with the sprint/dive shaker still
layered on top in time; songs without one keep the synthesized version.
The ending theme, "Off to the Stars" (`tools/music/ending.py`, `music/ending.ogg`), is the Island Time tune
scored for the launch: a suspense build, a cymbal swell into the full band and choir as the ship climbs, then
a gentle steel-drum and celesta reprise under the credits roll (`ui.gd` `show_ending`; loading a finished game
skips straight to the ending card).
Instruments: GeneralUser GS by S. Christian Collins (free to use; https://github.com/mrbumpy409/GeneralUser-GS).

## Sound effects

`python3 tools/sfx/make_sfx.py [name ...]` designs every sound effect, ambience loop and jingle and writes
`sfx/<name>_<variant>.ogg` (loops: `sfx/loop_<name>.ogg`): layered, shaped noise and tones in numpy,
instrument samples from the same SoundFont for the musical ones (coins, secrets, level-ups, the depot
fanfares), and Pedalboard for filters, saturation and room. `audio.gd` plays a file when there is one and
falls back to its own synthesis otherwise (and then skips synthesizing what the files cover).

Visitors talk in robot babble: `make_sfx.py` builds eight vowel syllables per voice (a buzzy source through two
formant filters, ring-modulated for the robot in them; `voice_uncle`, `voice_grandma`, `voice_prof`, `voice_dj`,
`voice_mail`, `voice_squad`) and `audio.gd` `babble()` strings a burst of them from the speaker, as long as the line,
rising at a question.
