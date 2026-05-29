extends ColorRect
class_name Creature

# Visible creature actor and drop target. It owns the creature-area backing
# rect, prey-feed acceptance, satiety reward claiming, growth sizing, the
# growth-achieved reward bar, and the satiety tooltip shown on hover.

signal prey_fed(prey_type_id: String, feed_origin_global: Vector2, growth_steps_completed: int)

const UIStandardJiggleData = preload("res://scripts/ui/ui_standard_jiggle.gd")

@export var layout_canvas_path: NodePath

const BODY_COLOR: Color = Color(0.50, 0.08, 0.13, 1.0)
const AREA_COLOR: Color = Color(0.18, 0.08, 0.10, 0.20)
const REWARD_BAR_FRAME_COLOR: Color = Color(0.12, 0.10, 0.09, 0.85)
const REWARD_BAR_FILL_COLOR: Color = Color(0.85, 0.75, 0.20, 1.0)
const REWARD_BAR_TEXT_COLOR: Color = Color(1.0, 1.0, 1.0, 1.0)
const TOOLTIP_WIDTH: float = 220.0
const GROWTH_PER_TIER: float = 1.25
const CREATURE_AREA_WIDTH_FRACTION: float = (2.0 / 3.0) - 0.05
const CREATURE_BASE_AREA_FRACTION: float = 0.10
const REWARD_BAR_SIZE_TO_CREATURE: Vector2 = Vector2(1.73, 0.72)
const REWARD_BAR_FONT_TO_CREATURE_HEIGHT: float = 0.306
const REWARD_BAR_PADDING_TO_HEIGHT: float = 0.053
const REWARD_BAR_JIGGLE_STOPPER: String = "creature_reward_pending"
const REWARD_BAR_MAX_GROWTH_STEPS: int = 3

var _layout_canvas: Control = null
var _area_rect: ColorRect = null
var _reward_bar: Control = null
var _reward_bar_fill: ColorRect = null
var _reward_bar_label: Label = null
var _growth_steps: int = 0
var _tooltip_popup: Control = null
var _creature_hovered: bool = false
var _reward_bar_hovered: bool = false

func _ready() -> void:
	color = BODY_COLOR
	mouse_filter = Control.MOUSE_FILTER_PASS
	_layout_canvas = get_node_or_null(layout_canvas_path) as Control
	_build_area_rect.call_deferred()
	_build_reward_bar.call_deferred()
	_sync_layout()
	gui_input.connect(_on_creature_gui_input)
	mouse_entered.connect(_on_creature_mouse_entered)
	mouse_exited.connect(_on_creature_mouse_exited)
	if not GameState.satiety_changed.is_connected(_on_satiety_changed):
		GameState.satiety_changed.connect(_on_satiety_changed)
	if not GameState.satiety_tier_state_changed.is_connected(_on_satiety_tier_state_changed):
		GameState.satiety_tier_state_changed.connect(_on_satiety_tier_state_changed)
	if not get_viewport().size_changed.is_connected(_sync_layout):
		get_viewport().size_changed.connect(_sync_layout)
	if _layout_canvas != null and not _layout_canvas.resized.is_connected(_sync_layout):
		_layout_canvas.resized.connect(_sync_layout)

func _process(_delta: float) -> void:
	if _tooltip_popup != null and is_instance_valid(_tooltip_popup):
		_update_tooltip_position()

func try_feed_prey(prey: Control) -> bool:
	# Accept only fattened prey whose dragged body overlaps the creature. Satiety
	# gains lock at a full tier until the player claims the growth reward.
	if prey == null or not is_instance_valid(prey):
		return false
	if not _can_accept_prey(prey):
		return false
	var prey_rect := prey.get_global_rect()
	if not get_global_rect().intersects(prey_rect) and not get_global_rect().has_point(prey_rect.get_center()):
		return false

	var prey_type_id := String(prey.get("prey_type_id"))
	GameState.add_creature_satiety_from_prey(prey_type_id)
	prey_fed.emit(prey_type_id, get_global_rect().get_center(), _growth_steps)
	_refresh_tooltip()
	return true

func dev_fill_to_next_satiety_tier() -> void:
	# Debug helper for the test button: add exactly the points needed to make the
	# current creature satiety tier pending, without claiming the growth reward.
	if GameState.is_satiety_all_complete():
		return
	var needed_points: int = maxi(0, GameState.get_satiety_target_points() - GameState.get_satiety_points())
	if needed_points <= 0:
		return
	GameState.add_creature_satiety_points(needed_points)
	_refresh_tooltip()

func _can_accept_prey(prey: Control) -> bool:
	if prey == null or not is_instance_valid(prey):
		return false
	if prey.has_method("is_feed_full"):
		return bool(prey.call("is_feed_full"))
	return false

