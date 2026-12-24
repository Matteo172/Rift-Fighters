# SPEC.md: Rift Fighters

## 1. Overview

A 2D, 1v1 fighting game with an anime-inspired look and an original cast. Playable with keyboard or any controller (wired or Bluetooth).

- **Engine:** Godot 4.x (GDScript)
- **Platform:** PC (Windows first, Linux/macOS later)
- **Players:** 1 to 2 local (Player vs Player, Player vs CPU)
- **Target framerate:** fixed 60 FPS game logic

### 1.1 Originality note

This is a personal, just-for-fun project with its own cast. Rules:

- Fighters, stages, names, moves and stories are original. No existing anime or game characters, and no renamed look-alikes.
- All sprites, sounds and music must be original or properly licensed. No ripped assets.
- Keep the code data-driven so fighters are easy to add or change.

---

## 2. Scope

### 2.1 Version 1.0 (MVP)

- 4 playable characters (Riko Vane, Tavi Cross, Bram Holt, Vesper Lorne)
- 1 stage
- Local versus (P1 vs P2)
- Versus CPU (basic AI)
- Best of 3 rounds, 99-second timer
- Keyboard + controller support with remapping
- Title, character select, pause and results screens

### 2.2 Later versions

- Remaining roster (see section 6)
- Training mode (hitbox view, frame data, dummy settings)
- Arcade mode
- More stages
- Online play with rollback netcode (stretch goal)

### 2.3 Out of scope for 1.0

- Online play
- 3D graphics
- Story mode
- Tag team / assists

---

## 3. Controls

### 3.1 Virtual buttons

All input is converted into these virtual actions per player:

| Action | Purpose |
|---|---|
| `up`, `down`, `left`, `right` | Movement, jump, crouch |
| `light` | Fast, low damage attack |
| `heavy` | Slow, high damage attack |
| `special` | Character special moves |
| `block` | Guard |
| `ultimate` | Super move (costs full meter) |
| `dash` | Quick dash forward / back |
| `pause` | Pause menu |

### 3.2 Default bindings

| Action | Keyboard P1 | Keyboard P2 | Controller (Xbox / PlayStation) |
|---|---|---|---|
| Move | W A S D | Arrow keys | D-pad / Left stick |
| Light | U | Numpad 4 | X / Square |
| Heavy | I | Numpad 5 | Y / Triangle |
| Special | O | Numpad 6 | B / Circle |
| Block | J | Numpad 1 | A / Cross |
| Ultimate | K | Numpad 2 | RT / R2 |
| Dash | L | Numpad 3 | RB / R1 |
| Pause | Esc | Numpad Enter | Start / Options |

### 3.3 Input requirements

- Any controller recognized by the OS must work (Xbox, PlayStation, Switch Pro, generic). Bluetooth and wired are treated the same.
- Use Godot's `Input` / `InputMap` with joypad device IDs per player.
- Hot-plug support: detect controller connect / disconnect at runtime. Pause the match if a player's controller disconnects.
- Device assignment screen: before character select, each player presses a button to claim a device (keyboard P1, keyboard P2, or a controller). One player can continue alone; Versus is then off.
- Left stick deadzone: 0.3 (configurable).
- Remapping screen in Options. Save bindings to `user://controls.cfg`.
- Remapping to a used key swaps the two, so nothing is left unbound. All controllers share one layout. F1 to F12 are reserved.
- Menus use fixed keys that remapping cannot change: confirm is U, Space, Numpad 4, Enter or A / Cross; back is J, Esc, Numpad 1, Backspace or B / Circle.

### 3.4 Input buffer and motions

- Store the last **15 frames** of input per player.
- A button press stays valid for **5 frames**, so slightly early inputs still come out.
- Directions are stored relative to facing side (forward / back), not left / right.
- Supported motions:
  - Quarter circle forward (QCF): down, down-forward, forward + button
  - Quarter circle back (QCB): down, down-back, back + button
  - Double tap forward / back: dash (alternative to dash button)
- Simple inputs always work (e.g. `forward + special`). Motion inputs give a small bonus (+10% damage) for advanced players.

---

