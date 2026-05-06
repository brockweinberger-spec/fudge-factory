extends Button
class_name UpgradeTreeNodeWidget

signal node_pressed(node_id: String)
signal node_track_requested(node_id: String)
signal node_hovered(node_id: String)

const UIStandardJiggleData = preload("res://scripts/ui/ui_standard_jiggle.gd")

const DEFAULT_BORDER_COLOR: Color = Color(1.0, 1.0, 1.0, 0.90)
const TEXT_COLOR: Color = Color(1.0, 1.0, 1.0, 1.0)
const PRESSED_TEXT_COLOR: Color = Color(0.92, 0.92, 0.92, 1.0)
const TOOLTIP_PLAYER_BG: Color = Color(0.10, 0.10, 0.12, 0.96)
const TOOLTIP_PLAYER_BORDER: Color = Color(0.92, 0.92, 0.92, 0.95)
const TOOLTIP_DEV_BG: Color = Color(0.06, 0.06, 0.07, 0.96)
const TOOLTIP_DEV_BORDER: Color = Color(0.35, 0.70, 1.0, 0.95)
const TOOLTIP_HEADER_COLOR: Color = Color(0.86, 0.90, 0.98, 1.0)
const TOOLTIP_BODY_COLOR: Color = Color(0.96, 0.96, 0.96, 1.0)
const TOOLTIP_X_OFFSET: float = 16.0
const TOOLTIP_SCREEN_MARGIN: float = 8.0
const TRACK_PROMPT_NONE: String = "none"
const TRACK_PROMPT_AVAILABLE: String = "available"
const TRACK_PROMPT_UNAVAILABLE: String = "unavailable"
const TRACK_PROMPT_TRACKED: String = "tracked"
const TRACK_PROMPT_TEXT: String = "Right click to track"
const TRACK_PROMPT_TRACKED_TEXT: String = "Tracked"
const TRACK_PROMPT_FONT_SIZE: int = 13
const TRACK_PROMPT_IDLE_BG: Color = Color(0.10, 0.10, 0.12, 0.18)
const TRACK_PROMPT_IDLE_BORDER: Color = Color(0.90, 0.80, 1.0, 0.95)
const TRACK_PROMPT_DISABLED_BORDER: Color = Color(0.90, 0.80, 1.0, 0.45)
const TRACK_JIGGLE_STOPPER_KEY: String = "tracked_upgrade_node"
const TRACK_PROMPT_JIGGLE_STOPPER_KEY: String = "track_prompt_not_button"
const HOVER_TWEEN_TO_OVERSHOOT_SECONDS: float = 0.075
const HOVER_TWEEN_TO_SETTLE_SECONDS: float = 0.090
const HOVER_Z_INDEX: int = 50

var _node_id: String = ""
var _player_title_text: String = ""
var _player_tooltip_text: String = ""
var _dev_tooltip_text: String = ""
var _track_prompt_state: String = TRACK_PROMPT_NONE
var _should_jiggle_track_prompt: bool = false
var _track_prompt_jiggle_generation: int = 0
var _track_prompt_jiggle_last_generation_played: int = 0
var _tooltip_popup: Control = null
var _is_hovering: bool = false
var _hover_tween: Tween = null
var _rotation_tween: Tween = null
var _base_fill_ratio: Vector2 = Vector2.ONE
var _hover_fill_ratio: Vector2 = Vector2.ONE
var _hover_overshoot_fill_ratio: Vector2 = Vector2.ONE
var _base_scale: Vector2 = Vector2.ONE
var _hover_scale: Vector2 = Vector2.ONE
var _hover_overshoot_scale: Vector2 = Vector2.ONE
var _leave_undershoot_scale: Vector2 = Vector2.ONE
var _border_color: Color = DEFAULT_BORDER_COLOR

func _ready() -> void:
	# Mouse-first UI only. We do not participate in keyboard focus navigation.
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	alignment = HORIZONTAL_ALIGNMENT_CENTER

	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)
	if not mouse_entered.is_connected(_on_mouse_entered):
		mouse_entered.connect(_on_mouse_entered)
	if not mouse_exited.is_connected(_on_mouse_exited):
		mouse_exited.connect(_on_mouse_exited)
	if not gui_input.is_connected(_on_gui_input):
		gui_input.connect(_on_gui_input)