func _build_area_rect() -> void:
	# Build the creature-area backing rect: a fixed bounds region that is distinct
	# from the visible creature body. The body is a separate, smaller node that
	# lives and grows inside this rect (see _sync_layout); the area itself never
	# resizes with growth.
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

func _build_reward_bar() -> void:
	if _reward_bar != null and is_instance_valid(_reward_bar):
		return
	var parent_control := get_parent() as Control
	if parent_control == null:
		return

	_reward_bar = Control.new()
	_reward_bar.name = "CreatureRewardBar"
	_reward_bar.custom_minimum_size = _get_reward_bar_size()
	_reward_bar.size = _get_reward_bar_size()
	_reward_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_reward_bar.visible = false
	parent_control.add_child(_reward_bar)
	parent_control.move_child(_reward_bar, get_index() + 1)
	_reward_bar.mouse_entered.connect(_on_reward_bar_mouse_entered)
	_reward_bar.mouse_exited.connect(_on_reward_bar_mouse_exited)
	_reward_bar.gui_input.connect(_on_reward_bar_gui_input)

	var frame := ColorRect.new()
	frame.name = "Frame"
	frame.color = REWARD_BAR_FRAME_COLOR
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reward_bar.add_child(frame)

	_reward_bar_fill = ColorRect.new()
	_reward_bar_fill.name = "Fill"
	_reward_bar_fill.color = REWARD_BAR_FILL_COLOR
	_reward_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward_bar.add_child(_reward_bar_fill)

	_reward_bar_label = Label.new()
	_reward_bar_label.name = "Label"
	_reward_bar_label.text = "GROWTH ACHIEVED"
	_reward_bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward_bar_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_reward_bar_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward_bar_label.add_theme_color_override("font_color", REWARD_BAR_TEXT_COLOR)
	_reward_bar_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
	_reward_bar_label.add_theme_constant_override("shadow_offset_x", 0)
	_reward_bar_label.add_theme_constant_override("shadow_offset_y", 0)
	_reward_bar_label.add_theme_font_size_override("font_size", _get_reward_bar_font_size())
	_reward_bar_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reward_bar.add_child(_reward_bar_label)

	_ensure_reward_bar_jiggle()
	_sync_reward_bar_layout()
	_sync_reward_bar_state()

func _sync_layout() -> void:
	# The creature area is a fixed bounds region; the visible body is a separate,
	# smaller rect sized as a fraction of the area. Anchor the area's top edge to
	# the UI gutter, then grow the body up and left from a fixed bottom-right point
	# inside that area. The body scales with growth but always stays within the
	# area bounds across the full satiety-tier range.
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
	_sync_reward_bar_layout()

func get_creature_area_rect() -> Rect2:
	if _area_rect != null and is_instance_valid(_area_rect):
		return _area_rect.get_global_rect()

	var canvas := _layout_canvas
	if canvas == null or not is_instance_valid(canvas):
		canvas = get_parent() as Control
	if canvas == null:
		return Rect2()

	var margin: float = float(GameState.UI_MARGIN_PX)
	var canvas_rect := canvas.get_global_rect()
	var area_size := Vector2(canvas_rect.size.x * CREATURE_AREA_WIDTH_FRACTION, canvas_rect.size.y * 0.50)
	var area_position := canvas_rect.position + Vector2((canvas_rect.size.x - area_size.x) * 0.5, margin)
	return Rect2(area_position, area_size)

func _sync_reward_bar_layout() -> void:
	if _reward_bar == null or not is_instance_valid(_reward_bar):
		return
	var reward_bar_size := _get_reward_bar_size()
	var reward_bar_padding := _get_reward_bar_padding()
	_reward_bar.custom_minimum_size = reward_bar_size
	_reward_bar.size = reward_bar_size
	_reward_bar.position = Vector2(
		position.x + (size.x - reward_bar_size.x) * 0.5,
		position.y - reward_bar_size.y - float(GameState.UI_MARGIN_PX)
	)
	if _reward_bar_fill != null and is_instance_valid(_reward_bar_fill):
		_reward_bar_fill.position = Vector2(reward_bar_padding, reward_bar_padding)
		_reward_bar_fill.size = reward_bar_size - Vector2(reward_bar_padding * 2.0, reward_bar_padding * 2.0)
	if _reward_bar_label != null and is_instance_valid(_reward_bar_label):
		_reward_bar_label.add_theme_font_size_override("font_size", _get_reward_bar_font_size())
		_reward_bar_label.offset_left = 0.0
		_reward_bar_label.offset_top = 0.0
		_reward_bar_label.offset_right = 0.0
		_reward_bar_label.offset_bottom = 0.0
	var helper := _reward_bar.get_node_or_null("UIStandardJiggle")
	if helper != null and helper.has_method("set_tilt_profile"):
		helper.set_tilt_profile(_get_reward_bar_tilt_profile())

