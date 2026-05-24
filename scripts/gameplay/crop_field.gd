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

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seed_button = get_node_or_null(seed_button_path) as Button
	_seed_layer = get_node_or_null(seed_layer_path) as Control
	_build_plots()
	_wire_seed_button()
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
		_plot_state[plot] = {
			"state": "empty",
			"crop": null,
		}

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

	var seed := seed_scene.instantiate() as Control
	if seed == null:
		push_warning("CropField: seed scene did not instantiate as Control.")
		return
	_seed_layer.add_child(seed)
	seed.global_position = _get_seed_spawn_position(seed)
	if seed.has_signal("drag_released"):
		seed.connect("drag_released", Callable(self, "_on_seed_drag_released"))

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
	_plot_state[plot] = {
		"state": "growing",
		"crop": null,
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
	_spawn_crop_on_plot(plot)

func _spawn_crop_on_plot(plot: Control) -> void:
	if crop_scene == null:
		push_warning("CropField: crop scene is missing.")
		_plot_state[plot] = {
			"state": "empty",
			"crop": null,
		}
		return

	var crop := crop_scene.instantiate() as Control
	if crop == null:
		push_warning("CropField: crop scene did not instantiate as Control.")
		return
	add_child(crop)
	_plot_state[plot] = {
		"state": "crop",
		"crop": crop,
	}
	_center_crop_on_plot(plot)

func _center_crop_on_plot(plot: Control) -> void:
	var state: Dictionary = _plot_state.get(plot, {})
	var crop := state.get("crop", null) as Control
	if crop == null or not is_instance_valid(crop):
		return
	var crop_size := _get_control_size(crop)
	crop.global_position = plot.get_global_rect().get_center() - crop_size * 0.5

func _get_control_size(ctrl: Control) -> Vector2:
	if ctrl == null:
		return Vector2.ZERO
	if ctrl.size != Vector2.ZERO:
		return ctrl.size
	if ctrl.custom_minimum_size != Vector2.ZERO:
		return ctrl.custom_minimum_size
	return Vector2(18.0, 18.0)
