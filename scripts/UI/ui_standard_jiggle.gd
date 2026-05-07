extends Node

# Shared wrapper for the project's standard UI jiggle language.
# Keeps the tuning constants in one place while delegating actual tween
# logic to the lower-level UIJiggle helper. Callers use start_jiggle() /
# stop_jiggle() with a stopper key that identifies what event will end
# that particular jiggle trigger.

const UIJiggleData = preload("res://scripts/ui/ui_jiggle.gd")

# Profile names describe target-control size, not always motion strength.
# Extra-small upgrade nodes need the strongest angle so the breadcrumb reads.
const TILT_RADIANS: float = 0.07        # ~4.0 degrees
const SMALL_TILT_RADIANS: float = 0.14  # ~8.0 degrees
const EXTRA_SMALL_TILT_RADIANS: float = 0.19  # ~10.9 degrees
const BIG_TILT_RADIANS: float = 0.04    # ~2.3 degrees
const PER_TILT_SECONDS: float = 0.06    # one full LRLR+return sequence = ~0.30s

var _core_jiggle: Node = null

func apply_to_control(
	target: Control,
	tilt_profile: StringName = GameState.HOVER_BOUNCE_TILT_PROFILE_DEFAULT
) -> void:
	# Applies the profile-specific breadcrumb tilt while keeping the
	# shared sequence timing identical across every size profile.
	if target == null or not is_instance_valid(target):
		return

	if _core_jiggle == null or not is_instance_valid(_core_jiggle):
		_core_jiggle = UIJiggleData.new()
		_core_jiggle.name = "UIJiggle"
		add_child(_core_jiggle)

	_core_jiggle.setup_for_control(target, _get_tilt_radians_for_profile(tilt_profile), PER_TILT_SECONDS)

func set_tilt_profile(tilt_profile: StringName) -> void:
	# Lets already-attached helpers switch profile-specific tilt intensity
	# without restarting an active breadcrumb animation.
	if _core_jiggle == null or not is_instance_valid(_core_jiggle):
		return
	if _core_jiggle.has_method("set_tilt_radians"):
		_core_jiggle.set_tilt_radians(_get_tilt_radians_for_profile(tilt_profile))

func _get_tilt_radians_for_profile(tilt_profile: StringName) -> float:
	if tilt_profile == GameState.HOVER_BOUNCE_TILT_PROFILE_SMALL:
		return SMALL_TILT_RADIANS
	if tilt_profile == GameState.HOVER_BOUNCE_TILT_PROFILE_EXTRA_SMALL:
		return EXTRA_SMALL_TILT_RADIANS
	if tilt_profile == GameState.HOVER_BOUNCE_TILT_PROFILE_BIG:
		return BIG_TILT_RADIANS
	return TILT_RADIANS

func start_jiggle(stopper_key: String) -> void:
	if _core_jiggle == null or not is_instance_valid(_core_jiggle):
		return
	_core_jiggle.start_jiggle(stopper_key)

func stop_jiggle(stopper_key: String) -> void:
	if _core_jiggle == null or not is_instance_valid(_core_jiggle):
		return
	_core_jiggle.stop_jiggle(stopper_key)

func pause_for_hover() -> void:
	# Lets hover-bounce temporarily own rotation without ending non-mouseover
	# breadcrumb triggers. Mouseover-ending triggers are completed by UIJiggle.
	if _core_jiggle == null or not is_instance_valid(_core_jiggle):
		return
	if _core_jiggle.has_method("pause_for_hover"):
		_core_jiggle.pause_for_hover()

func resume_after_hover() -> void:
	if _core_jiggle == null or not is_instance_valid(_core_jiggle):
		return
	if _core_jiggle.has_method("resume_after_hover"):
		_core_jiggle.resume_after_hover()

func is_jiggling() -> bool:
	if _core_jiggle == null or not is_instance_valid(_core_jiggle):
		return false
	return _core_jiggle.is_jiggling()
