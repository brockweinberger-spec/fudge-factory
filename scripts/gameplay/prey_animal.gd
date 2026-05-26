extends ColorRect
class_name PreyAnimal

# Visual/state shell for one prey actor. PreyDirector owns route decisions and
# assignment; this node owns type tuning, feed progress, label text, fattened
# sizing/speed, and drag interaction once the prey is feed-ready.

signal drag_started(prey: Control)
signal drag_released(prey: Control)

const STATE_WANDERING: String = "wandering"
const STATE_MOVING_TO_CROP: String = "moving_to_crop"
const STATE_EATING: String = "eating"
const STATE_EXITING: String = "exiting"
const FATTENED_SIZE_MULTIPLIER: float = 1.2

@export var prey_type_id: String = GameState.PREY_TYPE_HORSE

@onready var status_label: Label = $StatusLabel

var eat_capacity: int = 1
var eaten_count: int = 0
var eat_time_seconds: float = 2.0
var move_speed_px_per_second: float = 250.0
var state: String = STATE_WANDERING
var target_position: Vector2 = Vector2.ZERO
var eat_elapsed_seconds: float = 0.0
var reservation_amount: int = 0
var _dragging: bool = false
var _drag_offset: Vector2 = Vector2.ZERO
var _base_size: Vector2 = Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(44.0, 30.0)
	if size == Vector2.ZERO:
		size = custom_minimum_size
	_base_size = size
	apply_type(prey_type_id)
	_update_status_label()
	_sync_drag_enabled()

func apply_type(new_prey_type_id: String) -> void:
	# Pull per-animal tuning from GameState so new prey types can be added by
	# extending the data table instead of branching the actor script.
	prey_type_id = GameState.normalize_prey_type_id(new_prey_type_id)
	eat_capacity = GameState.get_prey_eat_capacity(prey_type_id)
	eat_time_seconds = GameState.get_prey_eat_time_seconds(prey_type_id)
	color = GameState.get_prey_color(prey_type_id)
	name = "%s_%d" % [prey_type_id.capitalize(), get_instance_id()]
	_update_status_label()
	_sync_fattened_state()
	_sync_drag_enabled()

func get_remaining_eat_capacity() -> int:
	return maxi(0, eat_capacity - eaten_count)

func has_partial_feed() -> bool:
	return eaten_count > 0 and get_remaining_eat_capacity() > 0

func is_feed_full() -> bool:
	return get_remaining_eat_capacity() <= 0

func mark_wandering(next_target: Vector2) -> void:
	# State markers intentionally keep locomotion data local while the director
	# remains responsible for choosing the next target.
	state = STATE_WANDERING
	target_position = next_target
	eat_elapsed_seconds = 0.0
	reservation_amount = 0
	_sync_drag_enabled()

func mark_moving_to_crop(next_target: Vector2, reserved_amount: int) -> void:
	state = STATE_MOVING_TO_CROP
	target_position = next_target
	eat_elapsed_seconds = 0.0
	reservation_amount = reserved_amount
	_sync_drag_enabled()

func mark_eating() -> void:
	state = STATE_EATING
	eat_elapsed_seconds = 0.0
	_sync_drag_enabled()

func mark_exiting(exit_target: Vector2) -> void:
	state = STATE_EXITING
	target_position = exit_target
	eat_elapsed_seconds = 0.0
	reservation_amount = 0
	_sync_drag_enabled()

func apply_feed(amount: int) -> void:
	# Feeding is capacity-based: each completed crop reservation increments the
	# animal toward its feed-ready state for creature dragging.
	eaten_count = mini(eat_capacity, eaten_count + maxi(0, amount))
	_update_status_label()
	_sync_fattened_state()
	_sync_drag_enabled()

func is_dragging() -> bool:
	return _dragging

func _update_status_label() -> void:
	if status_label == null:
		return
	status_label.text = "%s\n%d/%d" % [
		GameState.normalize_prey_type_id(prey_type_id).to_upper(),
		eaten_count,
		eat_capacity,
	]

func _sync_drag_enabled() -> void:
	# Only fully fed prey can be dragged to the creature; all other prey should
	# ignore mouse input so crop assignment and wandering remain uninterrupted.
	mouse_filter = Control.MOUSE_FILTER_STOP if is_feed_full() else Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if is_feed_full() else Control.CURSOR_ARROW
	if not is_feed_full():
		_dragging = false

func _sync_fattened_state() -> void:
	# Fattened prey are visibly larger and slower, making them easier to read as
	# creature-feed candidates while they head for the exit.
	var old_center := global_position + size * 0.5
	var target_size := _base_size * (FATTENED_SIZE_MULTIPLIER if is_feed_full() else 1.0)
	custom_minimum_size = target_size
	size = target_size
	global_position = old_center - size * 0.5

	var speed_reduction: float = GameState.get_prey_fattened_speed_reduction_percent(prey_type_id) if is_feed_full() else 0.0
	move_speed_px_per_second = GameState.get_prey_move_speed_px_per_second(prey_type_id) * (1.0 - speed_reduction / 100.0)

func _gui_input(event: InputEvent) -> void:
	if not is_feed_full():
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_dragging = true
			_drag_offset = get_global_mouse_position() - global_position
			move_to_front()
			drag_started.emit(self)
			accept_event()
		elif _dragging:
			_dragging = false
			drag_released.emit(self)
			accept_event()
		return

	if event is InputEventMouseMotion and _dragging:
		global_position = get_global_mouse_position() - _drag_offset
		accept_event()
