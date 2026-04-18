extends ColorRect

const UIStandardIncreasePulseData = preload("res://scripts/ui/ui_standard_increase_pulse.gd")

# This signal tells the outside world "this door was clicked"
signal knocked(door_id: int)

# Each door will get a unique id from the outside
@export var door_id: int = 0

const KNOCK_BAR_WIDTH_RATIO: float = 0.80
const KNOCK_BAR_TOP_RATIO: float = 0.20
const KNOCK_BAR_HEIGHT_RATIO: float = 0.08 # Provisional; bar height was not specified.
const KNOCK_BAR_MIN_HEIGHT: float = 20.0
const KNOCK_BAR_SIDE_PADDING: float = 2.0
const KNOCK_BAR_VERTICAL_PADDING: float = 2.0

const KNOCK_BAR_FRAME_COLOR: Color = Color(0.12, 0.10, 0.09, 0.85)
const KNOCK_BAR_FILL_GREEN: Color = Color(0.18, 0.72, 0.22, 1.0)
const KNOCK_BAR_TEXT_COLOR: Color = Color(1, 1, 1, 1)

@onready var _knock_bar_root: Control = $KnockBarRoot
@onready var _knock_bar_frame: ColorRect = $KnockBarRoot/KnockBarFrame
@onready var _knock_bar_fill: ColorRect = $KnockBarRoot/KnockBarFill
@onready var _knock_bar_label: Label = $KnockBarRoot/KnockBarLabel

var _displayed_knock_fraction: float = 0.0
var _knock_fill_tween: Tween = null

func _ready() -> void:
	# Initialize the door-local knock UI shell. It stays hidden until later steps
	# begin feeding it real state from Main/GameState.
	_knock_bar_root.visible = false
	_knock_bar_root.clip_contents = true

	_knock_bar_frame.color = KNOCK_BAR_FRAME_COLOR
	_knock_bar_fill.color = KNOCK_BAR_FILL_GREEN

	_knock_bar_label.text = ""
	_knock_bar_label.visible = true
	_knock_bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_knock_bar_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_knock_bar_label.add_theme_color_override("font_color", KNOCK_BAR_TEXT_COLOR)

	_set_knock_ui_mouse_passthrough()
	_ensure_standard_increase_pulse(_knock_bar_label)
	_layout_knock_ui()
	_apply_knock_fill_fraction()

	if not resized.is_connected(_on_door_resized):
		resized.connect(_on_door_resized)

# Shows or hides the full knock bar overlay.
func set_knock_bar_visible(should_show: bool) -> void:
	_knock_bar_root.visible = should_show

# Updates the displayed bar fill as a 0.0 to 1.0 fraction.
func set_knock_bar_fraction(fraction: float) -> void:
	if _knock_fill_tween != null and is_instance_valid(_knock_fill_tween):
		_knock_fill_tween.kill()
		_knock_fill_tween = null

	_displayed_knock_fraction = clampf(fraction, 0.0, 1.0)
	_apply_knock_fill_fraction()

# Smoothly transitions the displayed fill fraction over real time.
func tween_knock_bar_fraction(target_fraction: float, duration_seconds: float) -> void:
	var clamped_target: float = clampf(target_fraction, 0.0, 1.0)
	var safe_duration: float = maxf(0.0, duration_seconds)

	if _knock_fill_tween != null and is_instance_valid(_knock_fill_tween):
		_knock_fill_tween.kill()
		_knock_fill_tween = null

	if is_zero_approx(safe_duration):
		_displayed_knock_fraction = clamped_target
		_apply_knock_fill_fraction()
		return

	_knock_fill_tween = create_tween()
	_knock_fill_tween.set_trans(Tween.TRANS_SINE)
	_knock_fill_tween.set_ease(Tween.EASE_OUT)
	_knock_fill_tween.tween_method(_set_displayed_knock_fraction_for_tween, _displayed_knock_fraction, clamped_target, safe_duration)
	_knock_fill_tween.finished.connect(_on_knock_fill_tween_finished)

# Lets outside code swap the bar fill color later (green while knocking, brown while producing).
func set_knock_bar_fill_color(fill_color: Color) -> void:
	_knock_bar_fill.color = fill_color

