extends Node

# Shared wrapper for the project's standard UI jiggle language.
# Keeps the tuning constants in one place while delegating actual tween
# logic to the lower-level UIJiggle helper. Callers use start_jiggle() /
# stop_jiggle() with a stopper key that identifies what event will end
# that particular jiggle trigger.

const UIJiggleData = preload("res://scripts/ui/ui_jiggle.gd")

const TILT_RADIANS: float = 0.07        # ~4.0 degrees
const PER_TILT_SECONDS: float = 0.06    # one full LRLR+return sequence = ~0.30s

var _core_jiggle: Node = null

func apply_to_control(target: Control) -> void:
	if target == null or not is_instance_valid(target):
		return

	if _core_jiggle == null or not is_instance_valid(_core_jiggle):
		_core_jiggle = UIJiggleData.new()
		_core_jiggle.name = "UIJiggle"
		add_child(_core_jiggle)

	_core_jiggle.setup_for_control(target, TILT_RADIANS, PER_TILT_SECONDS)

func start_jiggle(stopper_key: String) -> void:
	if _core_jiggle == null or not is_instance_valid(_core_jiggle):
		return
	_core_jiggle.start_jiggle(stopper_key)

func stop_jiggle(stopper_key: String) -> void:
	if _core_jiggle == null or not is_instance_valid(_core_jiggle):
		return
	_core_jiggle.stop_jiggle(stopper_key)

func is_jiggling() -> bool:
	if _core_jiggle == null or not is_instance_valid(_core_jiggle):
		return false
	return _core_jiggle.is_jiggling()
