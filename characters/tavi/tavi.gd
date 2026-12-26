extends BaseFighter
## Tavi's passive is Tempo: a beat pulses at her feet, and attacks started on the
## beat recover faster.
## Awakened (Encore), an afterimage repeats her next ground attack from where it
## stands. A new one appears a moment after the last is used up.

## Frames between beats, and how far off a press may be.
const BEAT: int = 32
const BEAT_WINDOW: int = 4

var decoy: Encore = null
var beat_frame: int = 0
## Frames until the next afterimage while awakened.
var _encore_wait: int = 0
## True while the current attack was started on the beat.
var on_beat: bool = false


func reset(start: Vector2, start_facing: int) -> void:
	super(start, start_facing)
	beat_frame = 0
	on_beat = false


func is_beat() -> bool:
	var frame: int = beat_frame % BEAT
	return frame <= BEAT_WINDOW or frame >= BEAT - BEAT_WINDOW


func _begin(move: Dictionary) -> void:
	on_beat = is_beat() and move.get("input", "") in ["punch", "kick", "skill_1", "skill_2"]
	if on_beat:
		move = move.duplicate()
		move["recovery"] = maxi(2, int(move["recovery"]) - int(stats["tempo_frames"]))
	super(move)


func has_decoy() -> bool:
	return is_instance_valid(decoy) and not decoy.removed


func _start_awakening() -> void:
	super()
	_encore_wait = 0


func _tick_unique() -> void:
	beat_frame += 1
	if is_awakened() and not has_decoy():
		_encore_wait -= 1
		if _encore_wait <= 0 and not airborne and state in ACTIONABLE:
			_encore_wait = int(stats["encore"]["returns_after"])
			decoy = Encore.new()
			decoy.setup_decoy(self, stats["encore"])
			helper_spawned.emit(decoy)
	# Wait until a punch or kick can no longer turn into a throw.
	if state == State.ATTACK and state_frame == THROW_LENIENCY + 1 and has_decoy():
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
