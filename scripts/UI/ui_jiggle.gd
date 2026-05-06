extends Node

# Reusable jiggle helper for Control-based UI.
# Drives a periodic tilt animation used to breadcrumb the player toward a
# specific UI element. A "jiggle sequence" rotates the target through
# left-right-left-right and back to rest, pivoting around its center. After
# each sequence the helper waits GameState.jiggle_delay_time (rest-to-rest)
# and fires another sequence, continuing until every active stopper token
# has been cleared. When the last stopper clears mid-sequence the target
# tweens gracefully back to 0 rotation at the same per-tilt speed rather
# than snapping.
#
# Multiple triggers can request the same jiggle at once by calling
# start_jiggle() with their own stopper key. The helper tracks stopper
# keys as a set: the same key added twice is a single entry, and the
# jiggle only ends once every active key has been removed. This lets two
# triggers coalesce into one animation and share a stopper (for example,
# "pathogen bar first became visible" and "pathogen threshold met" both
# using the mouse-over stopper — one mouse-over dismisses both).
#
# Rotation is the only property this helper writes. Hover-bounce helpers can
# temporarily pause non-mouseover jiggles while they own hover rotation, then
# resume those still-active jiggles after the cursor leaves.

var _target: Control = null
var _cycle_tween: Tween = null
var _active_stoppers: Dictionary = {}
var _paused_for_hover: bool = false
# True while a graceful "return to rest" tween is running after the last
# stopper cleared mid-sequence. Blocks _on_sequence_finished from queueing
# another sequence if the return tween completes normally.
var _returning_to_rest: bool = false

var _tilt_radians: float = 0.12
var _per_tilt_seconds: float = 0.06

func setup_for_control(
	target: Control,
	tilt_radians: float,
	per_tilt_seconds: float
) -> void:
	# Re-applying the helper should cancel any in-flight animation and
	# return the previous target to rest so we don't leave it rotated.
	_kill_cycle_tween()
	_clear_active_stoppers()
	_paused_for_hover = false
	_returning_to_rest = false
	_disconnect_target_signals()
	if _target != null and is_instance_valid(_target):
		_target.rotation = 0.0

	_target = target
	_tilt_radians = maxf(0.0, tilt_radians)
	_per_tilt_seconds = maxf(0.01, per_tilt_seconds)

	if _target == null or not is_instance_valid(_target):
		return

	_update_target_pivot()
	_target.rotation = 0.0

	# Keep the rotation pivot centered even if the target is later resized.
	if not _target.resized.is_connected(_on_target_resized):
		_target.resized.connect(_on_target_resized)

func set_tilt_radians(tilt_radians: float) -> void:
	# Updates future breadcrumb cycles without rebuilding the helper, so a bar
	# crossing a size threshold does not cancel an active jiggle.
	_tilt_radians = maxf(0.0, tilt_radians)

func start_jiggle(stopper_key: String) -> void:
	# Adds the stopper key and, if this is the first active key, kicks off
	# an immediate jiggle sequence. Repeated calls with the same key are a
	# no-op so a re-entering trigger cannot double the cadence.
	if _target == null or not is_instance_valid(_target):
		return
	if _active_stoppers.has(stopper_key):
		return

	var was_empty: bool = _active_stoppers.is_empty()
	_active_stoppers[stopper_key] = true

	if was_empty and not _paused_for_hover:
		_begin_jiggle_cycle_now()

func stop_jiggle(stopper_key: String) -> void:
	# Removes the stopper key and, if no active keys remain, gracefully
	# tweens the target back to rest at per-tilt speed. Stopping an unknown
	# key is a safe no-op.
	if not _active_stoppers.has(stopper_key):
		return
	_active_stoppers.erase(stopper_key)
	if not _active_stoppers.is_empty():
		return

	if _paused_for_hover:
		_paused_for_hover = false
		_kill_cycle_tween()
		_returning_to_rest = false
		return

	_begin_return_to_rest()

func is_jiggling() -> bool:
	return not _active_stoppers.is_empty()

func pause_for_hover() -> void:
	# Lets hover-bounce own rotation while the cursor is over the target. Stopper
	# keys whose end condition is mouseover are completed here; other active
	# stoppers remain live and resume after hover leaves.
	if _target == null or not is_instance_valid(_target):
		return
	_stop_mouseover_stoppers_for_hover()
	if _active_stoppers.is_empty():
		_paused_for_hover = false
		_kill_cycle_tween()
		_returning_to_rest = false
		return

	_paused_for_hover = true
	_kill_cycle_tween()
	_returning_to_rest = false

