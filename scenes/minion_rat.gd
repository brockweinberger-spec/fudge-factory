extends ColorRect

signal state_changed(minion_rat: Control, old_state: int, new_state: int)
signal assigned_fudge_changed(minion_rat: Control, fudge: Control)

# MinionRat owns only its local actor state:
# - current state enum
# - currently assigned fudge reference
# - current route waypoints
# - quit/eat/wander timers, pause timer, and local movement targets
# Main owns the world-level registries, assignment rules, spawning,
# pursuit decisions, transport decisions, eating resolution, and cleanup.
#
# This script intentionally mirrors WildRat's local actor shell.
# That duplication is deliberate for now:
# - shared movement/routing helpers already live in Main
# - minion-vs-wild fudge behavior is intentionally still species-parallel
# - we are avoiding a premature shared Animal base class until a later animal
#   actually proves which local state belongs in one

enum MinionRatState {
	IDLE,
	ENTERING,
	WANDERING,
	PURSUING,
	EATING,
	EXITING,
}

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

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	# This helper mirrors WildRat's local-state shell, even though minion rats do
	# not currently use the wild-rat quit/discharge runtime.
	#
	# Keeping the same local shape on both rat scenes makes the shared actor
	# orchestration simpler and leaves a clean seam if minion-specific timeout
	# behavior is ever introduced later.
	return _state == MinionRatState.PURSUING or _state == MinionRatState.EATING

func _update_state_label() -> void:
	if state_label == null or not is_instance_valid(state_label):
		return
	state_label.text = "%s\n%s" % [_display_title, get_state_name()]
