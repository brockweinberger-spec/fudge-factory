extends ColorRect

signal state_changed(wild_rat: Control, old_state: int, new_state: int)
signal assigned_fudge_changed(wild_rat: Control, fudge: Control)

const WILD_RAT_SPRITE_DIR: String = "res://assets/trad_animals_and_wild_rats"
const WILD_RAT_SPRITE_EXTENSIONS: PackedStringArray = ["png", "webp", "jpg", "jpeg"]
const MOUTH_ANCHOR_DEBUG_ENABLED: bool = false
const MOUTH_ANCHOR_DEBUG_SIZE_PX: float = 6.0
const MOUTH_ANCHOR_DEBUG_COLOR: Color = Color(1.0, 0.2, 0.2, 0.95)

# WildRat owns only its local actor state:
# - current state enum
# - currently assigned fudge reference
# - current route waypoints
# - quit/eat/wander timers, pause timer, and local movement targets
# Main owns the world-level registries, assignment rules, spawning, pursuit
# decisions, eating resolution, and exit orchestration.

enum WildRatState {
	IDLE,
	ENTERING,
	WANDERING,
	PURSUING,
	EATING,
	EXITING,
}

@export var mouth_anchor_left_px: Vector2 = Vector2(7.0, 23.0)

@onready var body_sprite: TextureRect = get_node_or_null("BodySprite") as TextureRect
@onready var state_label: Label = $StateLabel

var _state: int = WildRatState.IDLE
var _assigned_fudge: Control = null
var _route_waypoints: Array[Vector2] = []
var _entry_side: String = ""
var _exit_side: String = ""
var _quit_elapsed_seconds: float = 0.0
var _eat_elapsed_seconds: float = 0.0
var _wander_target_global: Vector2 = Vector2.ZERO
var _wander_retarget_remaining_seconds: float = 0.0
var _wander_pause_remaining_seconds: float = 0.0
var _is_facing_left: bool = true
var _mouth_anchor_debug_rect: ColorRect = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_mouth_anchor_debug_marker()
	_apply_visual_sprite()
	_update_state_label()

func is_feeding_active() -> bool:
	# Active feeding objects should not be treated like passive bounceable items
	# by Main's feeding-area overlap / bounce logic.
	return true

func set_state(new_state: int) -> void:
	if new_state == _state:
		return
	var old_state: int = _state
	_state = new_state
	_update_state_label()
	state_changed.emit(self, old_state, _state)

func get_state() -> int:
	return _state

func get_state_name() -> String:
	return wild_rat_state_to_string(_state)

static func wild_rat_state_to_string(state: int) -> String:
	match state:
		WildRatState.IDLE:
			return "IDLE"
		WildRatState.ENTERING:
			return "ENTER"
		WildRatState.WANDERING:
			return "WANDER"
		WildRatState.PURSUING:
			return "PURSUE"
		WildRatState.EATING:
			return "EAT"
		WildRatState.EXITING:
			return "EXIT"
		_:
			return "UNKNOWN"

func assign_fudge(fudge: Control) -> void:
	if _assigned_fudge == fudge:
		return
	_assigned_fudge = fudge
	assigned_fudge_changed.emit(self, _assigned_fudge)

func clear_assigned_fudge() -> void:
	assign_fudge(null)

func get_assigned_fudge() -> Control:
	return _assigned_fudge

func has_assigned_fudge() -> bool:
	return _assigned_fudge != null and is_instance_valid(_assigned_fudge)

func set_entry_side(side: String) -> void:
	_entry_side = side

func get_entry_side() -> String:
	return _entry_side

func set_exit_side(side: String) -> void:
	_exit_side = side

func get_exit_side() -> String:
	return _exit_side

func set_route_waypoints(waypoints: Array) -> void:
	var typed_waypoints: Array[Vector2] = []
	for waypoint in waypoints:
		if waypoint is Vector2:
			typed_waypoints.append(waypoint)
	_route_waypoints = typed_waypoints

func get_route_waypoints() -> Array[Vector2]:
	return _route_waypoints.duplicate()

func clear_route_waypoints() -> void:
	_route_waypoints.clear()

func has_route_waypoints() -> bool:
	return not _route_waypoints.is_empty()

func peek_route_waypoint() -> Vector2:
	if _route_waypoints.is_empty():
		return global_position
	return _route_waypoints[0]

func pop_route_waypoint() -> void:
	if _route_waypoints.is_empty():
		return
	_route_waypoints.remove_at(0)

func set_wander_target_global(target_global: Vector2) -> void:
	_wander_target_global = target_global

func get_wander_target_global() -> Vector2:
	return _wander_target_global

func set_wander_retarget_remaining_seconds(seconds: float) -> void:
	_wander_retarget_remaining_seconds = maxf(0.0, seconds)

func add_wander_retarget_remaining_seconds(delta: float) -> void:
	_wander_retarget_remaining_seconds = maxf(0.0, _wander_retarget_remaining_seconds + delta)

func get_wander_retarget_remaining_seconds() -> float:
	return _wander_retarget_remaining_seconds

func set_wander_pause_remaining_seconds(seconds: float) -> void:
	_wander_pause_remaining_seconds = maxf(0.0, seconds)

func add_wander_pause_remaining_seconds(delta: float) -> void:
	_wander_pause_remaining_seconds = maxf(0.0, _wander_pause_remaining_seconds + delta)

func get_wander_pause_remaining_seconds() -> float:
	return _wander_pause_remaining_seconds

func reset_quit_elapsed_seconds() -> void:
	_quit_elapsed_seconds = 0.0