func configure(
	node_id: String,
	title: String,
	fill_color: Color,
	border_color: Color,
	in_size: Vector2,
	base_fill_ratio: Vector2,
	hover_fill_ratio: Vector2,
	hover_overshoot_fill_ratio: Vector2,
	player_tooltip_text: String,
	dev_tooltip_text: String,
	track_prompt_state: String = TRACK_PROMPT_NONE,
	should_jiggle_track_prompt: bool = false,
	track_prompt_jiggle_generation: int = 0
) -> void:
	_node_id = node_id
	_player_title_text = title if title != "" else node_id
	_border_color = border_color
	_base_fill_ratio = base_fill_ratio
	_hover_fill_ratio = hover_fill_ratio
	_hover_overshoot_fill_ratio = hover_overshoot_fill_ratio
	_player_tooltip_text = player_tooltip_text
	_dev_tooltip_text = dev_tooltip_text
	_track_prompt_state = track_prompt_state
	_should_jiggle_track_prompt = should_jiggle_track_prompt
	_track_prompt_jiggle_generation = track_prompt_jiggle_generation
	var should_preserve_hover_visual := _is_hovering
	var preserved_hover_scale := scale
	var preserved_hover_rotation := rotation
	var preserved_hover_z_index := z_index

	# Nodes are now compact grid markers, not text buttons.
	# Player-facing naming lives in the tooltip instead.
	text = ""
	# Built-in Godot tooltips are not used here; we render and position our own
	# floating tooltip so its top edge can align exactly with the mouse.
	tooltip_text = ""

	custom_minimum_size = in_size
	size = in_size
	pivot_offset = in_size * 0.5

	_rebuild_hover_scales()
	scale = _base_scale
	rotation = 0.0
	z_index = 0

	add_theme_color_override("font_color", TEXT_COLOR)
	add_theme_color_override("font_hover_color", TEXT_COLOR)
	add_theme_color_override("font_pressed_color", PRESSED_TEXT_COLOR)
	add_theme_color_override("font_focus_color", TEXT_COLOR)
	add_theme_color_override("font_disabled_color", TEXT_COLOR)

	_apply_styles(fill_color)

	# Tracking refreshes reconfigure hovered nodes without another mouse_entered
	# signal, so rebuild hover-only presentation that configure normally resets.
	if _tooltip_popup != null and is_instance_valid(_tooltip_popup):
		_tooltip_popup.queue_free()
		_tooltip_popup = null
	if should_preserve_hover_visual:
		_ensure_tooltip_popup()
		_update_tooltip_popup_position()

	if _hover_tween != null and is_instance_valid(_hover_tween):
		_hover_tween.kill()
	_hover_tween = null
	if _rotation_tween != null and is_instance_valid(_rotation_tween):
		_rotation_tween.kill()
	_rotation_tween = null
	if should_preserve_hover_visual:
		scale = preserved_hover_scale
		rotation = preserved_hover_rotation
		z_index = preserved_hover_z_index
	else:
		rotation = 0.0

func _apply_styles(fill_color: Color) -> void:
	add_theme_stylebox_override("normal", _make_style(fill_color))
	add_theme_stylebox_override("hover", _make_style(fill_color.lightened(0.06)))
	add_theme_stylebox_override("pressed", _make_style(fill_color.darkened(0.10)))
	add_theme_stylebox_override("focus", _make_style(fill_color))

func set_face_color(fill_color: Color) -> void:
	# Lets the tree view pulse a tracked node's face without reconfiguring the
	# whole widget, preserving hover transforms and tooltip state.
	_apply_styles(fill_color)