## 4. Core mechanics

### 4.1 Match rules

- Best of 3 rounds.
- Round timer: 99 seconds. When time runs out, the player with more health % wins the round. If equal, draw (both get a round).
- Health and meter reset each round, except meter carries over at 50%.
- A double K.O. is also a draw: both get a round. If that takes both players to 2 rounds, the match is a draw game.
- The timer stops during hit-stop and ultimate freezes. Nothing can hit once a round is decided.

### 4.2 Movement

- Walk forward / back
- Jump (neutral, forward, back), fixed arc
- Crouch
- Dash forward / back (short burst, back dash has brief invincibility)
- Each fighter also moves in their own way: Riko dashes once in the air, Tavi jumps again in the air, Bram has a long heavy dash, Vesper blinks and glides while `up` is held
- Fighters always face each other (auto turn when crossing over, only on the ground)

### 4.3 Attacks

- **Light:** fast startup, chains into light, heavy or special
- **Heavy:** slower, more damage and knockback
- **Special:** character specific (projectiles, rush moves, etc.). The main special is neutral or forward + `special`; others use back or down + `special`
- **Unique mechanic:** `block` + `special`
- **Ultimate:** cinematic super move, costs 100 meter
- **Throw:** forward + light + heavy at close range, cannot be blocked
- Standing, crouching and jumping versions of light and heavy

### 4.4 Defense

- Hold `block` to guard. Standing block stops high and mid attacks, crouching block stops low and mid.
- Overheads (jump-ins, some specials) must be blocked standing.
- Chip damage: specials and ultimates do 10% damage on block.
- Guard gauge (optional for 1.0): blocking too much leads to a guard break.

- **Armor:** some moves take one hit without stopping. It does half damage and cannot K.O. Throws and ultimates go through

### 4.5 Combo system

- Cancel order: light > heavy > special > ultimate
- Damage scaling: each hit after the 3rd does 10% less, minimum 30%
- Combo counter shown on screen
- Hitstun decay to prevent infinite combos: hits after the 3rd stun for 2 frames less each (minimum 4)
- A fighter hit in the air stays in hitstun until landing, then is knocked down

### 4.6 Meter (energy)

- Range: 0 to 100
- Gain: +5 for landing a hit, +3 for getting hit, +2 for blocking
- Ultimate costs 100

### 4.7 Hit feel

- Hit-stop: freeze both fighters 4 to 8 frames on hit (heavier hit = longer)
- Ultimates freeze both fighters for 36 frames while the move name shows
- Screen shake on heavy hits and ultimates
- Hit sparks and sound effect per hit strength

---

## 5. Technical design

### 5.1 Game loop

- All gameplay logic runs in `_physics_process` with Physics FPS locked at 60.
- Rendering may run faster, but logic is frame-based.
- Game logic must be deterministic (same inputs = same result). This keeps rollback netcode possible later.
- No `randf()` in gameplay without a seeded RNG.

### 5.2 Character state machine

States:

```
Idle, Walk, Crouch, Jump, Dash,
Attack, Block, Hitstun, Blockstun,
Knockdown, GetUp, Throw, Thrown,
Ultimate, Victory, KO
```

Each state defines: allowed transitions, whether input is accepted, and which animation plays.

### 5.3 Hitboxes and hurtboxes

- **Hurtbox:** where a fighter can be hit (changes per animation frame)
- **Hitbox:** active part of an attack
- **Pushbox:** keeps fighters from overlapping
- Boxes are defined per frame in move data, not drawn by hand in the scene.
- Debug toggle (F1) draws all boxes: hurtbox blue, hitbox red, pushbox green.

### 5.4 Move data format

Each character has a `moves.json` holding a list of moves. Example:

```json
{
  "id": "riko_light_1",
  "name": "Jab",
  "input": "light",
  "state": "standing",
  "startup": 4,
  "active": 3,
  "recovery": 8,
  "damage": 40,
  "hitstun": 14,
  "blockstun": 10,
  "pushback": 20,
  "meter_gain": 5,
  "guard": "mid",
  "hitstop": 4,
  "launch": 0,
  "shake": 0,
  "cancel_into": ["light", "heavy", "special", "ultimate"],
  "chain": "riko_light_2",
  "hitboxes": [
    { "frame": 4, "x": 30, "y": -115, "w": 60, "h": 22 }
  ]
}
```

