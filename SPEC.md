# SPEC.md: Anime Fighting Game (working title: "Anime Clash")

## 1. Overview

A 2D, 1v1 fighting game in the style of Street Fighter / Dragon Ball FighterZ, featuring fighters based on popular anime series. Playable with keyboard or any controller (wired or Bluetooth).

- **Engine:** Godot 4.x (GDScript)
- **Platform:** PC (Windows first, Linux/macOS later)
- **Players:** 1 to 2 local (Player vs Player, Player vs CPU)
- **Target framerate:** fixed 60 FPS game logic

### 1.1 IP note

Characters from DBZ, Naruto, Black Clover, One Punch Man, JJK, One Piece, Bleach and JoJo are owned by their publishers. This project is a **non-commercial fan / learning project**. Rules:

- Never sell it, add ads, or monetize it.
- All sprites, sounds and music must be original or properly licensed. No ripped assets.
- Keep the code data-driven so characters can be swapped for original fighters later if the game is ever released publicly.

---

## 2. Scope

### 2.1 Version 1.0 (MVP)

- 2 playable characters (Goku, Naruto)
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
- CPU difficulty levels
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
- Device assignment screen: before character select, each player presses a button to claim a device (keyboard P1, keyboard P2, or a controller).
- Left stick deadzone: 0.3 (configurable).
- Remapping screen in Options. Save bindings to `user://controls.cfg`.

### 3.4 Input buffer and motions

- Store the last **15 frames** of input per player.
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

### 4.2 Movement

- Walk forward / back
- Jump (neutral, forward, back), fixed arc
- Crouch
- Dash forward / back (short burst, back dash has brief invincibility)
- Fighters always face each other (auto turn when crossing over, only on the ground)

### 4.3 Attacks

- **Light:** fast startup, chains into light, heavy or special
- **Heavy:** slower, more damage and knockback
- **Special:** character specific (projectiles, rush moves, etc.)
- **Ultimate:** cinematic super move, costs 100 meter
- **Throw:** forward + light + heavy at close range, cannot be blocked
- Standing, crouching and jumping versions of light and heavy

### 4.4 Defense

- Hold `block` to guard. Standing block stops high and mid attacks, crouching block stops low and mid.
- Overheads (jump-ins, some specials) must be blocked standing.
- Chip damage: specials and ultimates do 10% damage on block.
- Guard gauge (optional for 1.0): blocking too much leads to a guard break.

### 4.5 Combo system

- Cancel order: light > heavy > special > ultimate
- Damage scaling: each hit after the 3rd does 10% less, minimum 30%
- Combo counter shown on screen
- Hitstun decay to prevent infinite combos

### 4.6 Meter (energy)

- Range: 0 to 100
- Gain: +5 for landing a hit, +3 for getting hit, +2 for blocking
- Ultimate costs 100

### 4.7 Hit feel

- Hit-stop: freeze both fighters 4 to 8 frames on hit (heavier hit = longer)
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

Each character has a `moves.json`. Example:

```json
{
  "id": "goku_light_1",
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
  "cancel_into": ["light", "heavy", "special"],
  "hitboxes": [
    { "frame": 4, "x": 40, "y": -80, "w": 50, "h": 20 }
  ]
}
```

### 5.5 Character stats format

`stats.json` per character:

```json
{
  "id": "goku",
  "display_name": "Goku",
  "series": "Dragon Ball Z",
  "health": 1000,
  "walk_speed": 4.0,
  "dash_speed": 10.0,
  "jump_height": 18.0,
  "weight": 1.0,
  "unique_mechanic": "kaioken_boost"
}
```

### 5.6 Folder structure

```
/project
  project.godot
  /characters
    /_base           (base_fighter.gd, shared states)
    /goku
      goku.tscn
      goku.gd         (unique mechanic only)
      stats.json
      moves.json
      /sprites
      /sfx
    /naruto
  /stages
    /training_ground
  /systems
    input_manager.gd
    input_buffer.gd
    device_assignment.gd
    combat_manager.gd
    hitbox_system.gd
    camera_controller.gd
    match_manager.gd
    cpu_controller.gd
  /ui
    hud.tscn
    title_screen.tscn
    character_select.tscn
    controls_menu.tscn
    pause_menu.tscn
    results_screen.tscn
  /audio
    /music
    /sfx
  /tests
```

