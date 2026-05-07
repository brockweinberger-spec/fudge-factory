extends Node

# Reusable hover-bounce helper for Control-based UI.
# Attach one helper per target control, then call setup_for_control(...).
#
# Behavior:
# - mouse enter: scale to overshoot, settle to hover scale, and pick a fresh
#   random authored tilt
# - mouse exit: scale to undershoot, then settle back to base scale / 0 tilt
# - keeps pivot centered so the control grows/shrinks/rotates around itself
# - optional z-index bump while hovered
# - pauses any active non-mouseover breadcrumb jiggle while hovered so hover
#   scale + tilt can play in full, then resumes surviving jiggles after exit
#
# This is intentionally isolated so the same bounce language can be reused
# across buttons and other UI controls throughout the project.

const DEFAULT_TWEEN_TO_OVERSHOOT_SECONDS: float = 0.075
const DEFAULT_TWEEN_TO_SETTLE_SECONDS: float = 0.090
const DEFAULT_HOVER_Z_INDEX: int = 50

var _target: Control = null
var _hover_tween: Tween = null
var _rotation_tween: Tween = null
var _is_hovering: bool = false
# When false, the helper ignores mouse_entered / mouse_exited and forces the
# target back to its base scale. Used by UI elements that should only bounce
# while they are "active/clickable" (e.g. the satiety bar when a tier reward
# is ready to claim).
var _enabled: bool = true

var _base_scale: Vector2 = Vector2.ONE
var _hover_scale: Vector2 = Vector2.ONE
var _hover_overshoot_scale: Vector2 = Vector2.ONE
var _leave_undershoot_scale: Vector2 = Vector2.ONE

var _tween_to_overshoot_seconds: float = DEFAULT_TWEEN_TO_OVERSHOOT_SECONDS
var _tween_to_settle_seconds: float = DEFAULT_TWEEN_TO_SETTLE_SECONDS
var _hover_z_index: int = DEFAULT_HOVER_Z_INDEX
var _base_z_index: int = 0
var _tilt_profile: StringName = GameState.HOVER_BOUNCE_TILT_PROFILE_DEFAULT

func setup_for_control(
	target: Control,
	base_scale: Vector2,
	hover_scale: Vector2,
	hover_overshoot_scale: Vector2,
	leave_undershoot_scale: Vector2,
	tween_to_overshoot_seconds: float = DEFAULT_TWEEN_TO_OVERSHOOT_SECONDS,
	tween_to_settle_seconds: float = DEFAULT_TWEEN_TO_SETTLE_SECONDS,
	hover_z_index: int = DEFAULT_HOVER_Z_INDEX,
	tilt_profile: StringName = GameState.HOVER_BOUNCE_TILT_PROFILE_DEFAULT
) -> void:
	_disconnect_target_signals()
	_kill_hover_tweens()
	if _target != null and is_instance_valid(_target):
		_target.scale = _base_scale
		_target.rotation = 0.0
		_target.z_index = _base_z_index

	# Re-applying a helper should start from a predictable state. Callers who
	# want the helper to start disabled should call set_enabled(false) after
	# setup_for_control(...).
	_enabled = true
	_is_hovering = false

	_target = target
	_base_scale = base_scale
	_hover_scale = hover_scale
	_hover_overshoot_scale = hover_overshoot_scale
	_leave_undershoot_scale = leave_undershoot_scale
	_tween_to_overshoot_seconds = tween_to_overshoot_seconds
	_tween_to_settle_seconds = tween_to_settle_seconds
	_hover_z_index = hover_z_index
	_tilt_profile = tilt_profile

	if _target == null or not is_instance_valid(_target):
		return

	_base_z_index = _target.z_index
	_target.scale = _base_scale
	_target.rotation = 0.0
	_update_target_pivot()

	# resized stays connected regardless of _enabled so the pivot stays
	# centered even while the bounce is temporarily suppressed.
	if not _target.resized.is_connected(_on_target_resized):
		_target.resized.connect(_on_target_resized)

	_connect_mouse_signals()

func set_enabled(enabled: bool) -> void:
	# Toggles whether the helper reacts to hover. When disabling, any in-flight
	# bounce is killed and the target snaps back to its base scale / z_index so
	# the UI does not get stuck enlarged, tilted, or hover-paused. When enabling
	# while the mouse is already inside the target's rect, the enter animation is
	# kicked off manually (Godot does not re-fire mouse_entered for a stationary cursor).
	if _enabled == enabled:
		return
	_enabled = enabled

	if _target == null or not is_instance_valid(_target):
		return

	if not _enabled:
		_disconnect_mouse_signals()
		_kill_hover_tweens()
		_is_hovering = false
		_target.scale = _base_scale
		_target.rotation = 0.0
		_target.z_index = _base_z_index
		_resume_target_jiggle_after_hover()
		return

	_connect_mouse_signals()
	# If the cursor is already inside the target when we re-enable, start the
	# hover animation right away so the visual matches the actual hover state.
	var global_rect := Rect2(_target.global_position, _target.size)
	if global_rect.has_point(_target.get_global_mouse_position()):
		_is_hovering = true
		_play_hover_enter_animation()

