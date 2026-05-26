extends ColorRect
class_name GenericSeed

# Draggable passive seed actor. CropField owns spawning, planting, and growth;
# the seed only exposes type visuals and drag lifecycle signals.

signal drag_released(seed: Control)
signal drag_started(seed: Control)

@export var seed_type_id: String = GameState.SEED_TYPE_WHEAT

var _dragging: bool = false
var _drag_enabled: bool = true
var _drag_offset: Vector2 = Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(18.0, 18.0)
	if size == Vector2.ZERO:
		size = custom_minimum_size
	_apply_seed_type_visual()

func set_seed_type_id(new_seed_type_id: String) -> void:
	seed_type_id = GameState.normalize_seed_type_id(new_seed_type_id)
	_apply_seed_type_visual()

func get_seed_type_id() -> String:
	return GameState.normalize_seed_type_id(seed_type_id)

func _apply_seed_type_visual() -> void:
	color = GameState.get_seed_color(seed_type_id)

func set_drag_enabled(enabled: bool) -> void:
	_drag_enabled = enabled
	if not enabled:
		_dragging = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		mouse_filter = Control.MOUSE_FILTER_STOP

func is_dragging() -> bool:
	return _dragging

func is_feeding_active() -> bool:
	# Seeds are passive/static draggable objects for placement avoidance.
	return false

func _gui_input(event: InputEvent) -> void:
	if not _drag_enabled:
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
