extends ColorRect
class_name Creature

@export var layout_canvas_path: NodePath

const BODY_COLOR: Color = Color(0.50, 0.08, 0.13, 1.0)
const AREA_COLOR: Color = Color(0.18, 0.08, 0.10, 0.20)
const TOOLTIP_WIDTH: float = 220.0
const GROWTH_PER_TIER: float = 1.25
const CREATURE_AREA_WIDTH_FRACTION: float = (2.0 / 3.0) - 0.05
const CREATURE_BASE_AREA_FRACTION: float = 0.10

var _layout_canvas: Control = null
var _area_rect: ColorRect = null
var _growth_steps: int = 0
var _tooltip_popup: Control = null

func _ready() -> void:
	color = BODY_COLOR
	mouse_filter = Control.MOUSE_FILTER_PASS
	_layout_canvas = get_node_or_null(layout_canvas_path) as Control
	_build_area_rect.call_deferred()
	_sync_layout()
	mouse_entered.connect(_show_tooltip)
	mouse_exited.connect(_hide_tooltip)
	if not get_viewport().size_changed.is_connected(_sync_layout):
		get_viewport().size_changed.connect(_sync_layout)
	if _layout_canvas != null and not _layout_canvas.resized.is_connected(_sync_layout):
		_layout_canvas.resized.connect(_sync_layout)

func _process(_delta: float) -> void:
	if _tooltip_popup != null and is_instance_valid(_tooltip_popup):
		_update_tooltip_position()

func try_feed_prey(prey: Control) -> bool:
	if prey == null or not is_instance_valid(prey):
		return false
	if not _can_accept_prey(prey):
		return false
	var prey_rect := prey.get_global_rect()
	if not get_global_rect().intersects(prey_rect) and not get_global_rect().has_point(prey_rect.get_center()):
		return false

	var prey_type_id := String(prey.get("prey_type_id"))
	var completed_tiers: int = GameState.add_creature_satiety_from_prey(prey_type_id)
	if completed_tiers > 0:
		_growth_steps += completed_tiers
		_sync_layout()
	_refresh_tooltip()
	return true

func dev_fill_to_next_satiety_tier() -> void:
	# Debug helper for the test button: add exactly the points needed to complete
	# the current creature satiety tier, then mirror the normal growth response.
	if GameState.is_satiety_all_complete():
		return
	var needed_points: int = maxi(0, GameState.get_satiety_target_points() - GameState.get_satiety_points())
	if needed_points <= 0:
		return
	var completed_tiers: int = GameState.add_creature_satiety_points(needed_points)
	if completed_tiers > 0:
		_growth_steps += completed_tiers
		_sync_layout()
	_refresh_tooltip()

func _can_accept_prey(prey: Control) -> bool:
	if prey == null or not is_instance_valid(prey):
		return false
	if prey.has_method("is_feed_full"):
		return bool(prey.call("is_feed_full"))
	return false

func _build_area_rect() -> void:
	if _area_rect != null and is_instance_valid(_area_rect):
		return
	var parent_control := get_parent() as Control
	if parent_control == null:
		return
	_area_rect = ColorRect.new()
	_area_rect.name = "CreatureArea"
	_area_rect.color = AREA_COLOR
	_area_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent_control.add_child(_area_rect)
	parent_control.move_child(_area_rect, get_index())
	_sync_layout()

func _sync_layout() -> void:
	var canvas := _layout_canvas
	if canvas == null or not is_instance_valid(canvas):
		canvas = get_parent() as Control
	if canvas == null:
		return

	var margin: float = float(GameState.UI_MARGIN_PX)
	var canvas_size := canvas.size
	var area_size := Vector2(canvas_size.x * CREATURE_AREA_WIDTH_FRACTION, canvas_size.y * 0.50)
	var area_position := Vector2((canvas_size.x - area_size.x) * 0.5, margin)
	if _area_rect != null and is_instance_valid(_area_rect):
		_area_rect.position = area_position
		_area_rect.size = area_size

	var growth_scale := pow(GROWTH_PER_TIER, float(_growth_steps))
	var body_size := area_size * CREATURE_BASE_AREA_FRACTION * growth_scale
	var bottom_right := area_position + Vector2(area_size.x * 0.95, area_size.y)
	size = body_size
	position = bottom_right - body_size

func _show_tooltip() -> void:
	if _tooltip_popup != null and is_instance_valid(_tooltip_popup):
		_tooltip_popup.queue_free()
	_tooltip_popup = _build_tooltip()
	get_tree().root.add_child(_tooltip_popup)
	_tooltip_popup.reset_size()
	_update_tooltip_position()

func _hide_tooltip() -> void:
	if _tooltip_popup != null and is_instance_valid(_tooltip_popup):
		_tooltip_popup.queue_free()
	_tooltip_popup = null

func _refresh_tooltip() -> void:
	if _tooltip_popup == null or not is_instance_valid(_tooltip_popup):
		return
	_show_tooltip()

func _build_tooltip() -> Control:
	var panel := PanelContainer.new()
	panel.top_level = true
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(TOOLTIP_WIDTH, 0.0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.055, 0.05, 0.94)
	style.border_color = Color(1.0, 1.0, 1.0, 0.72)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.content_margin_left = 10
	style.content_margin_top = 8
	style.content_margin_right = 10
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.add_child(box)

	var title := Label.new()
	title.text = "Satiety %d/%d" % [GameState.get_satiety_points(), GameState.get_satiety_target_points()]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.custom_minimum_size = Vector2(0.0, 0.0)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_font_size_override("font_size", 16)
	box.add_child(title)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(TOOLTIP_WIDTH - 20.0, 1.0)
	divider.color = Color(1.0, 1.0, 1.0, 0.72)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(divider)

	var reward := Label.new()
	reward.text = "Reward: %s" % GameState.get_satiety_reward_text()
	reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reward.custom_minimum_size = Vector2(TOOLTIP_WIDTH - 20.0, 0.0)
	reward.add_theme_color_override("font_color", Color.WHITE)
	reward.add_theme_font_size_override("font_size", 13)
	box.add_child(reward)
	return panel

func _update_tooltip_position() -> void:
	if _tooltip_popup == null or not is_instance_valid(_tooltip_popup):
		return
	var viewport_size := get_viewport_rect().size
	var desired := get_viewport().get_mouse_position() + Vector2(18.0, 18.0)
	var tooltip_size := _tooltip_popup.size
	if tooltip_size == Vector2.ZERO:
		tooltip_size = _tooltip_popup.get_combined_minimum_size()
	desired.x = clampf(desired.x, 0.0, maxf(0.0, viewport_size.x - tooltip_size.x - 4.0))
	desired.y = clampf(desired.y, 0.0, maxf(0.0, viewport_size.y - tooltip_size.y - 4.0))
	_tooltip_popup.position = desired