### 5.7 Adding a new character

Adding a fighter must only need:

1. New folder under `/characters`
2. `stats.json` + `moves.json`
3. Sprites and sounds
4. Optional script for the unique mechanic (extends `base_fighter.gd`)
5. Register in `characters/roster.json`

No changes to core systems.

---

## 6. Roster

| # | Series | Fighter | Archetype | Unique mechanic | Ultimate idea | Version |
|---|---|---|---|---|---|---|
| 1 | Dragon Ball Z | Goku | All-rounder | Kaioken: temporary speed and damage boost that drains health | Kamehameha | 1.0 |
| 2 | Naruto | Naruto | Rushdown | Shadow clone that mirrors one attack | Rasengan barrage | 1.0 |
| 3 | Black Clover | Asta | Heavy brawler | Anti-magic sword deletes projectiles | Black Divider | Later |
| 4 | Jujutsu Kaisen | Gojo | Zoner | Blue pulls, Red pushes, Infinity counter | Hollow Purple | Later |
| 5 | One Piece | Luffy | Long-range grappler | Stretch moves with long reach, Gear mode | Gear 5 rampage | Later |
| 6 | Bleach | Ichigo | Sword rushdown | Bankai mode: faster attacks | Getsuga Tensho | Later |
| 7 | JoJo | Jotaro | Stand user | Summon stand for extra attacks | Time stop rush | Later |
| 8 | One Punch Man | Saitama | Secret boss | Normal punches, one "Serious Punch" per match | Serious Punch | Later |

Balance note: Saitama is unlocked as a joke / boss character and is excluded from balance rules.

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

---

## 7. Stages

- Width: about 2.5 screens, solid walls at both ends
- Camera follows the midpoint of the fighters and zooms out slightly when they are far apart
- Background: 2 to 3 parallax layers
- 1.0 stage: "Training Ground" (simple, original design)

---

## 8. UI and screens

### 8.1 Flow

```
Title > Device Assignment > Mode Select (Versus / vs CPU / Training / Options)
      > Character Select > Stage Select > Match > Results > back to Character Select
```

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

---

## 9. CPU opponent

### 9.1 Basic AI (1.0)

- Reads distance to the player
- Far: walk forward or use a projectile
- Close: random light / heavy / throw, sometimes block
- Reaction delay: 12 to 20 frames (so it is beatable)

### 9.2 Later

- Easy / Normal / Hard difficulty (reaction time, block chance, combo length)
- Character specific behavior

---

## 10. Art and audio

- **Style:** pixel art, fighters about 128 to 160 px tall, scaled up with nearest-neighbor filtering
- **Tool:** Aseprite or LibreSprite, exported as sprite sheets
- **Animation budget:** about 150 to 250 frames per fighter
- **Placeholders:** colored rectangles until the engine is done
- **Audio:** original or royalty-free SFX (freesound.org, OpenGameArt). No anime soundtracks or voice clips.

---

## 11. Milestones

| Phase | Deliverable | Done when |
|---|---|---|
| 1. Prototype | Two box fighters | Both can walk, jump and punch; P1 on keyboard, P2 on controller |
| 2. Input | Input manager + buffer | QCF / QCB detected; hot-plug works; device assignment works |
| 3. Combat core | Hitboxes, damage, block, combos, meter | Box fighters can combo, block and use an ultimate |
| 4. First fighter | Goku fully animated | All moves from section 6.1 work with real sprites |
| 5. Playable match | 2 fighters, stage, HUD, menus | Full match from title to results, playable with any input device |
| 6. CPU | Basic AI | Can play a full match vs CPU |
| 7. Content | More fighters and stages | Each new fighter follows section 5.7 |
| 8. Extras | Training mode, difficulty, arcade | As listed in 2.2 |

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

- Final game title
- Keep anime characters, or switch to original fighters for a public release?
- Add assists / tag team after 1.0?
- Which characters come after the first two?