func add_quit_elapsed_seconds(delta: float) -> void:
	_quit_elapsed_seconds += maxf(0.0, delta)

func get_quit_elapsed_seconds() -> float:
	return _quit_elapsed_seconds

func reset_eat_elapsed_seconds() -> void:
	_eat_elapsed_seconds = 0.0

func add_eat_elapsed_seconds(delta: float) -> void:
	_eat_elapsed_seconds += maxf(0.0, delta)

func get_eat_elapsed_seconds() -> float:
	return _eat_elapsed_seconds

func update_facing_from_motion(motion: Vector2) -> void:
	# Keeps wild-rat sprite orientation consistent with the shared actor movement
	# helpers so textured rats face the direction they are actively traveling.
	if absf(motion.x) <= 0.001:
		return
	var should_face_left: bool = motion.x < 0.0
	if _is_facing_left == should_face_left:
		return
	_is_facing_left = should_face_left
	_apply_visual_facing()

func is_facing_left() -> bool:
	return _is_facing_left

func set_facing_left(face_left: bool) -> void:
	# Main sometimes needs to snap wild-rat facing for mouth-anchor checks even
	# when the route delta is zero and motion-based facing does not run.
	if _is_facing_left == face_left:
		return
	_is_facing_left = face_left
	_apply_visual_facing()

func get_mouth_anchor_local_for_facing(face_left: bool) -> Vector2:
	# Wild-rat art is authored facing left, so the mouth anchor mirrors across
	# the runtime-sized scene rect when the rat turns right.
	if face_left:
		return mouth_anchor_left_px
	return Vector2(size.x - mouth_anchor_left_px.x, mouth_anchor_left_px.y)

func get_mouth_anchor_global_for_facing(face_left: bool) -> Vector2:
	return global_position + get_mouth_anchor_local_for_facing(face_left)

func get_mouth_anchor_global() -> Vector2:
	return get_mouth_anchor_global_for_facing(_is_facing_left)

func should_pause_quit_timer() -> bool:
	# Per spec: pursuing/eating pause the quit timer rather than resetting it.
	return _state == WildRatState.PURSUING or _state == WildRatState.EATING

func _apply_visual_sprite() -> void:
	# Wild rats share one scene, so art is discovered from the asset folder
	# instead of hardcoding importer-generated texture resource ids here.
	if body_sprite == null or not is_instance_valid(body_sprite):
		return
	var sprite_texture: Texture2D = _get_wild_rat_texture()
	body_sprite.texture = sprite_texture
	_apply_visual_facing()
	_update_mouth_anchor_debug_marker()
	color = Color(0.5019608, 0.5019608, 0.5019608, 1.0 if sprite_texture == null else 0.0)

func _apply_visual_facing() -> void:
	if body_sprite != null and is_instance_valid(body_sprite):
		# Current wild-rat art faces left by default, so only rightward travel flips.
		body_sprite.flip_h = not _is_facing_left
	_update_mouth_anchor_debug_marker()

func _get_wild_rat_texture() -> Texture2D:
	var dir := DirAccess.open(WILD_RAT_SPRITE_DIR)
	if dir == null:
		return null

	var files: PackedStringArray = dir.get_files()
	files.sort()
	for file_name in files:
		var extension: String = file_name.get_extension().to_lower()
		if not WILD_RAT_SPRITE_EXTENSIONS.has(extension):
			continue
		var base_name: String = file_name.get_basename().to_lower()
		if not base_name.contains("wild"):
			continue
		return load("%s/%s" % [WILD_RAT_SPRITE_DIR, file_name]) as Texture2D
	return null

func _ensure_mouth_anchor_debug_marker() -> void:
	# Creates the optional mouth-anchor overlay marker used for in-game tuning
	# when the local debug toggle is enabled.
	if not MOUTH_ANCHOR_DEBUG_ENABLED:
		if _mouth_anchor_debug_rect != null and is_instance_valid(_mouth_anchor_debug_rect):
			_mouth_anchor_debug_rect.visible = false
		return
	if _mouth_anchor_debug_rect != null and is_instance_valid(_mouth_anchor_debug_rect):
		_mouth_anchor_debug_rect.visible = true
		return
	_mouth_anchor_debug_rect = ColorRect.new()
	_mouth_anchor_debug_rect.name = "MouthAnchorDebug"
	_mouth_anchor_debug_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mouth_anchor_debug_rect.color = MOUTH_ANCHOR_DEBUG_COLOR
	_mouth_anchor_debug_rect.size = Vector2.ONE * MOUTH_ANCHOR_DEBUG_SIZE_PX
	_mouth_anchor_debug_rect.z_index = 50
	add_child(_mouth_anchor_debug_rect)
	_update_mouth_anchor_debug_marker()

func _update_mouth_anchor_debug_marker() -> void:
	if not MOUTH_ANCHOR_DEBUG_ENABLED:
		if _mouth_anchor_debug_rect != null and is_instance_valid(_mouth_anchor_debug_rect):
			_mouth_anchor_debug_rect.visible = false
		return
	if _mouth_anchor_debug_rect == null or not is_instance_valid(_mouth_anchor_debug_rect):
		return
	_mouth_anchor_debug_rect.visible = true
	var marker_half: Vector2 = _mouth_anchor_debug_rect.size * 0.5
	_mouth_anchor_debug_rect.position = get_mouth_anchor_local_for_facing(_is_facing_left) - marker_half

func _update_state_label() -> void:
	if state_label == null or not is_instance_valid(state_label):
		return
	state_label.text = "WILD RAT\n%s" % wild_rat_state_to_string(_state)
