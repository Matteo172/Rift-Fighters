# Rift Fighters

A 2D, 1v1 anime-style fighting game with an original cast, made in Godot 4 with GDScript. A personal project, made for fun.

![Title screen](docs/images/title.png)

## Features

- 4 fighters with their own moves, movement and unique mechanics
- Local versus for two players, or VS CPU with Easy, Normal and Hard
- Keyboard and controllers at the same time, with remappable controls
- Combos, special moves, ultimates, throws and high / low blocking
- Best of 3 rounds with a 99-second timer

## Fighters

| Fighter | Style | Special trait | Ultimate |
|---|---|---|---|
| **Riko Vane** | All-rounder | Blocked hits charge her gauntlets. Can dash in the air | Express Thunder |
| **Tavi Cross** | Rushdown | Attacks on the beat recover faster. Can double jump | Last Song |
| **Bram Holt** | Heavy brawler | His stone arm takes a hit without stopping. Has an unblockable grab | Bedrock |
| **Vesper Lorne** | Zoner | Plants a lantern that bursts and can be lit again. Can glide | Lights Out |

![Character select](docs/images/character_select.png)

| | |
|---|---|
| ![Vesper's Lights Out against Bram](docs/images/lights_out.png) | ![Tavi's Bass Drop against Riko](docs/images/bass_drop.png) |

## How to run

1. Install [Godot 4.8](https://godotengine.org/download) or newer. The standard version is enough.
2. Clone or download this repository.
3. In Godot, choose **Import**, select `project.godot`, then press **F5**.

The first import takes a moment while Godot prepares the sprites.

## Controls

These are the defaults. They can be changed in Options.

| Action | Keyboard P1 | Keyboard P2 | Controller (Xbox / PlayStation) |
|---|---|---|---|
| Move | W A S D | Arrow keys | D-pad / Left stick |
| Light | U | Numpad 4 | X / Square |
| Heavy | I | Numpad 5 | Y / Triangle |
| Special | O | Numpad 6 | B / Circle |
| Block | J | Numpad 1 | A / Cross |
| Ultimate (full meter) | K | Numpad 2 | RT / R2 |
| Dash | L | Numpad 3 | RB / R1 |
| Pause | Esc | Numpad Enter | Start / Options |

- **Special moves:** Special, Back + Special, or Down + Special
- **Unique move:** Block + Special
- **Throw:** Forward + Light + Heavy, up close

The pause menu lists the special moves of both fighters. F1 shows the hitboxes.

## Project layout

| Folder | Contents |
|---|---|
| `characters/` | One folder per fighter: stats, moves, animations and sprites |
| `systems/` | Input, combat, match rules, camera and CPU |
| `stages/` | The match and the practice arena |
| `ui/` | Menus and HUD |
| `tests/` | Automatic checks, one scene per suite |
| `tools/` | Scripts that generate effects and extra poses |

The full design, including how to add a fighter, is in [SPEC.md](SPEC.md).

To run a test suite:

```
godot --headless --path . res://tests/fighters_test.tscn
```

## Still to come

Fight sounds and music, a training mode, an arcade mode, and more stages and fighters.

## Credits

Font: Jersey 10, under the license in [ui/fonts](ui/fonts/LICENSE-jersey-10.txt).
