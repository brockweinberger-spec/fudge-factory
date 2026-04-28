extends Node

# Shared wrapper for the project's standard UI hover-bounce language.
# This keeps the tuning values in one place, while delegating the actual
# tween logic to the lower-level UIHoverBounce helper.

const UIHoverBounceData = preload("res://scripts/ui/ui_hover_bounce.gd")

const BASE_SCALE: Vector2 = Vector2(1.0, 1.0)
const HOVER_SCALE: Vector2 = Vector2(1.05, 1.05)
const HOVER_OVERSHOOT_SCALE: Vector2 = Vector2(1.10, 1.10)
const LEAVE_UNDERSHOOT_SCALE: Vector2 = Vector2(0.95, 0.95)

const TWEEN_TO_OVERSHOOT_SECONDS: float = 0.075
const TWEEN_TO_SETTLE_SECONDS: float = 0.090
const HOVER_Z_INDEX: int = 50

var _core_bounce: Node = null

func apply_to_control(
	target: Control,
	tilt_profile: StringName = GameState.HOVER_BOUNCE_TILT_PROFILE_DEFAULT
) -> void:
	if target == null or not is_instance_valid(target):
		return

	if _core_bounce == null or not is_instance_valid(_core_bounce):
		_core_bounce = UIHoverBounceData.new()
		_core_bounce.name = "UIHoverBounce"
		add_child(_core_bounce)

	_core_bounce.setup_for_control(
		target,
		BASE_SCALE,
		HOVER_SCALE,
		HOVER_OVERSHOOT_SCALE,
		LEAVE_UNDERSHOOT_SCALE,
		TWEEN_TO_OVERSHOOT_SECONDS,
		TWEEN_TO_SETTLE_SECONDS,
		HOVER_Z_INDEX,
		tilt_profile
	)

func set_enabled(enabled: bool) -> void:
	# Passthrough to the underlying UIHoverBounce helper. Lets callers gate the
	# hover animation on external state (e.g. the satiety bar only bouncing
	# while a tier reward is claimable) without bypassing the shared tuning.
	if _core_bounce == null or not is_instance_valid(_core_bounce):
		return
	_core_bounce.set_enabled(enabled)

func set_tilt_profile(tilt_profile: StringName) -> void:
	# Passthrough for controls whose tilt profile can change after setup, such
	# as meter bars that switch between standard and big forms by width.
	if _core_bounce == null or not is_instance_valid(_core_bounce):
		return
	if _core_bounce.has_method("set_tilt_profile"):
		_core_bounce.set_tilt_profile(tilt_profile)
