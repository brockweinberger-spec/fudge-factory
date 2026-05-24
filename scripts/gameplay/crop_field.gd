extends Control
class_name CropField

@export var seed_scene: PackedScene
@export var crop_scene: PackedScene
@export var seed_button_path: NodePath
@export var seed_layer_path: NodePath
@export var plot_count: int = 16
@export var columns: int = 4

var _seed_button: Button = null
var _seed_layer: Control = null
var _background: ColorRect = null
var _plots: Array[Control] = []
var _plot_state: Dictionary = {}
var _next_seed_type_index: int = 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seed_button = get_node_or_null(seed_button_path) as Button
	_seed_layer = get_node_or_null(seed_layer_path) as Control
	_build_plots()
	_wire_seed_button()
	_refresh_seed_button_label()
	_sync_layout()

	var parent_control := get_parent() as Control
	if parent_control != null and not parent_control.resized.is_connected(_sync_layout):
		parent_control.resized.connect(_sync_layout)
	if not get_viewport().size_changed.is_connected(_sync_layout):
		get_viewport().size_changed.connect(_sync_layout)

func _wire_seed_button() -> void:
	if _seed_button == null:
		push_warning("CropField: seed button is missing.")
		return
	if not _seed_button.pressed.is_connected(_on_seed_button_pressed):
		_seed_button.pressed.connect(_on_seed_button_pressed)

func _build_plots() -> void:
	_background = ColorRect.new()
	_background.name = "CropFieldBackground"
	_background.color = Color(0.18, 0.25, 0.14, 0.28)
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background)

	_plots.clear()
	_plot_state.clear()
	for i in range(maxi(0, plot_count)):
		var plot := ColorRect.new()
		plot.name = "CropPlot%02d" % [i + 1]
		plot.color = Color(0.34, 0.46, 0.24, 0.78)
		plot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(plot)
		_plots.append(plot)
		_set_plot_empty(plot)

func _sync_layout() -> void:
	var parent_control := get_parent() as Control
	if parent_control == null:
		return

	var parent_size: Vector2 = parent_control.size
	var margin: float = float(GameState.UI_MARGIN_PX)
	var field_size := Vector2(parent_size.x * 0.20, parent_size.y * 0.30)
	position = Vector2((parent_size.x - field_size.x) * 0.5, parent_size.y - margin - field_size.y)
	size = field_size

	if _background != null:
		_background.position = Vector2.ZERO
		_background.size = field_size

	_layout_plots()

func _layout_plots() -> void:
	if _plots.is_empty():
		return
	var column_count: int = maxi(1, columns)
	var row_count: int = ceili(float(_plots.size()) / float(column_count))
	var cell_size := Vector2(size.x / float(column_count), size.y / float(row_count))
	var plot_edge: float = minf(48.0, minf(cell_size.x, cell_size.y) * 0.52)
	var plot_size := Vector2(plot_edge, plot_edge)

	for i in range(_plots.size()):
		var plot := _plots[i]
		if plot == null or not is_instance_valid(plot):
			continue
		var col: int = i % column_count
		var row: int = i / column_count
		var cell_origin := Vector2(float(col) * cell_size.x, float(row) * cell_size.y)
		plot.position = cell_origin + (cell_size - plot_size) * 0.5
		plot.size = plot_size
		_center_crop_on_plot(plot)

func _on_seed_button_pressed() -> void:
	if seed_scene == null:
		push_warning("CropField: seed scene is missing.")
		return
	if _seed_layer == null or not is_instance_valid(_seed_layer):
		push_warning("CropField: seed layer is missing.")
		return

	var seed_type_id := _get_next_seed_type_id()
	var seed := seed_scene.instantiate() as Control
	if seed == null:
		push_warning("CropField: seed scene did not instantiate as Control.")
		return
	if seed.has_method("set_seed_type_id"):
		seed.call("set_seed_type_id", seed_type_id)
	elif seed.get("seed_type_id") != null:
		seed.set("seed_type_id", seed_type_id)

	_seed_layer.add_child(seed)
	seed.global_position = _get_seed_spawn_position(seed)
	if seed.has_signal("drag_released"):
		seed.connect("drag_released", Callable(self, "_on_seed_drag_released"))

	_next_seed_type_index = (_next_seed_type_index + 1) % maxi(1, GameState.SEED_TYPE_IDS.size())
	_refresh_seed_button_label()