func set_tilt_profile(tilt_profile: StringName) -> void:
	# Changes the tilt range used by future hover-enter animations without
	# resetting scale, enabled state, or any current hover tween.
	_tilt_profile = tilt_profile

func _connect_mouse_signals() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	if not _enabled:
		return
	if not _target.mouse_entered.is_connected(_on_target_mouse_entered):
		_target.mouse_entered.connect(_on_target_mouse_entered)
	if not _target.mouse_exited.is_connected(_on_target_mouse_exited):
		_target.mouse_exited.connect(_on_target_mouse_exited)

func _disconnect_mouse_signals() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	if _target.mouse_entered.is_connected(_on_target_mouse_entered):
		_target.mouse_entered.disconnect(_on_target_mouse_entered)
	if _target.mouse_exited.is_connected(_on_target_mouse_exited):
		_target.mouse_exited.disconnect(_on_target_mouse_exited)

func _disconnect_target_signals() -> void:
	if _target == null or not is_instance_valid(_target):
		return

	if _target.mouse_entered.is_connected(_on_target_mouse_entered):
		_target.mouse_entered.disconnect(_on_target_mouse_entered)
	if _target.mouse_exited.is_connected(_on_target_mouse_exited):
		_target.mouse_exited.disconnect(_on_target_mouse_exited)
	if _target.resized.is_connected(_on_target_resized):
		_target.resized.disconnect(_on_target_resized)

func _update_target_pivot() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	_target.pivot_offset = _target.size * 0.5

func _on_target_resized() -> void:
	_update_target_pivot()

func _on_target_mouse_entered() -> void:
	_is_hovering = true
	_play_hover_enter_animation()

func _on_target_mouse_exited() -> void:
	_is_hovering = false
	_play_hover_exit_animation()

func _play_hover_enter_animation() -> void:
	if _target == null or not is_instance_valid(_target):
		return

	_kill_hover_tweens()
	_pause_target_jiggle_for_hover()

	_target.z_index = _hover_z_index
	var total_enter_seconds: float = _tween_to_overshoot_seconds + _tween_to_settle_seconds
	var target_rotation: float = GameState.get_random_hover_bounce_tilt_radians(_tilt_profile)

	_hover_tween = create_tween()
	_hover_tween.set_trans(Tween.TRANS_BACK)
	_hover_tween.set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(_target, "scale", _hover_overshoot_scale, _tween_to_overshoot_seconds)
	_hover_tween.tween_property(_target, "scale", _hover_scale, _tween_to_settle_seconds)

	# Rotation runs in parallel with the scale bounce so hovered controls
	# feel lively without changing the separate value-increase pulse helper.
	_rotation_tween = create_tween()
	_rotation_tween.set_trans(Tween.TRANS_BACK)
	_rotation_tween.set_ease(Tween.EASE_OUT)
	_rotation_tween.tween_property(_target, "rotation", target_rotation, total_enter_seconds)

func _play_hover_exit_animation() -> void:
	if _target == null or not is_instance_valid(_target):
		return

	_kill_hover_tweens()
	var total_exit_seconds: float = _tween_to_overshoot_seconds + _tween_to_settle_seconds

	_hover_tween = create_tween()
	_hover_tween.set_trans(Tween.TRANS_BACK)
	_hover_tween.set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(_target, "scale", _leave_undershoot_scale, _tween_to_overshoot_seconds)
	_hover_tween.tween_property(_target, "scale", _base_scale, _tween_to_settle_seconds)
	_hover_tween.finished.connect(_on_hover_exit_animation_finished)

	_rotation_tween = create_tween()
	_rotation_tween.set_trans(Tween.TRANS_BACK)
	_rotation_tween.set_ease(Tween.EASE_OUT)
	_rotation_tween.tween_property(_target, "rotation", 0.0, total_exit_seconds)

func _on_hover_exit_animation_finished() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	if _is_hovering:
		return
	_target.z_index = _base_z_index
	_resume_target_jiggle_after_hover()

func _pause_target_jiggle_for_hover() -> void:
	var helper := _get_target_standard_jiggle()
	if helper == null:
		return
	if helper.has_method("pause_for_hover"):
		helper.pause_for_hover()

func _resume_target_jiggle_after_hover() -> void:
	var helper := _get_target_standard_jiggle()
	if helper == null:
		return
	if helper.has_method("resume_after_hover"):
		helper.resume_after_hover()

func _get_target_standard_jiggle() -> Node:
	if _target == null or not is_instance_valid(_target):
		return null
	return _target.get_node_or_null("UIStandardJiggle")

func _kill_hover_tweens() -> void:
	# The scale and rotation tracks are managed separately so a re-hover or
	# disable can cancel both cleanly before starting the next state tween.
	if _hover_tween != null and is_instance_valid(_hover_tween):
		_hover_tween.kill()
	_hover_tween = null
	if _rotation_tween != null and is_instance_valid(_rotation_tween):
		_rotation_tween.kill()
	_rotation_tween = null

func _exit_tree() -> void:
	_kill_hover_tweens()
	_disconnect_target_signals()
