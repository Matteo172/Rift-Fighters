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
| `punch` | Fast, low damage attack |
| `kick` | Slower, high damage attack |
| `dodge` | Quick step that is invincible at the start |
| `skill_1`, `skill_2` | Character skills |
| `awaken` | Awakening when the bar is full, then the third skill |
| `pause` | Pause menu |

There is no block button: hold away from the opponent to block.

### 3.2 Default bindings

| Action | Keyboard P1 | Keyboard P2 | Controller (Xbox / PlayStation) |
|---|---|---|---|
| Move | W A S D | Arrow keys | D-pad / Left stick |
| Block | Hold away | Hold away | Hold away |
| Punch | J | Numpad 1 | X / Square |
| Kick | K | Numpad 2 | A / Cross |
| Dodge | L | Numpad 3 | B / Circle |
| Skill 1 | U | Numpad 4 | Y / Triangle |
| Skill 2 | I | Numpad 5 | RB / R1 |
| Awaken / Skill 3 | O | Numpad 6 | RT / R2 |
| Pause | Esc | Numpad Enter | Start / Options |

### 3.3 Input requirements

- Any controller recognized by the OS must work (Xbox, PlayStation, Switch Pro, generic). Bluetooth and wired are treated the same.
- Use Godot's `Input` / `InputMap` with joypad device IDs per player.
- Hot-plug support: detect controller connect / disconnect at runtime. Pause the match if a player's controller disconnects.
- Device assignment screen: before character select, each player presses a button to claim a device (keyboard P1, keyboard P2, or a controller). One player can continue alone; Versus is then off.
- Left stick deadzone: 0.3 (configurable).
- Remapping screen in Options. Save bindings to `user://controls.cfg`. Files from before the punch / kick controls are ignored.
- Remapping to a used key swaps the two, so nothing is left unbound. All controllers share one layout. F1 to F12 are reserved.
- Menus use fixed keys that remapping cannot change: confirm is J, Space, Numpad 1, Enter or A / Cross; back is K, Esc, Numpad 2, Backspace or B / Circle.

### 3.4 Input buffer

- Store the last **15 frames** of input per player.
- A button press stays valid for **5 frames**, so slightly early inputs still come out.
- Directions are stored relative to facing side (forward / back), not left / right.
- Double tap forward / back is an alternative to the dodge button.
- There are no motion inputs. Every skill is one button.

---

## 4. Core mechanics

### 4.1 Match rules

- Best of 3 rounds.
- Round timer: 99 seconds. When time runs out, the player with more health % wins the round. If equal, draw (both get a round).
- Health and meter reset each round, except meter carries over at 50%. An awakening ends with the round and leaves the bar empty.
- A double K.O. is also a draw: both get a round. If that takes both players to 2 rounds, the match is a draw game.
- The timer stops during hit-stop and awakening freezes. Nothing can hit once a round is decided.

### 4.2 Movement

- Walk forward / back
- Jump (neutral, forward, back), fixed arc
- Crouch
- Dodge forward / back. Without a direction it steps back. The first frames are invincible (5 to 12, depending on the fighter), the rest is not
- Each fighter also moves in their own way: Riko dodges once in the air, Tavi jumps again in the air, Bram has a long heavy dodge, Vesper blinks and glides while `up` is held
- Fighters always face each other (auto turn when crossing over, only on the ground)

### 4.3 Attacks

- **Punch:** fast startup, chains into punch, kick or a skill
- **Kick:** slower, more damage and knockback
- **Skills 1 and 2:** one button each, one part of the bar each
- **Throw:** forward + punch + kick at close range, cannot be blocked
- Standing, crouching and jumping versions of punch and kick

### 4.4 Defense

- Hold away from the opponent to block. This walks backwards until an attack comes close (260 px, or 170 px for shots), then the fighter stands and guards. Standing block stops high and mid attacks, crouching block (down + away) stops low and mid.
- Jumping attacks must be blocked standing.
- Chip damage: skills do 10% damage on block.
- **Armor:** some moves take one hit without stopping. It does half damage and cannot K.O. Throws and third skills go through
- Guard gauge (optional for 1.0): blocking too much leads to a guard break.

### 4.5 Combo system

- Cancel order: punch > kick > skill 1 or 2 > skill 3
- Damage scaling: each hit after the 3rd does 10% less, minimum 30%
- Combo counter shown on screen
- Hitstun decay to prevent infinite combos: hits after the 3rd stun for 2 frames less each (minimum 4)
- A fighter hit in the air stays in hitstun until landing, then is knocked down

### 4.6 Meter and awakening

- The bar has 3 parts of 100 each
- Gain: +20 for landing a punch, +30 for a kick or throw, +10 for a skill, +12 for getting hit, +8 for blocking
- Skills 1 and 2 cost one part each. Without enough meter the bar blinks red
- With all 3 parts full, `awaken` starts the awakening. The start is invincible and freezes the fight for a moment
- It lasts 12 to 16 seconds, depending on the fighter. The bar runs out as a timer and cannot be filled meanwhile
- While awakened: more speed and damage, stronger versions of skills 1 and 2 at no cost, one extra per fighter, and the third skill once, on the same button
- At the end the bar is empty and has to be filled again