func _make_style(fill_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill_color

	style.border_color = _border_color
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3

	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_right = 8
	style.corner_radius_bottom_left = 8

	style.content_margin_left = 0
	style.content_margin_top = 0
	style.content_margin_right = 0
	style.content_margin_bottom = 0
	return style

func _rebuild_hover_scales() -> void:
	# Converts authored fill ratios into scale factors relative to the current
	# base node size. Example with base=0.60:
	# - hover target 1.00 -> scale 1.666...
	# - overshoot 1.10 -> scale 1.833...
	# - leave undershoot 0.50 -> scale 0.833...
	#
	# Using scale instead of changing rect size keeps the node visually centered
	# on its authored anchor while animating.
	var base_x: float = maxf(_base_fill_ratio.x, 0.01)
	var base_y: float = maxf(_base_fill_ratio.y, 0.01)

	var hover_x: float = maxf(_hover_fill_ratio.x, 0.01)
	var hover_y: float = maxf(_hover_fill_ratio.y, 0.01)
	var overshoot_x: float = maxf(_hover_overshoot_fill_ratio.x, hover_x)
	var overshoot_y: float = maxf(_hover_overshoot_fill_ratio.y, hover_y)

	var overshoot_delta_x: float = overshoot_x - hover_x
	var overshoot_delta_y: float = overshoot_y - hover_y
	var leave_under_x: float = maxf(0.05, base_x - overshoot_delta_x)
	var leave_under_y: float = maxf(0.05, base_y - overshoot_delta_y)

	_base_scale = Vector2.ONE
	_hover_scale = Vector2(hover_x / base_x, hover_y / base_y)
	_hover_overshoot_scale = Vector2(overshoot_x / base_x, overshoot_y / base_y)
	_leave_undershoot_scale = Vector2(leave_under_x / base_x, leave_under_y / base_y)

func _create_tooltip_popup() -> Control:
	var root := VBoxContainer.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation", 6)
	root.custom_minimum_size = Vector2(360, 0)
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	root.top_level = true
	# Draw above the upgrades modal overlay, which uses an absolute z_index
	# near CANVAS_ITEM_Z_MAX. A relative z_index here would be added to the
	# parent's 0 and lose to the overlay's absolute value.
	root.z_as_relative = false
	root.z_index = RenderingServer.CANVAS_ITEM_Z_MAX

	if _player_tooltip_text != "":
		root.add_child(_make_tooltip_panel(
			"",
			_player_title_text,
			_player_tooltip_text,
			TOOLTIP_PLAYER_BG,
			TOOLTIP_PLAYER_BORDER,
			_track_prompt_state,
			_should_jiggle_track_prompt
		))

	if _dev_tooltip_text != "":
		root.add_child(_make_tooltip_panel(
			"Dev",
			"",
			_dev_tooltip_text,
			TOOLTIP_DEV_BG,
			TOOLTIP_DEV_BORDER
		))

	return root

func _make_tooltip_panel(
	header_text: String,
	title_text: String,
	body_text: String,
	bg_color: Color,
	border_color: Color,
	track_prompt_state: String = TRACK_PROMPT_NONE,
	should_jiggle_track_prompt: bool = false
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_tooltip_panel_style(bg_color, border_color))

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	margin.add_child(vbox)

	if header_text.strip_edges() != "":
		var header := Label.new()
		header.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header.text = header_text
		header.add_theme_font_size_override("font_size", 11)
		header.add_theme_color_override("font_color", TOOLTIP_HEADER_COLOR)
		vbox.add_child(header)

	if title_text.strip_edges() != "":
		var title := Label.new()
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.text = title_text
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.add_theme_font_size_override("font_size", 14)
		title.add_theme_color_override("font_color", TOOLTIP_BODY_COLOR)
		vbox.add_child(title)

		var underline := ColorRect.new()
		underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		underline.custom_minimum_size = Vector2(0, 1)
		underline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		underline.color = TOOLTIP_BODY_COLOR
		vbox.add_child(underline)

	_add_tooltip_body_content(vbox, body_text, track_prompt_state, should_jiggle_track_prompt)

	return panel

func _add_tooltip_body_content(
	vbox: VBoxContainer,
	body_text: String,
	track_prompt_state: String,
	should_jiggle_track_prompt: bool
) -> void:
	# Player upgrade tooltips reserve the final body row for the tracking cue so
	# the instructional button sits beside the bottom-most text line.
	var should_show_track_prompt := track_prompt_state != TRACK_PROMPT_NONE
	if not should_show_track_prompt:
		vbox.add_child(_make_tooltip_body_label(body_text))
		return

	var body_lines: Array[String] = []
	for line in body_text.split("\n"):
		body_lines.append(String(line))
	var final_line := ""
	if body_lines.size() > 0:
		final_line = String(body_lines[body_lines.size() - 1])
		body_lines.remove_at(body_lines.size() - 1)

	var leading_text := "\n".join(body_lines)
	if leading_text != "":
		vbox.add_child(_make_tooltip_body_label(leading_text))

	var bottom_row := HBoxContainer.new()
	bottom_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_row.add_theme_constant_override("separation", 8)
	vbox.add_child(bottom_row)

	var final_label := _make_tooltip_body_label(final_line)
	final_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_row.add_child(final_label)

	bottom_row.add_child(_make_track_prompt_button(track_prompt_state, should_jiggle_track_prompt))

func _make_tooltip_body_label(body_text: String) -> Label:
	var body := Label.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.text = body_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 13)
	body.add_theme_color_override("font_color", TOOLTIP_BODY_COLOR)
	return body

