# Rift Fighters

A 2D, 1v1 anime-style fighting game with an original cast, made in Godot 4 with GDScript. A personal project, made for fun.

## Features

- 4 fighters with their own moves, movement and awakening
- Local versus for two players, or VS CPU with Easy, Normal and Hard
- Keyboard and controllers at the same time, with remappable controls
- Combos, skills, throws and dodges, with blocking by holding away
- A three-part bar: spend it on skills, or fill it to awaken for 12 to 16 seconds with stronger skills and a third one
- Best of 3 rounds with a 99-second timer

## Fighters

| Fighter | Style | Special trait | Third skill |
|---|---|---|---|
| **Riko Vane** | All-rounder | Blocked hits charge her gauntlets. Can dodge in the air | Express Thunder |
| **Tavi Cross** | Rushdown | Attacks on the beat recover faster. Can double jump | Last Song |
| **Bram Holt** | Heavy brawler | His kick and charge take a hit without stopping. Has the strongest throw | Bedrock |
| **Vesper Lorne** | Zoner | Plants a lantern that bursts and can be lit again. Can glide | Lights Out |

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
| Block | Hold away | Hold away | Hold away |
| Punch | J | Numpad 1 | X / Square |
| Kick | K | Numpad 2 | A / Cross |
| Dodge | L | Numpad 3 | B / Circle |
| Skill 1 | U | Numpad 4 | Y / Triangle |
| Skill 2 | I | Numpad 5 | RB / R1 |
| Awaken, then Skill 3 | O | Numpad 6 | RT / R2 |
| Pause | Esc | Numpad Enter | Start / Options |

- **Skills 1 and 2** cost one of the three parts of the bar.
- **Awaken** when the bar is full. Skills are then free and stronger, and the same button does the third skill once. When the time is up, the bar is empty.
- **Throw:** Forward + Punch + Kick, up close

The pause menu lists the skills of both fighters. F1 shows the hitboxes.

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