### 4.7 Hit feel

- Hit-stop: freeze both fighters 4 to 8 frames on hit (heavier hit = longer)
- Awakenings and third skills freeze both fighters for 36 frames while the name shows
- Screen shake on strong hits and third skills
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
Awaken, Victory, KO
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
  "input": "punch",
  "state": "standing",
  "startup": 4,
  "active": 3,
  "recovery": 8,
  "damage": 40,
  "hitstun": 14,
  "blockstun": 10,
  "pushback": 20,
  "meter_gain": 20,
  "guard": "mid",
  "hitstop": 4,
  "launch": 0,
  "shake": 0,
  "cancel_into": ["punch", "kick", "skill_1", "skill_2", "skill_3"],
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
| `state` | `standing`, `crouching`, `jumping`, `chain` (only reachable through another move's `chain`) or `follow_up` |
| `guard` | `mid`, `high` (block standing), `low` (block crouching) or `throw` (cannot be blocked) |
| `hitstop` | Frames both fighters freeze on contact |
| `launch` | Upward speed given to the defender. Above 0 it leads to a knockdown |
| `shake` | Screen shake strength in pixels (visual only) |
| `chain` | Optional. Move that `punch` cancels into |
| `awakened` | Optional. True for the version of a skill that replaces the normal one while awakened |
| `follow_up` | Optional. Move that starts by itself after a clean hit |
| `advance` | Optional. `from`, `to` and `speed`: moves the fighter forward during those frames |
| `invincible` | Optional. Number of invincible frames at the start |
| `projectile` | Optional. `frame` it appears, `x`, `y`, `w`, `h`, `speed` and `lifetime`. One per fighter at a time. With `rise` and `gravity` it flies in an arc and ends on the floor. `volley` and `every` send several shots, `speed_step` makes each one faster, `hits` and `hit_every` pierce, `homing` steers towards the opponent |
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
  "awakening": { "frames": 840, "speed_percent": 125, "damage_percent": 115, "perk": "Speed and power surge" }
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
      riko.gd         (passive and awakening extras only)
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
4. Optional script for the passive and awakening extras (extends `base_fighter.gd`)
5. Register in `characters/roster.json`

No changes to core systems.

---

## 6. Roster

Names and ideas for the later fighters are drafts.

| # | Fighter | Concept | Archetype | Awakening | Third skill | Version |
|---|---|---|---|---|---|---|
| 1 | Riko Vane | Storm courier whose gauntlets store lightning | All-rounder | Overdrive: a surge of speed. Passive: Static Charge | Express Thunder: lightning strikes forward | 1.0 |
| 2 | Tavi Cross | Street dancer who never stops moving | Rushdown | Encore: an afterimage that repeats her next ground attack. Passive: Tempo | Last Song: a wall of sound covers the floor ahead | 1.0 |
| 3 | Bram Holt | Brawler with one arm of living stone | Heavy brawler | Living Stone: every attack has armor. Passive: Stone Guard | Bedrock: rock spikes run along the ground | 1.0 |
| 4 | Vesper Lorne | Lamplighter who throws lanterns | Zoner | Long Dusk: wisps hunt and lanterns relight themselves. Passive: Lamplighter | Lights Out: pillars of light close in from far away | 1.0 |
| 5 | Marlo | Dockyard crane operator with cable hooks | Long-range grappler | Hooks anchor to walls for long-reach throws | Dead Lift | Later |
| 6 | Sable | Fencing champion with a glass sword | Sword rushdown | Sharpen: faster attacks, weaker guard | Shatterpoint | Later |
| 7 | Otto | Clockmaker with a wind-up automaton | Puppet fighter | Automaton attacks on its own until it winds down | Overwound | Later |
| 8 | Gran Tilda | Retired champion who runs the snack stand | Secret boss | One perfect counter per match | Closing Time | Later |

Balance note: Gran Tilda is unlocked as a joke / boss character and is excluded from balance rules.

### 6.1 Per-character kit template

Each fighter needs:

- Standing punch x2 (chain), standing kick
- Crouching punch, crouching kick (low / sweep)
- Jumping punch, jumping kick (overhead)
- Throw
- 2 skills, each with a stronger awakened version
- 1 awakening with an extra of its own
- 1 third skill
- 1 passive
- Animations: idle, walk fwd/back, crouch, jump, dash, block (stand/crouch), hitstun, knockdown, get up, intro, victory, KO

### 6.2 Riko

| Move | Input | Notes |
|---|---|---|
| Volt Parcel | skill 1 | Ball of lightning, can be jumped over |
| Stormline Rush | skill 2 | Rushing punch, knocks down |
| Overdrive | awaken | 14 seconds, +25% speed and +15% damage |
| Storm Delivery | skill 1, awakened | Three larger, faster shots |
| Thunderline | skill 2, awakened | Longer rush. A clean hit continues into Skyhook, a launching uppercut |
| Express Thunder | skill 3 | Lightning strikes that move forward |
| Static Charge | passive | Three blocked hits charge her. The next kick or skill does 50% more damage |
| Air dash | `dodge` in the air | Once per jump |

### 6.3 Tavi

| Move | Input | Notes |
|---|---|---|
| High Note | skill 1 | Fast shot at head height, can be ducked |
| Cartwheel | skill 2 | Cartwheel kick that moves forward, knocks down |
| Encore | awaken | 12 seconds, +20% speed and +10% damage. An afterimage repeats her next ground attack for 35% damage, and a new one appears soon after |
| Power Chord | skill 1, awakened | Slow, large wave that hits three times |
| Grand Cartwheel | skill 2, awakened | Faster. A clean hit continues into Bass Drop, a column of sound |
| Last Song | skill 3 | Wall of equalizer bars along the floor |
| Tempo | passive | A ring pulses at her feet every 32 frames. Attacks started while it is gold recover 4 frames faster |
| Double jump | `up` in the air | Once per jump |
| Triple chain | `punch` x3 | The only fighter with three. Pirouette moves forward, Floor Spin hits both sides, Somersault stays out long |

### 6.4 Bram

Slow, with the most health and damage. His throw, Stone Grip, does the most damage of all.

| Move | Input | Notes |
|---|---|---|
| Boulder Toss | skill 1 | Thrown in an arc. Flies over close opponents |
| Quarry Charge | skill 2 | Long shoulder charge with armor, knocks down |
| Living Stone | awaken | 16 seconds, +10% speed and +20% damage. Every attack takes one hit without stopping |
| Avalanche | skill 1, awakened | Three boulders that land at different distances |
| Quarry Breaker | skill 2, awakened | Faster. A clean hit continues into Quake, rocks around him |
| Bedrock | skill 3 | Rock spikes that travel along the ground |
| Stone Guard | passive | Quarry Boot (standing kick) and Quarry Charge have armor |

### 6.5 Vesper

Long reach and ranged attacks, low damage up close.

| Move | Input | Notes |
|---|---|---|
| Wisp | skill 1 | Fast straight shot |
| Lantern | skill 2 | Plants a lamp post. Again: it bursts for 110, free. Once more: it lights again for one part. 40 frames between uses. Enemy attacks break it |
| Long Dusk | awaken | 14 seconds, +10% speed and +15% damage |
| Soul Wisps | skill 1, awakened | Three wisps that hunt the opponent and turn around |
| Great Lantern | skill 2, awakened | Larger burst for 140, and the lantern relights itself |
| Lights Out | skill 3 | Pillars of light that start far away and close in |
| Blink, glide | `dodge`, hold `up` in the air | Short, very fast dodge and a slow fall |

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
- Meter bars in three parts (bottom), with the awakening time and the button for the next step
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
- Close: random punch / kick / throw, sometimes block
- Reaction delay: 12 to 20 frames on Normal (so it is beatable)
- `cpu_controller.gd` presses the same virtual buttons as a player, so it follows all the same rules
- It answers each attack, jump and shot at most once, by chance (65% to block an attack on Normal)
- Pokes from kick range, does short combos, throws opponents who block, uses skills it has meter for, or saves up for its awakening
- Attack ranges come from `moves.json`, so new fighters work without extra code. `wants_setup()` in a fighter's script says when a skill that sets something up is worth using
- Choices come from a seeded generator with a new seed every match. A replay must save the seed

### 9.2 Difficulty

| | Easy | Normal | Hard |
|---|---|---|---|
| Reaction (frames) | 20 to 30 | 12 to 20 | 9 to 14 |
| Pause after attacks (frames) | 16 to 40 | 4 to 18 | 1 to 7 |
| Blocks an attack it sees | 25% | 65% | 90% |
| Adds each next combo hit | 25% | 70% | 92% |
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
- **Crouching and jumping attacks:** the models have no renders for these or for kicks, so `tools/build_model_poses.gd` joins each model's punches to its crouching or jumping legs, and `tools/build_kick_poses.gd` turns a leg from the lunge frame at the hip. Replace them when real renders exist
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
| 2. Input | Input manager + buffer | Buffer and double taps; hot-plug works; device assignment works |
| 3. Combat core | Hitboxes, damage, block, combos, meter | Box fighters can combo, block and use skills |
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
- [ ] Holding away blocks facing left and right
- [ ] No infinite combos
- [ ] Timer-out and draw rules work
- [ ] Same inputs replayed give the same result (determinism)
- [ ] Stable 60 FPS during awakenings and effects

---

## 13. Open questions

- Names and designs for fighters 5 to 8
- Add assists / tag team after 1.0?
- Which characters come after the first four?