- Frames count from 0, so a move with 4 startup frames first hits on frame 4.
- Hitboxes are written facing right, measured from between the feet. A box stays out until a later `frame` replaces it.

| Field | Meaning |
|---|---|
| `state` | `standing`, `crouching`, `jumping`, or `chain` (only reachable through another move's `chain`) |
| `guard` | `mid`, `high` (block standing), `low` (block crouching) or `throw` (cannot be blocked) |
| `hitstop` | Frames both fighters freeze on contact |
| `launch` | Upward speed given to the defender. Above 0 it leads to a knockdown |
| `shake` | Screen shake strength in pixels (visual only) |
| `chain` | Optional. Move that `light` cancels into |
| `direction` | Optional, specials only. `back` or `down`. Without it, the move is the main special |
| `motion` | Optional. `qcf` or `qcb`, gives the +10% damage bonus |
| `advance` | Optional. `from`, `to` and `speed`: moves the fighter forward during those frames |
| `invincible` | Optional. Number of invincible frames at the start |
| `projectile` | Optional. `frame` it appears, `x`, `y`, `w`, `h`, `speed` and `lifetime`. One per fighter at a time. With `rise` and `gravity` it flies in an arc and ends on the floor |
| `armor` | Optional. `from` and `to`: frames that take one hit without stopping |

### 5.5 Character stats format

`stats.json` per character:

```json
{
  "id": "riko",
  "display_name": "Riko Vane",
  "world": "Stormline",
  "concept": "Storm courier with lightning gauntlets",
  "health": 1000,
  "walk_speed": 4.0,
  "air_speed": 5.0,
  "dash_speed": 10.0,
  "jump_height": 18.0,
  "gravity": 0.9,
  "weight": 1.0,
  "body_width": 60,
  "body_height": 150,
  "crouch_height": 100,
  "dash_frames": 16,
  "backdash_frames": 20,
  "backdash_invincible": 8,
  "unique_mechanic": "overdrive"
}
```

Speeds are in pixels per frame. `jump_height` is the upward launch speed, not the height reached. `weight` is not used yet.

Other fields:

| Field | Meaning |
|---|---|
| `archetype`, `color`, `color_2`, `ratings`, `trait`, `movement`, `face_drop` | Shown on character select and in the pause menu. Ratings go from 1 to 5. `face_drop` lowers the card's close-up |
| `air_dash_frames`, `air_dash_speed` | Optional. Allows one air dash per jump |
| `air_jumps`, `air_jump_height` | Optional. Extra jumps in the air |
| `glide_speed` | Optional. Fastest fall while `up` is held |
| `cpu` | Optional. `far` and `middle` plan weights for this fighter's CPU |

### 5.6 Folder structure

```
/project
  project.godot
  /characters
    /_base           (base_fighter.gd, fighter_sprite.gd, projectile.gd)
    /riko
      riko.tscn
      riko.gd         (unique mechanic only)
      stats.json
      moves.json
      animations.json
      /sprites
      /sfx
    /tavi             (also encore.gd)
    /bram
    /vesper           (also lantern.gd)
  /stages
    /match            (real match: rounds, camera, HUD)
    /training_ground  (practice arena, base for the match, stage art)
    stage_backdrop.gd
  /systems
    input_manager.gd
    input_buffer.gd
    device_assignment.gd
    control_bindings.gd
    menu_input.gd
    menu_sounds.gd
    game_session.gd
    settings.gd
    combat_manager.gd
    hitbox_system.gd
    hit_effects.gd
    camera_controller.gd
    match_manager.gd
    cpu_controller.gd
  /ui
    combat_hud.gd     (health, meter, combo)
    match_hud.gd      (adds timer, round markers, announcements)
    input_display.gd
    ui_draw.gd
    menu_screen.gd    (base for all menus)
    fighter_portrait.gd
    /art              (logo, menu background)
    /fonts            (Jersey 10, with its license)
    title_screen.tscn
    mode_select.tscn
    device_assignment_screen.tscn
    character_select.tscn
    options_menu.tscn
    controls_menu.tscn
    pause_menu.tscn
    results_screen.tscn
  /audio
    /music
    /sfx
  /tests
  /tools             (art generators)
```

### 5.7 Adding a new character

Adding a fighter must only need:

1. New folder under `/characters`
2. `stats.json` + `moves.json` + `animations.json`
3. Sprites and sounds
4. Optional script for the unique mechanic (extends `base_fighter.gd`)
5. Register in `characters/roster.json`

No changes to core systems.

---

## 6. Roster

Names and ideas for the later fighters are drafts.

| # | Fighter | Concept | Archetype | Unique mechanic | Ultimate | Version |
|---|---|---|---|---|---|---|
| 1 | Riko Vane | Storm courier whose gauntlets store lightning | All-rounder | Overdrive: temporary speed and damage boost that drains health. Passive: Static Charge | Express Thunder: lightning strikes forward | 1.0 |
| 2 | Tavi Cross | Street dancer who never stops moving | Rushdown | Encore: an afterimage that repeats her next ground attack. Passive: Tempo | Last Song: a wall of sound covers the floor ahead | 1.0 |
| 3 | Bram Holt | Brawler with one arm of living stone | Heavy brawler | Stone Grip: a grab that cannot be blocked. Passive: Stone Arm | Bedrock: rock spikes run along the ground | 1.0 |
| 4 | Vesper Lorne | Lamplighter who throws lanterns | Zoner | Lantern: stays on stage, bursts and can be lit again | Lights Out: pillars of light close in from far away | 1.0 |
| 5 | Marlo | Dockyard crane operator with cable hooks | Long-range grappler | Hooks anchor to walls for long-reach throws | Dead Lift | Later |
| 6 | Sable | Fencing champion with a glass sword | Sword rushdown | Sharpen: faster attacks, weaker guard | Shatterpoint | Later |
| 7 | Otto | Clockmaker with a wind-up automaton | Puppet fighter | Automaton attacks on its own until it winds down | Overwound | Later |
| 8 | Gran Tilda | Retired champion who runs the snack stand | Secret boss | One perfect counter per match | Closing Time | Later |

Balance note: Gran Tilda is unlocked as a joke / boss character and is excluded from balance rules.

### 6.1 Per-character kit template

Each fighter needs:

- Standing light x2 (chain), standing heavy
- Crouching light, crouching heavy (low / sweep)
- Jumping light, jumping heavy (overhead)
- Throw
- 3 special moves (e.g. projectile, rush, anti-air)
- 1 ultimate
- 1 unique mechanic
- Animations: idle, walk fwd/back, crouch, jump, dash, block (stand/crouch), hitstun, knockdown, get up, intro, victory, KO

### 6.2 Riko move list

| Move | Input | Notes |
|---|---|---|
| Stormline Rush | `special` or forward + `special` (QCF bonus) | Rushing punch, knocks down |
| Static Charge | passive | Three blocked hits charge her. The next heavy or special does 50% more damage |
| Air dash | `dash` in the air | Once per jump |
| Volt Parcel | back + `special` (QCB bonus) | Ball of lightning, can be jumped over |
| Skyhook | down + `special` | Anti-air uppercut, invincible for 9 frames, very slow recovery |
| Overdrive | `block` + `special` | 6 seconds of +30% speed and +20% damage, drains up to 180 health. Use again to end it early |
| Express Thunder | `ultimate` | Lightning strikes that move forward |

### 6.3 Tavi move list

| Move | Input | Notes |
|---|---|---|
| Cartwheel | `special` or forward + `special` (QCF bonus) | Cartwheel kick that moves forward, knocks down |
| Tempo | passive | A ring pulses at her feet every 32 frames. Lights, heavies and specials started while it is gold recover 4 frames faster |
| Double jump | `up` in the air | Once per jump |
| Triple chain | `light` x3 | The only fighter with three lights. Pirouette moves forward, Floor Spin hits both sides, Somersault stays out long |
| High Note | back + `special` (QCB bonus) | Fast shot at head height, can be ducked |
| Bass Drop | down + `special` | Anti-air sound column, invincible for 9 frames, very slow recovery |
| Encore | `block` + `special` | Waits up to 4 seconds, then repeats her next light, heavy or rush for 50% damage. Disappears if it or Tavi is hit |
| Last Song | `ultimate` | Wall of equalizer bars along the floor |

### 6.4 Bram move list

The slowest, with the most health and damage.

| Move | Input | Notes |
|---|---|---|
| Quarry Charge | `special` or forward + `special` (QCF bonus) | Long shoulder charge with armor, knocks down |
| Boulder Toss | back + `special` (QCB bonus) | Thrown in an arc. Flies over close opponents |
| Quake | down + `special` | Rocks on both sides. Must be blocked crouching |
| Stone Grip | `block` + `special` | Grab with more range and damage than a throw, slow if it misses |
| Bedrock | `ultimate` | Rock spikes that travel along the ground |
| Stone Arm | passive | Stone Hook (standing heavy) and Quarry Charge have armor |

### 6.5 Vesper move list

Long reach and ranged attacks, low damage up close.

| Move | Input | Notes |
|---|---|---|
| Wisp | `special` or forward + `special` (QCF bonus) | Fast straight shot |
| Lamp Lob | back + `special` (QCB bonus) | Lantern thrown in an arc. Must be blocked standing |
| Beacon | down + `special` | Anti-air pillar of light, slow recovery |
| Lantern | `block` + `special` | Plants a lamp post. Again: it bursts for 85. Once more: it lights again. Each use needs 40 frames in between. Enemy attacks break it |
| Lights Out | `ultimate` | Pillars of light that start far away and close in |
| Blink, glide | `dash`, hold `up` in the air | Short, very fast dash and a slow fall |

---

## 7. Stages

- Width: about 2.5 screens, solid walls at both ends
- Camera follows the midpoint of the fighters and zooms out slightly when they are far apart
- Fighters cannot move further apart than the zoomed out screen can show
- Background: 2 to 3 parallax layers
- 1.0 stage: "Training Ground", a hilltop weather station at dusk. Redraw with `tools/generate_training_ground_art.gd`

---

## 8. UI and screens

### 8.1 Flow

```
Title > Device Assignment > Mode Select (Versus / vs CPU / Training / Options)
      > Character Select > Stage Select > Match > Results > back to Character Select
```

- Stage Select is skipped while there is only one stage.
- Training is shown as "coming later" until phase 8.
- Against the CPU, P1 picks their own fighter first, then the CPU's.
- Character select shows both picks large at the top (ratings, moves, passive) and the roster as a row of cards at the bottom.
- Results offers a rematch, character select or the main menu.
- Both players may pick the same fighter. P2 then gets a color tint.

### 8.2 HUD

- Health bars (top, P1 left, P2 right), with a delayed "red" damage bar
- Meter bars (bottom)
- Timer (top center)
- Round win markers
- Combo counter and damage number
- "ROUND 1", "FIGHT!", "K.O.", "TIME" announcements

### 8.3 Menus

- Fully navigable with keyboard and controller (no mouse required)
- Options: controls remap, deadzone, volume (music / SFX), fullscreen toggle
- Volume, fullscreen and CPU level are saved to `user://settings.cfg`. The sliders control the Music and SFX buses, the menus have sounds, fights and music do not yet
- Pause menu: resume, restart, character select, main menu, and both move lists with the real buttons

---

## 9. CPU opponent

### 9.1 Basic AI (1.0)

- Reads distance to the player
- Far: walk forward or use a projectile
- Close: random light / heavy / throw, sometimes block
- Reaction delay: 12 to 20 frames on Normal (so it is beatable)
- `cpu_controller.gd` presses the same virtual buttons as a player, so it follows all the same rules
- It answers each attack, jump and shot at most once, by chance (55% to block an attack on Normal)
- Pokes from heavy range, does short combos, throws opponents who block, and uses its ultimate and unique mechanic
- Attack ranges come from `moves.json`, so new fighters work without extra code. `wants_unique()` in a fighter's script says when its unique mechanic is worth using
- Choices come from a seeded generator with a new seed every match. A replay must save the seed

### 9.2 Difficulty

| | Easy | Normal | Hard |
|---|---|---|---|
| Reaction (frames) | 20 to 30 | 12 to 20 | 9 to 14 |
| Pause after attacks (frames) | 16 to 40 | 4 to 18 | 1 to 7 |
| Blocks an attack it sees | 25% | 55% | 85% |
| Adds each next combo hit | 25% | 60% | 88% |
| Extra | Sometimes hesitates | | Predicts movement, attacks more |

- Damage, health and speed are the same on every level. The CPU never reads the player's buttons
- Chosen with left / right on VS CPU, or on the results screen before a rematch. Saved to `user://settings.cfg`
- The numbers are in `LEVELS` in `cpu_controller.gd`

### 9.3 Later

- More character specific behavior (Vesper already keeps her distance)

---

## 10. Art and audio

- **Style:** fighters are pre-rendered 3D models in 640 x 640 px frames, shown at 0.38x (about 150 px tall) with smooth filtering. Stages, logo and menus are pixel art
- **Riko Vane:** teal hair, goggles, yellow jacket, blue gauntlets, red boots, cyan lightning
- **Tavi Cross:** pink braid, white wraps, purple pants, yellow sash, pink sparks
- **Bram Holt:** bald, orange beard, green overalls, one arm of cracked stone with orange light
- **Vesper Lorne:** blue hooded coat with gold trim, hidden face, floating lantern, green light
- **Strips:** each animation is one image, `sprites/<id>_<animation>.png`. Import them with mipmaps on
- **Crouching and jumping attacks:** the models have no renders for these, so `tools/build_model_poses.gd` joins each model's punches to its crouching or jumping legs. Replace them when real renders exist
- **Effects:** redraw with `tools/generate_fighter_effects.gd`
- **`animations.json`:** lists the strips, the ground anchor and `clips`, which pick the frames for each state and move (`walk:0-7`). Attacks have startup, active and recovery frames that stretch to fit `moves.json`, so changing frame data needs no new art
- **Fallback:** a character without `animations.json` is drawn as colored boxes
- **Animation budget:** the current models have 52 rendered frames each; more can be added per move
- **Placeholders:** colored rectangles until the engine is done
- **Audio:** original or royalty-free SFX (freesound.org, OpenGameArt). No anime soundtracks or voice clips.

---

## 11. Milestones

| Phase | Deliverable | Done when |
|---|---|---|
| 1. Prototype | Two box fighters | Both can walk, jump and punch; P1 on keyboard, P2 on controller |
| 2. Input | Input manager + buffer | QCF / QCB detected; hot-plug works; device assignment works |
| 3. Combat core | Hitboxes, damage, block, combos, meter | Box fighters can combo, block and use an ultimate |
| 4. First fighter | Riko fully animated | All moves from section 6.1 work with real sprites |
| 5. Playable match | 2 fighters, stage, HUD, menus, controls remapping | Full match from title to results, playable with any input device |
| 6. CPU | Basic AI | Can play a full match vs CPU |
| 7. Content | More fighters and stages | Each new fighter follows section 5.7 |
| 8. Extras | Training mode, arcade (difficulty is done) | As listed in 2.2 |

---

## 12. Testing checklist

- [ ] Keyboard P1 + keyboard P2 on the same keyboard (no ghosting on common combos)
- [ ] Keyboard vs controller
- [ ] Controller vs controller
- [ ] Xbox, PlayStation and generic controllers, wired and Bluetooth
- [ ] Controller disconnect mid-match pauses the game
- [ ] Remapped controls save and load
- [ ] Motion inputs work facing left and right
- [ ] No infinite combos
- [ ] Timer-out and draw rules work
- [ ] Same inputs replayed give the same result (determinism)
- [ ] Stable 60 FPS during ultimates and effects

---

## 13. Open questions

- Names and designs for fighters 5 to 8
- Add assists / tag team after 1.0?
- Which characters come after the first four?