func _make_track_prompt_button(track_prompt_state: String, should_jiggle_track_prompt: bool) -> Button:
	var track_button := Button.new()
	track_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track_button.focus_mode = Control.FOCUS_NONE
	var display_text := TRACK_PROMPT_TRACKED_TEXT if track_prompt_state == TRACK_PROMPT_TRACKED else TRACK_PROMPT_TEXT
	track_button.text = TRACK_PROMPT_TEXT
	track_button.disabled = track_prompt_state == TRACK_PROMPT_UNAVAILABLE
	track_button.add_theme_font_size_override("font_size", TRACK_PROMPT_FONT_SIZE)
	_apply_track_prompt_base_style(track_button)
	if track_prompt_state == TRACK_PROMPT_TRACKED:
		_apply_track_prompt_tracked_style(track_button)
	# Keep the prompt outline stable when the tracked state swaps in shorter text.
	var inactive_prompt_width := track_button.get_combined_minimum_size().x
	track_button.text = display_text
	track_button.custom_minimum_size = Vector2(
		maxf(inactive_prompt_width, track_button.get_combined_minimum_size().x),
		0.0
	)
	_try_start_track_prompt_button_jiggle(track_button, should_jiggle_track_prompt)
	return track_button

func _try_start_track_prompt_button_jiggle(track_button: Button, should_jiggle_track_prompt: bool) -> void:
	# Plays one standard breadcrumb sequence on eligible track prompts. The node
	# remembers the generation so rebuilding a tooltip does not repeat the same
	# cue until the tree view arms the next 90-second generation.
	if not should_jiggle_track_prompt:
		return
	if _track_prompt_jiggle_generation <= _track_prompt_jiggle_last_generation_played:
		return
	_track_prompt_jiggle_last_generation_played = _track_prompt_jiggle_generation

	var helper := UIStandardJiggleData.new()
	helper.name = "TrackPromptJiggle"
	track_button.add_child(helper)
	helper.apply_to_control(track_button, GameState.HOVER_BOUNCE_TILT_PROFILE_DEFAULT)
	helper.start_jiggle(TRACK_PROMPT_JIGGLE_STOPPER_KEY)

	var tree := get_tree()
	if tree == null:
		return
	var one_sequence_seconds: float = UIStandardJiggleData.PER_TILT_SECONDS * 5.0
	var timer := tree.create_timer(one_sequence_seconds)
	timer.timeout.connect(func() -> void:
		if helper != null and is_instance_valid(helper):
			helper.stop_jiggle(TRACK_PROMPT_JIGGLE_STOPPER_KEY)
	)

func _apply_track_prompt_base_style(track_button: Button) -> void:
	# Tooltip tracking prompts are informational controls, so every state gets
	# an explicit compact outline instead of falling back to the default theme.
	track_button.add_theme_stylebox_override("normal", _make_track_prompt_style(TRACK_PROMPT_IDLE_BG, TRACK_PROMPT_IDLE_BORDER))
	track_button.add_theme_stylebox_override("hover", _make_track_prompt_style(TRACK_PROMPT_IDLE_BG.lightened(0.10), TRACK_PROMPT_IDLE_BORDER))
	track_button.add_theme_stylebox_override("pressed", _make_track_prompt_style(TRACK_PROMPT_IDLE_BG.darkened(0.10), TRACK_PROMPT_IDLE_BORDER))
	track_button.add_theme_stylebox_override("focus", _make_track_prompt_style(TRACK_PROMPT_IDLE_BG, TRACK_PROMPT_IDLE_BORDER))
	track_button.add_theme_stylebox_override("disabled", _make_track_prompt_style(Color(0.0, 0.0, 0.0, 0.0), TRACK_PROMPT_DISABLED_BORDER))
	track_button.add_theme_color_override("font_color", TOOLTIP_BODY_COLOR)
	track_button.add_theme_color_override("font_hover_color", TOOLTIP_BODY_COLOR)
	track_button.add_theme_color_override("font_pressed_color", TOOLTIP_BODY_COLOR)
	track_button.add_theme_color_override("font_focus_color", TOOLTIP_BODY_COLOR)
	track_button.add_theme_color_override("font_disabled_color", TOOLTIP_BODY_COLOR.darkened(0.35))