# Updates the overlaid text (later this will be the x/y display).
func set_knock_bar_text(text: String) -> void:
	_knock_bar_label.text = text

# Allows the text to be hidden independently of the bar.
func set_knock_bar_text_visible(should_show: bool) -> void:
	_knock_bar_label.visible = should_show

# Plays the shared non-interactable increase pulse on the x/y label.
func play_knock_bar_text_increase_pulse() -> void:
	var helper := _knock_bar_label.get_node_or_null("UIStandardIncreasePulse")
	if helper == null:
		return
	helper.play()

# Resets the visual shell to its default hidden/empty state.
func reset_knock_bar_visuals() -> void:
	if _knock_fill_tween != null and is_instance_valid(_knock_fill_tween):
		_knock_fill_tween.kill()
		_knock_fill_tween = null

	_displayed_knock_fraction = 0.0
	_knock_bar_root.visible = false
	_knock_bar_fill.color = KNOCK_BAR_FILL_GREEN
	_knock_bar_label.text = ""
	_knock_bar_label.visible = true
	_apply_knock_fill_fraction()

# Keeps the bar positioned relative to the door size instead of hard-coded pixels.
func _layout_knock_ui() -> void:
	var bar_width: float = size.x * KNOCK_BAR_WIDTH_RATIO
	var bar_height: float = maxf(size.y * KNOCK_BAR_HEIGHT_RATIO, KNOCK_BAR_MIN_HEIGHT)
	var bar_x: float = (size.x - bar_width) * 0.5
	var bar_y: float = size.y * KNOCK_BAR_TOP_RATIO

	_knock_bar_root.position = Vector2(bar_x, bar_y)
	_knock_bar_root.size = Vector2(bar_width, bar_height)

	_knock_bar_frame.position = Vector2.ZERO
	_knock_bar_frame.size = _knock_bar_root.size

	_knock_bar_label.position = Vector2.ZERO
	_knock_bar_label.size = _knock_bar_root.size

	_apply_knock_fill_fraction()

# Recomputes the fill rect size from the current fraction.
func _apply_knock_fill_fraction() -> void:
	var fill_width: float = maxf(_knock_bar_root.size.x - (KNOCK_BAR_SIDE_PADDING * 2.0), 0.0)
	var fill_height: float = maxf(_knock_bar_root.size.y - (KNOCK_BAR_VERTICAL_PADDING * 2.0), 0.0)

	_knock_bar_fill.position = Vector2(KNOCK_BAR_SIDE_PADDING, KNOCK_BAR_VERTICAL_PADDING)
	_knock_bar_fill.size = Vector2(fill_width * _displayed_knock_fraction, fill_height)

# Ensures the overlay never intercepts clicks meant for the door.
func _set_knock_ui_mouse_passthrough() -> void:
	_knock_bar_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_knock_bar_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_knock_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_knock_bar_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

# Adds the shared pulse helper to the knock label once.
func _ensure_standard_increase_pulse(target_control: Control) -> void:
	if target_control == null or not is_instance_valid(target_control):
		return

	var helper := target_control.get_node_or_null("UIStandardIncreasePulse")
	if helper == null:
		helper = UIStandardIncreasePulseData.new()
		helper.name = "UIStandardIncreasePulse"
		target_control.add_child(helper)

	helper.apply_to_control(target_control)

func _set_displayed_knock_fraction_for_tween(value: float) -> void:
	_displayed_knock_fraction = clampf(value, 0.0, 1.0)
	_apply_knock_fill_fraction()

func _on_knock_fill_tween_finished() -> void:
	_knock_fill_tween = null

func _on_door_resized() -> void:
	_layout_knock_ui()

# This is called automatically when the mouse interacts with this Control
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton \
		and event.button_index == MOUSE_BUTTON_LEFT \
		and event.pressed:
		# Emit the signal with this door's id
		knocked.emit(door_id)

func _exit_tree() -> void:
	if _knock_fill_tween != null and is_instance_valid(_knock_fill_tween):
		_knock_fill_tween.kill()
	_knock_fill_tween = null
