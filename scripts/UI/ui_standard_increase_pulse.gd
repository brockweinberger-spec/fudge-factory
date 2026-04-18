extends Node

# Shared one-shot pulse animation for text/UI elements when a value increases.
#
# Behavior:
# - starts at 100%
# - grows to 110%
# - shrinks to 95%
# - settles back at 100%
#
# This is intentionally separate from hover-bounce so it can be triggered by
# arbitrary events without depending on mouse enter/exit.

const GROW_OVERSHOOT_SCALE: Vector2 = Vector2(1.10, 1.10)
const SHRINK_UNDERSHOOT_SCALE: Vector2 = Vector2(0.95, 0.95)
const BASE_SCALE: Vector2 = Vector2(1.0, 1.0)

const GROW_TO_OVERSHOOT_SECONDS: float = 0.075
const SHRINK_TO_UNDERSHOOT_SECONDS: float = 0.090
const SHRINK_TO_BASE_SECONDS: float = 0.090

var _target: Control = null
var _pulse_tween: Tween = null

func apply_to_control(target: Control) -> void:
	if target == null or not is_instance_valid(target):
		return

	_target = target
	_target.scale = BASE_SCALE
	_update_target_pivot()

	if not _target.resized.is_connected(_on_target_resized):
		_target.resized.connect(_on_target_resized)

func play() -> void:
	if _target == null or not is_instance_valid(_target):
		return

	if _pulse_tween != null and is_instance_valid(_pulse_tween):
		_pulse_tween.kill()

	_target.scale = BASE_SCALE

	_pulse_tween = create_tween()
	_pulse_tween.set_trans(Tween.TRANS_BACK)
	_pulse_tween.set_ease(Tween.EASE_OUT)
	_pulse_tween.tween_property(_target, "scale", GROW_OVERSHOOT_SCALE, GROW_TO_OVERSHOOT_SECONDS)
	_pulse_tween.tween_property(_target, "scale", SHRINK_UNDERSHOOT_SCALE, SHRINK_TO_UNDERSHOOT_SECONDS)
	_pulse_tween.tween_property(_target, "scale", BASE_SCALE, SHRINK_TO_BASE_SECONDS)

func _update_target_pivot() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	_target.pivot_offset = _target.size * 0.5

func _on_target_resized() -> void:
	_update_target_pivot()

func _exit_tree() -> void:
	if _pulse_tween != null and is_instance_valid(_pulse_tween):
		_pulse_tween.kill()
	_pulse_tween = null