func _apply_track_prompt_tracked_style(track_button: Button) -> void:
	# The tracked state needs to stand apart from the regular enabled/disabled
	# button colors, so it gets a compact purple override.
	var tracked_color := GameState.tracked_upgrade_purple_color
	track_button.add_theme_stylebox_override("normal", _make_track_prompt_style(tracked_color, TRACK_PROMPT_IDLE_BORDER))
	track_button.add_theme_stylebox_override("hover", _make_track_prompt_style(tracked_color.lightened(0.08), TRACK_PROMPT_IDLE_BORDER))
	track_button.add_theme_stylebox_override("pressed", _make_track_prompt_style(tracked_color.darkened(0.10), TRACK_PROMPT_IDLE_BORDER))
	track_button.add_theme_stylebox_override("focus", _make_track_prompt_style(tracked_color, TRACK_PROMPT_IDLE_BORDER))
	track_button.add_theme_color_override("font_color", TOOLTIP_BODY_COLOR)
	track_button.add_theme_color_override("font_hover_color", TOOLTIP_BODY_COLOR)
	track_button.add_theme_color_override("font_pressed_color", TOOLTIP_BODY_COLOR)

func _make_track_prompt_style(fill_color: Color, border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill_color
	style.border_color = border_color
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_right = 4
	style.corner_radius_bottom_left = 4
	style.content_margin_left = 8
	style.content_margin_top = 3
	style.content_margin_right = 8
	style.content_margin_bottom = 3
	return style

func _make_tooltip_panel_style(bg_color: Color, border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_right = 8
	style.corner_radius_bottom_left = 8
	return style

func _on_mouse_entered() -> void:
	_is_hovering = true
	emit_signal("node_hovered", _node_id)
	_ensure_tooltip_popup()
	_update_tooltip_popup_position()
	_play_hover_enter_animation()
	set_process(true)

func _on_mouse_exited() -> void:
	_is_hovering = false
	_hide_tooltip_popup()
	_play_hover_exit_animation()
	set_process(false)

func _process(_delta: float) -> void:
	if not _is_hovering:
		return
	_update_tooltip_popup_position()

func _ensure_tooltip_popup() -> void:
	if _player_tooltip_text == "" and _dev_tooltip_text == "":
		return
	if _tooltip_popup != null and is_instance_valid(_tooltip_popup):
		return

	_tooltip_popup = _create_tooltip_popup()
	var host: Node = get_tree().current_scene
	if host == null:
		host = self
	host.add_child(_tooltip_popup)

func _hide_tooltip_popup() -> void:
	if _tooltip_popup != null and is_instance_valid(_tooltip_popup):
		_tooltip_popup.queue_free()
	_tooltip_popup = null

func _update_tooltip_popup_position() -> void:
	if _tooltip_popup == null or not is_instance_valid(_tooltip_popup):
		return

	# Force a valid minimum-size calculation before positioning.
	_tooltip_popup.reset_size()
	var tooltip_size: Vector2 = _tooltip_popup.get_combined_minimum_size()
	if tooltip_size.x <= 0.0 or tooltip_size.y <= 0.0:
		return

	var viewport_rect: Rect2 = get_viewport_rect()
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()

	# Desired behavior:
	# - tooltip starts slightly to the right of the cursor
	# - top edge of the top tooltip box aligns with mouse Y
	var target_pos := mouse_pos + Vector2(TOOLTIP_X_OFFSET, 0.0)

	var max_x := viewport_rect.size.x - tooltip_size.x - TOOLTIP_SCREEN_MARGIN
	var max_y := viewport_rect.size.y - tooltip_size.y - TOOLTIP_SCREEN_MARGIN

	target_pos.x = clampf(target_pos.x, TOOLTIP_SCREEN_MARGIN, max_x)
	target_pos.y = clampf(target_pos.y, TOOLTIP_SCREEN_MARGIN, max_y)

	_tooltip_popup.global_position = target_pos

func _on_pressed() -> void:
	emit_signal("node_pressed", _node_id)

func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_RIGHT:
			emit_signal("node_track_requested", _node_id)
			accept_event()

func _exit_tree() -> void:
	_hide_tooltip_popup()
	_kill_hover_tweens()

func _play_hover_enter_animation() -> void:
	_kill_hover_tweens()
	_pause_tracking_jiggle_for_hover()

	z_index = HOVER_Z_INDEX
	var total_enter_seconds: float = HOVER_TWEEN_TO_OVERSHOOT_SECONDS + HOVER_TWEEN_TO_SETTLE_SECONDS
	var target_rotation: float = GameState.get_random_hover_bounce_tilt_radians(
		GameState.HOVER_BOUNCE_TILT_PROFILE_SMALL
	)

	_hover_tween = create_tween()
	_hover_tween.set_trans(Tween.TRANS_BACK)
	_hover_tween.set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(self, "scale", _hover_overshoot_scale, HOVER_TWEEN_TO_OVERSHOOT_SECONDS)
	_hover_tween.tween_property(self, "scale", _hover_scale, HOVER_TWEEN_TO_SETTLE_SECONDS)

	# Upgrade nodes use their own hover scale math, but share the same authored
	# random-tilt language as the rest of the game's hover-bounce UI.
	_rotation_tween = create_tween()
	_rotation_tween.set_trans(Tween.TRANS_BACK)
	_rotation_tween.set_ease(Tween.EASE_OUT)
	_rotation_tween.tween_property(self, "rotation", target_rotation, total_enter_seconds)

func _play_hover_exit_animation() -> void:
	_kill_hover_tweens()
	var total_exit_seconds: float = HOVER_TWEEN_TO_OVERSHOOT_SECONDS + HOVER_TWEEN_TO_SETTLE_SECONDS

	_hover_tween = create_tween()
	_hover_tween.set_trans(Tween.TRANS_BACK)
	_hover_tween.set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(self, "scale", _leave_undershoot_scale, HOVER_TWEEN_TO_OVERSHOOT_SECONDS)
	_hover_tween.tween_property(self, "scale", _base_scale, HOVER_TWEEN_TO_SETTLE_SECONDS)
	_hover_tween.finished.connect(_on_hover_exit_animation_finished)

	_rotation_tween = create_tween()
	_rotation_tween.set_trans(Tween.TRANS_BACK)
	_rotation_tween.set_ease(Tween.EASE_OUT)
	_rotation_tween.tween_property(self, "rotation", 0.0, total_exit_seconds)

func _on_hover_exit_animation_finished() -> void:
	if _is_hovering:
		return
	z_index = 0
	_resume_tracking_jiggle_after_hover()

func _kill_hover_tweens() -> void:
	# Scale and rotation are driven by separate tweens so re-hovering can swap
	# directions instantly without leaving the node half-tilted.
	if _hover_tween != null and is_instance_valid(_hover_tween):
		_hover_tween.kill()
	_hover_tween = null
	if _rotation_tween != null and is_instance_valid(_rotation_tween):
		_rotation_tween.kill()
	_rotation_tween = null

func start_tracking_jiggle() -> void:
	var helper := _ensure_tracking_jiggle()
	if helper == null:
		return
	helper.start_jiggle(TRACK_JIGGLE_STOPPER_KEY)

func stop_tracking_jiggle() -> void:
	var helper := get_node_or_null("UIStandardJiggle")
	if helper == null:
		return
	helper.stop_jiggle(TRACK_JIGGLE_STOPPER_KEY)

func _pause_tracking_jiggle_for_hover() -> void:
	var helper := get_node_or_null("UIStandardJiggle")
	if helper == null or not helper.has_method("pause_for_hover"):
		return
	helper.pause_for_hover()

func _resume_tracking_jiggle_after_hover() -> void:
	var helper := get_node_or_null("UIStandardJiggle")
	if helper == null or not helper.has_method("resume_after_hover"):
		return
	helper.resume_after_hover()

func _ensure_tracking_jiggle() -> Node:
	# Upgrade nodes use a dedicated breadcrumb profile so their tracked reminder
	# jiggle can be tuned independently from hover tilt and regular HUD jiggles.
	var helper := get_node_or_null("UIStandardJiggle")
	if helper == null:
		helper = UIStandardJiggleData.new()
		helper.name = "UIStandardJiggle"
		add_child(helper)
		helper.apply_to_control(self, GameState.HOVER_BOUNCE_TILT_PROFILE_EXTRA_SMALL)
	elif helper.has_method("set_tilt_profile"):
		helper.set_tilt_profile(GameState.HOVER_BOUNCE_TILT_PROFILE_EXTRA_SMALL)
	return helper
