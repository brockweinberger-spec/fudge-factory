extends HBoxContainer
class_name ResourceRow

# A reusable UI row for one resource in the resources chart.
# The row owns its local child-node references and emits generic signals upward.
# main.gd remains the orchestrator for chart-building and game-state reactions.
const UIStandardHoverBounceData = preload("res://scripts/ui/ui_standard_hover_bounce.gd")
const UIStandardIncreasePulseData = preload("res://scripts/ui/ui_standard_increase_pulse.gd")

signal sell_pressed(resource_key: String)
signal feed_pressed(resource_key: String)
# Hold lifecycle signals:
# These do NOT perform transactions themselves. They only tell main.gd when the
# local button entered or exited an active hold state, so main.gd can run the
# shared repeat controller centrally.
signal sell_hold_started(resource_key: String)
signal sell_hold_stopped(resource_key: String)
signal feed_hold_started(resource_key: String)
signal feed_hold_stopped(resource_key: String)
signal auto_sell_toggled(pressed: bool, resource_key: String)
signal auto_feed_toggled(pressed: bool, resource_key: String)

@export var resource_key: String = ""

var _sell_hold_active: bool = false
var _feed_hold_active: bool = false

@onready var left_text_group: VBoxContainer = $Left
@onready var resource_name_label: Label = $Left/ResourceName
@onready var resource_amount_label: Label = $Left/ResourceAmount
@onready var sell_button: Button = $Actions/SellGroup/SellButton
@onready var auto_sell_button: Button = $Actions/SellGroup/AutoSellWrap/AutoSellButton
@onready var feed_button: Button = $Actions/FeedGroup/FeedButton
@onready var auto_feed_button: Button = $Actions/FeedGroup/AutoFeedWrap/AutoFeedButton

func _ready() -> void:
	# Connect local button lifecycle once, then emit resource-key-aware signals
	# upward. ResourceRow intentionally remains UI-only; main.gd orchestrates and
	# GameState owns the actual sell/feed/auto transactions.
	if not sell_button.pressed.is_connected(_on_sell_button_pressed):
		sell_button.pressed.connect(_on_sell_button_pressed)
	if not sell_button.button_down.is_connected(_on_sell_button_down):
		sell_button.button_down.connect(_on_sell_button_down)
	if not sell_button.button_up.is_connected(_on_sell_button_up):
		sell_button.button_up.connect(_on_sell_button_up)
	if not sell_button.mouse_exited.is_connected(_on_sell_button_mouse_exited):
		sell_button.mouse_exited.connect(_on_sell_button_mouse_exited)

	if not feed_button.pressed.is_connected(_on_feed_button_pressed):
		feed_button.pressed.connect(_on_feed_button_pressed)
	if not feed_button.button_down.is_connected(_on_feed_button_down):
		feed_button.button_down.connect(_on_feed_button_down)
	if not feed_button.button_up.is_connected(_on_feed_button_up):
		feed_button.button_up.connect(_on_feed_button_up)
	if not feed_button.mouse_exited.is_connected(_on_feed_button_mouse_exited):
		feed_button.mouse_exited.connect(_on_feed_button_mouse_exited)

	if not auto_sell_button.toggled.is_connected(_on_auto_sell_toggled):
		auto_sell_button.toggled.connect(_on_auto_sell_toggled)

	if not auto_feed_button.toggled.is_connected(_on_auto_feed_toggled):
		auto_feed_button.toggled.connect(_on_auto_feed_toggled)

	# Keep the left text block non-interactive so only the explicit action
	# buttons own pointer interaction; main.gd handles tooltip hit-testing.
	left_text_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resource_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resource_amount_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_ensure_standard_hover_bounce(sell_button, GameState.HOVER_BOUNCE_TILT_PROFILE_SMALL)
	_ensure_standard_hover_bounce(feed_button, GameState.HOVER_BOUNCE_TILT_PROFILE_SMALL)
	_ensure_standard_hover_bounce(auto_sell_button, GameState.HOVER_BOUNCE_TILT_PROFILE_SMALL)
	_ensure_standard_hover_bounce(auto_feed_button, GameState.HOVER_BOUNCE_TILT_PROFILE_SMALL)
	_ensure_standard_increase_pulse(left_text_group)

	refresh_static_ui()