func _get_next_seed_type_id() -> String:
	if GameState.SEED_TYPE_IDS.is_empty():
		return GameState.SEED_TYPE_WHEAT
	return GameState.SEED_TYPE_IDS[_next_seed_type_index % GameState.SEED_TYPE_IDS.size()]

func _refresh_seed_button_label() -> void:
	if _seed_button == null or not is_instance_valid(_seed_button):
		return
	_seed_button.text = "SEED: %s" % _get_next_seed_type_id().to_upper()

func _get_seed_spawn_position(seed: Control) -> Vector2:
	var seed_size := _get_control_size(seed)
	if _seed_button != null and is_instance_valid(_seed_button):
		return _seed_button.get_global_rect().get_center() - seed_size * 0.5 + Vector2(0.0, 42.0)
	return global_position

func _on_seed_drag_released(seed: Control) -> void:
	try_accept_seed(seed)

func try_accept_seed(seed: Control) -> bool:
	if seed == null or not is_instance_valid(seed):
		return false
	var plot := _find_empty_plot_under_seed(seed)
	if plot == null:
		return false
	_grow_seed_on_plot(seed, plot)
	return true

func reserve_crop_for_prey(prey_ctrl: Control, prey_type_id: String, amount: int) -> Dictionary:
	# Reserves matching crop capacity for one prey animal. If the crop cannot
	# fully satisfy the animal, the partial feed still counts and the director
	# gives that animal first claim on later assignment passes.
	if prey_ctrl == null or not is_instance_valid(prey_ctrl):
		return {}
	var needed: int = maxi(1, amount)
	var crop_type_id: String = GameState.get_crop_type_for_prey(prey_type_id)
	var best_plot: Control = null
	var best_distance: float = INF
	var prey_center := prey_ctrl.get_global_rect().get_center()

	for plot in _plots:
		if plot == null or not is_instance_valid(plot):
			continue
		var state: Dictionary = _plot_state.get(plot, {})
		if String(state.get("state", "empty")) != "crop":
			continue
		if String(state.get("crop_type_id", "")) != crop_type_id:
			continue
		var available: int = int(state.get("remaining_capacity", 0)) - int(state.get("reserved_capacity", 0))
		if available <= 0:
			continue
		var distance: float = prey_center.distance_to(plot.get_global_rect().get_center())
		if distance < best_distance:
			best_distance = distance
			best_plot = plot

	if best_plot == null:
		return {}

	var best_state: Dictionary = _plot_state.get(best_plot, {})
	var available_capacity: int = int(best_state.get("remaining_capacity", 0)) - int(best_state.get("reserved_capacity", 0))
	var reserved_amount: int = mini(needed, maxi(0, available_capacity))
	var reservations: Dictionary = best_state.get("reservations", {})
	reservations[prey_ctrl] = reserved_amount
	best_state["reservations"] = reservations
	best_state["reserved_capacity"] = int(best_state.get("reserved_capacity", 0)) + reserved_amount
	_plot_state[best_plot] = best_state

	return {
		"plot": best_plot,
		"crop": best_state.get("crop", null),
		"amount": reserved_amount,
		"target_position": best_plot.get_global_rect().get_center(),
	}

func release_crop_reservation(prey_ctrl: Control) -> void:
	if prey_ctrl == null:
		return
	for plot in _plots:
		if plot == null or not is_instance_valid(plot):
			continue
		var state: Dictionary = _plot_state.get(plot, {})
		var reservations: Dictionary = state.get("reservations", {})
		if not reservations.has(prey_ctrl):
			continue
		var amount: int = int(reservations[prey_ctrl])
		reservations.erase(prey_ctrl)
		state["reservations"] = reservations
		state["reserved_capacity"] = maxi(0, int(state.get("reserved_capacity", 0)) - amount)
		_plot_state[plot] = state
		return

func consume_crop_reservation(prey_ctrl: Control) -> int:
	if prey_ctrl == null:
		return 0
	for plot in _plots:
		if plot == null or not is_instance_valid(plot):
			continue
		var state: Dictionary = _plot_state.get(plot, {})
		var reservations: Dictionary = state.get("reservations", {})
		if not reservations.has(prey_ctrl):
			continue

		var amount: int = int(reservations[prey_ctrl])
		reservations.erase(prey_ctrl)
		var remaining_capacity: int = maxi(0, int(state.get("remaining_capacity", 0)) - amount)
		state["reservations"] = reservations
		state["reserved_capacity"] = maxi(0, int(state.get("reserved_capacity", 0)) - amount)
		state["remaining_capacity"] = remaining_capacity
		_plot_state[plot] = state

		if remaining_capacity <= 0:
			_clear_crop_plot(plot)
		return amount
	return 0