func _sync_reward_bar_state() -> void:
	# The reward bar is only visible while growth is pending. Hovering either the
	# creature or the bar pauses the breadcrumb jiggle until the mouse leaves.
	if _reward_bar == null or not is_instance_valid(_reward_bar):
		return
	_sync_reward_bar_layout()
	var is_pending := GameState.is_satiety_tier_full()
	_reward_bar.visible = is_pending
	if not is_pending:
		_stop_reward_bar_jiggle()
		return
	if _creature_hovered or _reward_bar_hovered:
		_stop_reward_bar_jiggle()
	else:
		_start_reward_bar_jiggle()

func _ensure_reward_bar_jiggle() -> Node:
	if _reward_bar == null or not is_instance_valid(_reward_bar):
		return null
	var helper := _reward_bar.get_node_or_null("UIStandardJiggle")
	if helper == null:
		helper = UIStandardJiggleData.new()
		helper.name = "UIStandardJiggle"
		_reward_bar.add_child(helper)
		helper.apply_to_control(_reward_bar, _get_reward_bar_tilt_profile())
	elif helper.has_method("set_tilt_profile"):
		helper.set_tilt_profile(_get_reward_bar_tilt_profile())
	return helper

func _get_reward_bar_size() -> Vector2:
	var basis_size := _get_reward_bar_basis_size()
	return Vector2(
		maxf(1.0, basis_size.x * REWARD_BAR_SIZE_TO_CREATURE.x),
		maxf(1.0, basis_size.y * REWARD_BAR_SIZE_TO_CREATURE.y)
	)

func _get_reward_bar_padding() -> float:
	return maxf(1.0, _get_reward_bar_size().y * REWARD_BAR_PADDING_TO_HEIGHT)

func _get_reward_bar_font_size() -> int:
	return maxi(1, roundi(_get_reward_bar_basis_size().y * REWARD_BAR_FONT_TO_CREATURE_HEIGHT))

func _get_reward_bar_tilt_profile() -> StringName:
	if _get_reward_bar_size().x >= 334.0:
		return GameState.HOVER_BOUNCE_TILT_PROFILE_BIG
	return GameState.HOVER_BOUNCE_TILT_PROFILE_DEFAULT

func _get_reward_bar_basis_size() -> Vector2:
	# Keep the bar proportional to the creature until tier 4 completion, then
	# cap its visual size so later creature growth does not overwhelm the screen.
	if _growth_steps <= REWARD_BAR_MAX_GROWTH_STEPS:
		return size
	var over_cap_steps: int = _growth_steps - REWARD_BAR_MAX_GROWTH_STEPS
	return size / pow(GROWTH_PER_TIER, float(over_cap_steps))

func _start_reward_bar_jiggle() -> void:
	var helper := _ensure_reward_bar_jiggle()
	if helper != null and helper.has_method("start_jiggle"):
		helper.start_jiggle(REWARD_BAR_JIGGLE_STOPPER)

func _stop_reward_bar_jiggle() -> void:
	if _reward_bar == null or not is_instance_valid(_reward_bar):
		return
	var helper := _reward_bar.get_node_or_null("UIStandardJiggle")
	if helper != null and helper.has_method("stop_jiggle"):
		helper.stop_jiggle(REWARD_BAR_JIGGLE_STOPPER)

func _claim_pending_growth_reward() -> void:
	# Claiming the pending tier applies the GameState reward and advances the
	# creature's compounding growth step in one click.
	if not GameState.is_satiety_tier_full():
		return
	if GameState.claim_satiety_tier_reward():
		_growth_steps += 1
		_sync_layout()
		_sync_reward_bar_state()
		_refresh_tooltip()

func _on_creature_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_claim_pending_growth_reward()
			accept_event()

func _on_reward_bar_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_claim_pending_growth_reward()
			accept_event()

func _on_creature_mouse_entered() -> void:
	_creature_hovered = true
	_stop_reward_bar_jiggle()
	_show_tooltip()

func _on_creature_mouse_exited() -> void:
	_creature_hovered = false
	if not _reward_bar_hovered:
		_hide_tooltip()
	_sync_reward_bar_state()

func _on_reward_bar_mouse_entered() -> void:
	_reward_bar_hovered = true
	_stop_reward_bar_jiggle()
	_show_tooltip()

func _on_reward_bar_mouse_exited() -> void:
	_reward_bar_hovered = false
	if not _creature_hovered:
		_hide_tooltip()
	_sync_reward_bar_state()

func _on_satiety_changed(_new_amount: int, _delta: int) -> void:
	_refresh_tooltip()
	_sync_reward_bar_state()

func _on_satiety_tier_state_changed() -> void:
	_refresh_tooltip()
	_sync_reward_bar_state()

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
