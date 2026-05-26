extends ColorRect

signal state_changed(minion_rat: Control, old_state: int, new_state: int)
signal assigned_fudge_changed(minion_rat: Control, fudge: Control)

const SPRITE_SUBTYPE_STANDARD: String = "standard"
const SPRITE_SUBTYPE_MUTANT: String = "mutant"
const SPRITE_SUBTYPE_KING: String = "king"
const MINION_RAT_SPRITE_DIR: String = "res://assets/minion_rats"
const MINION_RAT_SPRITE_EXTENSIONS: PackedStringArray = ["png", "webp", "jpg", "jpeg"]
const MOUTH_ANCHOR_DEBUG_ENABLED: bool = false
const MOUTH_ANCHOR_DEBUG_SIZE_PX: float = 6.0
const MOUTH_ANCHOR_DEBUG_COLOR: Color = Color(1.0, 0.2, 0.2, 0.95)

# Dormant legacy minion actor retained for the later bone-servant conversion.
# The old fudge jobs are disconnected, but the local movement/state shell is
# still useful reference material for future resource pickup automation.
#
# MinionRat owns only its local actor state:
# - current state enum
# - currently assigned legacy target reference
# - current route waypoints
# - quit/eat/wander timers, pause timer, and local movement targets
# Main owns the world-level registries, assignment rules, spawning,
# pursuit decisions, transport decisions, eating resolution, and cleanup.
#
# This script has not yet been ported to the prey/creature/crop loop. Keep
# behavior changes small until the dedicated bone-servant pass removes the old
# fudge-specific branches and keeps the resource-pickup pieces.

enum MinionRatState {
	IDLE,
	ENTERING,
	WANDERING,
	PURSUING,
	EATING,
	EXITING,
}

@export var standard_mouth_anchor_left_px: Vector2 = Vector2(7.0, 22.0)
@export var mutant_mouth_anchor_left_px: Vector2 = Vector2(6.0, 29.0)
@export var king_mouth_anchor_left_px: Vector2 = Vector2(11.0, 71.0)

@onready var body_sprite: TextureRect = $BodySprite
@onready var state_label: Label = $StateLabel

var _state: int = MinionRatState.IDLE
var _assigned_fudge: Control = null
var _route_waypoints: Array[Vector2] = []
var _entry_side: String = ""
var _exit_side: String = ""
var _quit_elapsed_seconds: float = 0.0
var _eat_elapsed_seconds: float = 0.0
var _wander_target_global: Vector2 = Vector2.ZERO
var _wander_retarget_remaining_seconds: float = 0.0
var _wander_pause_remaining_seconds: float = 0.0
var _job_display_name: String = ""
var _display_title: String = "MINION RAT"
var _visual_subtype_id: String = SPRITE_SUBTYPE_STANDARD
var _is_facing_left: bool = true
var _mouth_anchor_debug_rect: ColorRect = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_mouth_anchor_debug_marker()
	_apply_visual_subtype()
	_update_state_label()

func is_feeding_active() -> bool:
	# Active actors should not be treated like passive bounceable collectibles by
	# Main's shared loose-object overlap / avoidance logic.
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
	# Job display is intentionally separate from locomotion state.
	# Main owns the world-level job assignment and can optionally provide a
	# short display label such as TRANSPORT / PICKUP / EAT.
	#
	# We only let that override the visible label while the rat is in the
	# active "working" states where the job meaning matters most. Wander/enter/
	# exit remain locomotion-driven labels for readability.
	if _job_display_name != "" and (
		_state == MinionRatState.PURSUING
		or _state == MinionRatState.EATING
	):
		return _job_display_name
	return minion_rat_state_to_string(_state)

static func minion_rat_state_to_string(state: int) -> String:
	match state:
		MinionRatState.IDLE:
			return "IDLE"
		MinionRatState.ENTERING:
			return "ENTER"
		MinionRatState.WANDERING:
			return "WANDER"
		MinionRatState.PURSUING:
			return "PURSUE"
		MinionRatState.EATING:
			return "EAT"
		MinionRatState.EXITING:
			return "EXIT"
		_:
			return "UNKNOWN"

func set_job_display_name(job_display_name: String) -> void:
	var normalized_name: String = job_display_name.strip_edges().to_upper()
	if _job_display_name == normalized_name:
		return
	_job_display_name = normalized_name
	_update_state_label()

func set_display_title(display_title: String) -> void:
	# Main owns subtype identity, but the scene owns how that identity is shown
	# on the local debug label.
	var normalized_title: String = display_title.strip_edges().to_upper()
	if normalized_title == "":
		normalized_title = "MINION RAT"
	if _display_title == normalized_title:
		return
	_display_title = normalized_title
	_update_state_label()

func set_visual_subtype(subtype_id: String) -> void:
	# Keeps the visible sprite in sync with Main's shared subtype/runtime sizing
	# decisions without requiring separate minion scene variants.
	var normalized_subtype: String = _normalize_visual_subtype_id(subtype_id)
	if _visual_subtype_id == normalized_subtype:
		return
	_visual_subtype_id = normalized_subtype
	_apply_visual_subtype()