func _find_empty_plot_under_seed(seed: Control) -> Control:
	var seed_center := seed.get_global_rect().get_center()
	for plot in _plots:
		if plot == null or not is_instance_valid(plot):
			continue
		var state: Dictionary = _plot_state.get(plot, {})
		if String(state.get("state", "empty")) != "empty":
			continue
		if plot.get_global_rect().has_point(seed_center):
			return plot
	return null

func _grow_seed_on_plot(seed: Control, plot: Control) -> void:
	var seed_type_id := _get_seed_type_id(seed)
	var crop_type_id := GameState.get_crop_type_for_seed(seed_type_id)
	_plot_state[plot] = {
		"state": "growing",
		"crop": null,
		"crop_type_id": crop_type_id,
		"remaining_capacity": 0,
		"reserved_capacity": 0,
		"reservations": {},
	}
	if seed.has_method("set_drag_enabled"):
		seed.call("set_drag_enabled", false)

	var seed_size := _get_control_size(seed)
	var target_pos := plot.get_global_rect().get_center() - seed_size * 0.5
	var tween := create_tween()
	tween.tween_property(seed, "global_position", target_pos, 0.18)
	await tween.finished

	var delay_seconds: float = GameState.get_generic_seed_growth_seconds()
	if delay_seconds > 0.0:
		await get_tree().create_timer(delay_seconds).timeout

	if seed != null and is_instance_valid(seed):
		seed.queue_free()
	_spawn_crop_on_plot(plot, crop_type_id)

func _spawn_crop_on_plot(plot: Control, crop_type_id: String) -> void:
	if crop_scene == null:
		push_warning("CropField: crop scene is missing.")
		_set_plot_empty(plot)
		return

	var crop := crop_scene.instantiate() as Control
	if crop == null:
		push_warning("CropField: crop scene did not instantiate as Control.")
		_set_plot_empty(plot)
		return
	if crop.has_method("set_crop_type_id"):
		crop.call("set_crop_type_id", crop_type_id)
	elif crop.get("crop_type_id") != null:
		crop.set("crop_type_id", crop_type_id)
	if crop.get("capacity") != null:
		crop.set("capacity", GameState.get_generic_crop_capacity())

	add_child(crop)
	_plot_state[plot] = {
		"state": "crop",
		"crop": crop,
		"crop_type_id": crop_type_id,
		"remaining_capacity": GameState.get_generic_crop_capacity(),
		"reserved_capacity": 0,
		"reservations": {},
	}
	_center_crop_on_plot(plot)

func _clear_crop_plot(plot: Control) -> void:
	var state: Dictionary = _plot_state.get(plot, {})
	var crop := state.get("crop", null) as Control
	if crop != null and is_instance_valid(crop):
		crop.queue_free()
	_set_plot_empty(plot)

func _set_plot_empty(plot: Control) -> void:
	_plot_state[plot] = {
		"state": "empty",
		"crop": null,
		"crop_type_id": "",
		"remaining_capacity": 0,
		"reserved_capacity": 0,
		"reservations": {},
	}

func _center_crop_on_plot(plot: Control) -> void:
	var state: Dictionary = _plot_state.get(plot, {})
	var crop := state.get("crop", null) as Control
	if crop == null or not is_instance_valid(crop):
		return
	var crop_size := _get_control_size(crop)
	crop.global_position = plot.get_global_rect().get_center() - crop_size * 0.5

func _get_seed_type_id(seed: Control) -> String:
	if seed != null and seed.has_method("get_seed_type_id"):
		return GameState.normalize_seed_type_id(String(seed.call("get_seed_type_id")))
	if seed != null and seed.get("seed_type_id") != null:
		return GameState.normalize_seed_type_id(String(seed.get("seed_type_id")))
	return GameState.SEED_TYPE_WHEAT

func _get_control_size(ctrl: Control) -> Vector2:
	if ctrl == null:
		return Vector2.ZERO
	if ctrl.size != Vector2.ZERO:
		return ctrl.size
	if ctrl.custom_minimum_size != Vector2.ZERO:
		return ctrl.custom_minimum_size
	return Vector2(18.0, 18.0)