func set_resource_key(new_resource_key: String) -> void:
	# Lets callers assign or change which resource this row represents.
	resource_key = new_resource_key
	if is_node_ready():
		refresh_static_ui()

func refresh_static_ui() -> void:
	# Refreshes row content that depends only on the assigned resource,
	# not on changing runtime amounts. For now that is the displayed name.
	var display_name := "Resource"
	if resource_key != "":
		display_name = GameState.get_resource_display_name(resource_key)

	# Name and amount are intentionally split across two lines now:
	# - line 1: resource name
	# - line 2: current amount / wallet cap
	#
	# This keeps each resource row compact enough for the chart to fit more
	# unlocked resources without growing downward as quickly.
	resource_name_label.text = display_name

func _ensure_standard_hover_bounce(
	target_button: Control,
	tilt_profile: StringName = GameState.HOVER_BOUNCE_TILT_PROFILE_DEFAULT
) -> void:
	# Applies the shared standard hover-bounce wrapper used by normal UI buttons.
	# Resource-row actions use the stronger small-control tilt profile so their
	# hover response stays readable at compact sizes.
	if target_button == null or not is_instance_valid(target_button):
		return

	var helper := target_button.get_node_or_null("UIStandardHoverBounce")
	if helper == null:
		helper = UIStandardHoverBounceData.new()
		helper.name = "UIStandardHoverBounce"
		target_button.add_child(helper)

	helper.apply_to_control(target_button, tilt_profile)

func _ensure_standard_increase_pulse(target_control: Control) -> void:
	# Applies the shared one-shot increase pulse used by text/UI elements that
	# should react only to positive value changes.
	if target_control == null or not is_instance_valid(target_control):
		return

	var helper := target_control.get_node_or_null("UIStandardIncreasePulse")
	if helper == null:
		helper = UIStandardIncreasePulseData.new()
		helper.name = "UIStandardIncreasePulse"
		target_control.add_child(helper)

	helper.apply_to_control(target_control)

func play_amount_increase_pulse() -> void:
	# Pulses the whole text block as one visual unit so the spacing between name
	# and amount expands naturally during the animation.
	_play_standard_increase_pulse(left_text_group)

func _play_standard_increase_pulse(target_control: Control) -> void:
	if target_control == null or not is_instance_valid(target_control):
		return
	var helper := target_control.get_node_or_null("UIStandardIncreasePulse")
	if helper == null:
		return
	helper.play()

func _on_sell_button_pressed() -> void:
	# Normal click action on release.
	# main.gd may suppress this one-shot if the same press already became a
	# repeating hold session.
	sell_pressed.emit(resource_key)

func _on_sell_button_down() -> void:
	if _sell_hold_active:
		return
	_sell_hold_active = true
	sell_hold_started.emit(resource_key)

func _on_sell_button_up() -> void:
	_stop_sell_hold()

func _on_sell_button_mouse_exited() -> void:
	# Hold behavior is button-local: once the cursor leaves the button while the
	# hold is active, the row stops advertising an active sell hold upward.
	_stop_sell_hold()

func _stop_sell_hold() -> void:
	if not _sell_hold_active:
		return
	_sell_hold_active = false
	sell_hold_stopped.emit(resource_key)

func _on_feed_button_pressed() -> void:
	# Normal click action on release.
	# main.gd may suppress this one-shot if the same press already became a
	# repeating hold session.
	feed_pressed.emit(resource_key)

func _on_feed_button_down() -> void:
	if _feed_hold_active:
		return
	_feed_hold_active = true
	feed_hold_started.emit(resource_key)

func _on_feed_button_up() -> void:
	_stop_feed_hold()

func _on_feed_button_mouse_exited() -> void:
	# Hold behavior is button-local: once the cursor leaves the button while the
	# hold is active, the row stops advertising an active feed hold upward.
	_stop_feed_hold()

func _stop_feed_hold() -> void:
	if not _feed_hold_active:
		return
	_feed_hold_active = false
	feed_hold_stopped.emit(resource_key)

func _on_auto_sell_toggled(pressed: bool) -> void:
	auto_sell_toggled.emit(pressed, resource_key)

func _on_auto_feed_toggled(pressed: bool) -> void:
	auto_feed_toggled.emit(pressed, resource_key)
