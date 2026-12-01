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
| Space | Jump, double-jump, swim up. After your last jump: tap to dive, hold to fly the Heli-brella |
| E | Hold to pump; pour at the depot; change station at the radio |
| C | Crouch, swim down |
| F | Place or pick up a field pump |
| Q | Pocket Portal (send your tank home) |
| Tab / Esc | Workshop |
| M | Music on/off |
| Drag / scroll | Camera |

Walk into a cliff to climb it.

## Extras

- **Quackers** (Workshop › Fun): a rubber duck who follows you, paddles beside you to speed up your pump, cheers when you pour and fetches treasure. Stand still next to him for a moment.
- **Lucky Bubbles**: every 30 s or so a coloured bubble floats up near you and waits up to 90 s. Popping it gives a short boost: Double Cash, Double Pump, Turbo Legs, Moon Jump, Big Gulp (double tank) or Treasure Magnet. Rainbow bubbles give them all. Upgrades in Workshop › Fun.
- **Pump arm parts**: every pump has four parts: Impeller (speed), Lucky Gulp (a chance of ten seconds of water at once; overflow arcs straight to the depot), Wide Mouth (bigger tank, thicker stream) and Mineral Filter (more Robo-Dollars).
- **Supply drops**: every three minutes a flying pirate ship ("You can do it!") parachutes a crate onto the beach or into the water near it. Crates wait until you collect them.
- **Events** every twelve minutes: Rainstorm, Waterspout, Tsunami, Robot Squad, Meteor Shower, Bottles Ashore.
- **Cannonball Scoop** (Workshop › Robot › Tricks): land in the water hard enough and the splash fills your tank.
- **Hats and trails** (Workshop › Customize): party hat, flower crown, captain's hat, propeller beanie, royal crown; sparkle, bubble and rainbow trails.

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
| `scripts/events.gd` | The twelve-minute events |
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

## Saves

Progress saves to `user://drain_the_earth.json` every 8 seconds and when you quit. Machines keep working for up to 2 hours while you're away.

## Fonts

Baloo 2 and Inter, both under the SIL Open Font License (see `fonts/`).
