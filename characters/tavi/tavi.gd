extends BaseFighter
## Tavi's unique mechanic: Encore (block + special).
## Leaves an afterimage that repeats her next ground attack from where it stands.

## Her passive is Tempo: a beat pulses at her feet, and attacks started on the
## beat recover faster.

## Frames between beats, and how far off a press may be.
const BEAT: int = 32
const BEAT_WINDOW: int = 4

var decoy: Encore = null
var beat_frame: int = 0
## True while the current attack was started on the beat.
var on_beat: bool = false


func reset(start: Vector2, start_facing: int) -> void:
	super(start, start_facing)
	beat_frame = 0
	on_beat = false


func is_beat() -> bool:
	var frame: int = beat_frame % BEAT
	return frame <= BEAT_WINDOW or frame >= BEAT - BEAT_WINDOW


func _begin(move: Dictionary, percent: int = -1) -> void:
	on_beat = is_beat() and move.get("input", "") in ["light", "heavy", "special"]
	if on_beat:
		move = move.duplicate()
		move["recovery"] = maxi(2, int(move["recovery"]) - int(stats["tempo_frames"]))
	super(move, percent)


func has_decoy() -> bool:
	return is_instance_valid(decoy) and not decoy.removed


func _try_unique() -> bool:
	if has_decoy() or not InputManager.is_pressed(player, &"block"):
		return false
	if not InputManager.take_press(player, &"special"):
		return false
	_begin(_find_move("unique"))
	return true


func wants_unique(foe_x: float) -> bool:
	return absf(foe_x - position.x) > 330.0 and not has_decoy()


func _tick_unique() -> void:
	beat_frame += 1
	if state != State.ATTACK:
		return
	if current_move["input"] == "unique":
		if state_frame == int(current_move["startup"]):
			decoy = Encore.new()
			decoy.setup_decoy(self, stats["encore"])
			helper_spawned.emit(decoy)
	# Wait until a light or heavy can no longer turn into a throw.
	elif state_frame == THROW_LENIENCY + 1 and has_decoy():
		decoy.copy(current_move)


func _draw() -> void:
	# The ring grows until the beat. It is gold while a press counts.
	var progress: float = float(beat_frame % BEAT) / BEAT
	var color: Color = Color(1.0, 0.82, 0.3, 0.9) if is_beat() else Color(accent_color, 0.35)
	var ring: PackedVector2Array = []
	for i: int in 25:
		var angle: float = TAU * i / 24.0
		ring.append(Vector2(cos(angle) * 52.0, sin(angle) * 9.0) * (0.35 + 0.65 * progress))
	draw_polyline(ring, color, 3.0)
	if state == State.ATTACK and on_beat and state_frame < 10:
		art.draw_glow(self, Color(3.0, 2.2, 0.6, 0.4), 5.0)
	super()