func resume_after_hover() -> void:
	# Restarts the breadcrumb loop only for stoppers that survived the hover.
	if not _paused_for_hover:
		return
	_paused_for_hover = false
	if _active_stoppers.is_empty():
		return
	_begin_jiggle_cycle_now()

func _begin_jiggle_cycle_now() -> void:
	# Builds one full jiggle sequence (4 LRLR tilts + return to rest) plus
	# an interval equal to the current jiggle_delay_time knob so the next
	# sequence fires after rest-to-rest cadence. Reading the knob each
	# cycle lets live tuning edits propagate with one cycle of latency.
	if _target == null or not is_instance_valid(_target):
		return

	_returning_to_rest = false
	_kill_cycle_tween()
	_update_target_pivot()

	_cycle_tween = create_tween()
	_cycle_tween.set_trans(Tween.TRANS_SINE)
	_cycle_tween.set_ease(Tween.EASE_IN_OUT)
	_cycle_tween.tween_property(_target, "rotation", -_tilt_radians, _per_tilt_seconds)
	_cycle_tween.tween_property(_target, "rotation", _tilt_radians, _per_tilt_seconds)
	_cycle_tween.tween_property(_target, "rotation", -_tilt_radians, _per_tilt_seconds)
	_cycle_tween.tween_property(_target, "rotation", _tilt_radians, _per_tilt_seconds)
	_cycle_tween.tween_property(_target, "rotation", 0.0, _per_tilt_seconds)

	var delay_seconds: float = maxf(0.0, GameState.jiggle_delay_time)
	if delay_seconds > 0.0:
		_cycle_tween.tween_interval(delay_seconds)

	_cycle_tween.finished.connect(_on_sequence_finished, CONNECT_ONE_SHOT)

func _on_sequence_finished() -> void:
	_cycle_tween = null
	if _returning_to_rest:
		_returning_to_rest = false
		return
	if _paused_for_hover:
		return
	if _active_stoppers.is_empty():
		return
	_begin_jiggle_cycle_now()

func _stop_mouseover_stoppers_for_hover() -> void:
	var mouseover_keys: Array[String] = []
	for stopper_key_any in _active_stoppers.keys():
		var stopper_key := String(stopper_key_any)
		if _is_mouseover_stopper_key(stopper_key):
			mouseover_keys.append(stopper_key)

	for stopper_key in mouseover_keys:
		_active_stoppers.erase(stopper_key)

func _is_mouseover_stopper_key(stopper_key: String) -> bool:
	var lower_key := stopper_key.to_lower()
	return lower_key.contains("mouseover") or lower_key.contains("mouse_over")

func _begin_return_to_rest() -> void:
	# Called when the last active stopper clears. If the target is already
	# at rest (either mid-interval between sequences or never started), we
	# just cancel the cycle tween. Otherwise we spin up a short tween that
	# returns rotation to 0 at the same per-tilt speed as a normal tilt.
	if _target == null or not is_instance_valid(_target):
		_kill_cycle_tween()
		_returning_to_rest = false
		return

	var current_rotation: float = _target.rotation

	if _cycle_tween == null or not is_instance_valid(_cycle_tween):
		_target.rotation = 0.0
		_returning_to_rest = false
		return

	if is_equal_approx(current_rotation, 0.0):
		# We're sitting in the between-sequence interval; nothing to unwind.
		_kill_cycle_tween()
		_target.rotation = 0.0
		_returning_to_rest = false
		return

	_kill_cycle_tween()
	_returning_to_rest = true
	_cycle_tween = create_tween()
	_cycle_tween.set_trans(Tween.TRANS_SINE)
	_cycle_tween.set_ease(Tween.EASE_OUT)
	_cycle_tween.tween_property(_target, "rotation", 0.0, _per_tilt_seconds)
	_cycle_tween.finished.connect(_on_return_finished, CONNECT_ONE_SHOT)

func _on_return_finished() -> void:
	_cycle_tween = null
	_returning_to_rest = false

func _update_target_pivot() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	_target.pivot_offset = _target.size * 0.5

func _on_target_resized() -> void:
	_update_target_pivot()

func _kill_cycle_tween() -> void:
	if _cycle_tween != null and is_instance_valid(_cycle_tween):
		_cycle_tween.kill()
	_cycle_tween = null

func _clear_active_stoppers() -> void:
	_active_stoppers.clear()

func _disconnect_target_signals() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	if _target.resized.is_connected(_on_target_resized):
		_target.resized.disconnect(_on_target_resized)

func _exit_tree() -> void:
	_kill_cycle_tween()
	_clear_active_stoppers()
	_paused_for_hover = false
	_returning_to_rest = false
	_disconnect_target_signals()