func update_facing_from_motion(motion: Vector2) -> void:
	# Keeps the rat sprite looking in its current travel direction while
	# preserving the last meaningful horizontal facing during vertical/idling.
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
	# Main sometimes needs to snap the facing immediately for mouth-anchor
	# interactions even when the route delta is zero and motion-based facing
	# updates would not fire.
	if _is_facing_left == face_left:
		return
	_is_facing_left = face_left
	_apply_visual_facing()

func get_mouth_anchor_local_for_facing(face_left: bool) -> Vector2:
	# Mouth anchors are authored for left-facing art and mirrored for right-facing
	# movement so eat/carry interactions stay attached to the visible snout.
	var mouth_anchor: Vector2 = _get_mouth_anchor_left_for_current_subtype()
	if face_left:
		return mouth_anchor
	return Vector2(size.x - mouth_anchor.x, mouth_anchor.y)

func get_mouth_anchor_global_for_facing(face_left: bool) -> Vector2:
	return global_position + get_mouth_anchor_local_for_facing(face_left)

func get_mouth_anchor_global() -> Vector2:
	return get_mouth_anchor_global_for_facing(_is_facing_left)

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

func should_pause_quit_timer() -> bool:
	# Legacy timeout seam kept for dormant minion orchestration, even though
	# wild-rat quit/discharge runtime is disconnected from the live game.
	#
	# Keeping this local shape intact leaves one obvious place for the future
	# bone-servant pass to decide whether workers pause timeout behavior.
	return _state == MinionRatState.PURSUING or _state == MinionRatState.EATING

func _normalize_visual_subtype_id(subtype_id: String) -> String:
	match String(subtype_id).strip_edges().to_lower():
		SPRITE_SUBTYPE_MUTANT, SPRITE_SUBTYPE_KING:
			return String(subtype_id).strip_edges().to_lower()
		_:
			return SPRITE_SUBTYPE_STANDARD

func _apply_visual_subtype() -> void:
	# The sprite stretches to the rat node's existing runtime size, so visual
	# swaps never bypass Main's subtype size math.
	if body_sprite == null or not is_instance_valid(body_sprite):
		return
	var sprite_texture: Texture2D = _get_texture_for_visual_subtype(_visual_subtype_id)
	body_sprite.texture = sprite_texture
	_apply_visual_facing()
	_update_mouth_anchor_debug_marker()
	color = Color(0.5019608, 0.5019608, 0.5019608, 1.0 if sprite_texture == null else 0.0)

func _apply_visual_facing() -> void:
	if body_sprite != null and is_instance_valid(body_sprite):
		# Current rat art faces left by default, so only rightward travel needs a flip.
		body_sprite.flip_h = not _is_facing_left
	_update_mouth_anchor_debug_marker()

func _get_texture_for_visual_subtype(subtype_id: String) -> Texture2D:
	var sprite_paths: Dictionary = _get_minion_rat_sprite_paths_by_subtype()
	var texture_path: String = String(
		sprite_paths.get(_normalize_visual_subtype_id(subtype_id), "")
	).strip_edges()
	if texture_path == "":
		return null
	return load(texture_path) as Texture2D

func _get_mouth_anchor_left_for_current_subtype() -> Vector2:
	# Each subtype keeps its own authored mouth point because the shared scene is
	# resized at runtime and the art proportions differ across standard/MRM/MRK.
	match _visual_subtype_id:
		SPRITE_SUBTYPE_MUTANT:
			return mutant_mouth_anchor_left_px
		SPRITE_SUBTYPE_KING:
			return king_mouth_anchor_left_px
		_:
			return standard_mouth_anchor_left_px

func _get_minion_rat_sprite_paths_by_subtype() -> Dictionary:
	# Auto-discovers minion sprite files so art can be swapped in the asset
	# folder without hardcoding importer-generated filenames here.
	var sprite_paths: Dictionary = {
		SPRITE_SUBTYPE_STANDARD: "",
		SPRITE_SUBTYPE_MUTANT: "",
		SPRITE_SUBTYPE_KING: "",
	}
	var dir := DirAccess.open(MINION_RAT_SPRITE_DIR)
	if dir == null:
		return sprite_paths

	var files: PackedStringArray = dir.get_files()
	files.sort()
	for file_name in files:
		var extension: String = file_name.get_extension().to_lower()
		if not MINION_RAT_SPRITE_EXTENSIONS.has(extension):
			continue
		var base_name: String = file_name.get_basename().to_lower()
		var file_path: String = "%s/%s" % [MINION_RAT_SPRITE_DIR, file_name]
		if base_name.contains(SPRITE_SUBTYPE_KING):
			sprite_paths[SPRITE_SUBTYPE_KING] = file_path
		elif base_name.contains(SPRITE_SUBTYPE_MUTANT):
			sprite_paths[SPRITE_SUBTYPE_MUTANT] = file_path
		elif base_name.contains(SPRITE_SUBTYPE_STANDARD) or sprite_paths[SPRITE_SUBTYPE_STANDARD] == "":
			sprite_paths[SPRITE_SUBTYPE_STANDARD] = file_path
	return sprite_paths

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
	state_label.text = "%s\n%s" % [_display_title, get_state_name()]
