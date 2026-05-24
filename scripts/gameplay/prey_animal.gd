extends ColorRect
class_name PreyAnimal

const STATE_WANDERING: String = "wandering"
const STATE_MOVING_TO_CROP: String = "moving_to_crop"
const STATE_EATING: String = "eating"
const STATE_EXITING: String = "exiting"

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

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(44.0, 30.0)
	if size == Vector2.ZERO:
		size = custom_minimum_size
	apply_type(prey_type_id)
	_update_status_label()

func apply_type(new_prey_type_id: String) -> void:
	prey_type_id = GameState.normalize_prey_type_id(new_prey_type_id)
	eat_capacity = GameState.get_prey_eat_capacity(prey_type_id)
	eat_time_seconds = GameState.get_prey_eat_time_seconds(prey_type_id)
	move_speed_px_per_second = GameState.get_prey_move_speed_px_per_second(prey_type_id)
	color = GameState.get_prey_color(prey_type_id)
	name = "%s_%d" % [prey_type_id.capitalize(), get_instance_id()]
	_update_status_label()

func get_remaining_eat_capacity() -> int:
	return maxi(0, eat_capacity - eaten_count)

func has_partial_feed() -> bool:
	return eaten_count > 0 and get_remaining_eat_capacity() > 0

func is_feed_full() -> bool:
	return get_remaining_eat_capacity() <= 0

func mark_wandering(next_target: Vector2) -> void:
	state = STATE_WANDERING
	target_position = next_target
	eat_elapsed_seconds = 0.0
	reservation_amount = 0

func mark_moving_to_crop(next_target: Vector2, reserved_amount: int) -> void:
	state = STATE_MOVING_TO_CROP
	target_position = next_target
	eat_elapsed_seconds = 0.0
	reservation_amount = reserved_amount

func mark_eating() -> void:
	state = STATE_EATING
	eat_elapsed_seconds = 0.0

func mark_exiting(exit_target: Vector2) -> void:
	state = STATE_EXITING
	target_position = exit_target
	eat_elapsed_seconds = 0.0
	reservation_amount = 0

func apply_feed(amount: int) -> void:
	eaten_count = mini(eat_capacity, eaten_count + maxi(0, amount))
	_update_status_label()

func _update_status_label() -> void:
	if status_label == null:
		return
	status_label.text = "%s\n%d/%d" % [
		GameState.normalize_prey_type_id(prey_type_id).to_upper(),
		eaten_count,
		eat_capacity,
	]
