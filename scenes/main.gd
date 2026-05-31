extends Control

static var DEBUG_READOUT_ENABLED: bool = OS.is_debug_build()

const UpgradeDefsData = preload("res://scripts/upgrades/upgrade_defs.gd")
const UpgradeRegistryData = preload("res://scripts/upgrades/upgrade_registry.gd")
const UpgradeServiceData = preload("res://scripts/upgrades/upgrade_service.gd")
const ResourceDropDirectorData = preload("res://scripts/gameplay/resource_drop_director.gd")
const UIStandardHoverBounceData = preload("res://scripts/ui/ui_standard_hover_bounce.gd")
const UIStandardIncreasePulseData = preload("res://scripts/ui/ui_standard_increase_pulse.gd")
const UIStandardJiggleData = preload("res://scripts/ui/ui_standard_jiggle.gd")

const PASSIVE_AVOIDANCE_CLEARANCE_BUFFER_PX: float = 0.0

@export var bone_scene: PackedScene
@export var viscera_scene: PackedScene
@export var hide_scene: PackedScene
@export var mane_scene: PackedScene
@export var resource_row_scene: PackedScene
@export var legacy_minion_rat_scene: PackedScene

@onready var readout: Label = get_node_or_null("%Readout") as Label
@onready var test_button: Button = get_node_or_null("%TestButton") as Button
# Holds all five dev test buttons (index 0 is the original scene button).
var _dev_test_buttons: Array[Button] = []
@onready var upgrades_button: Button = get_node_or_null("%UpgradesButton") as Button
@onready var options_button: Button = get_node_or_null("%OptionsButton") as Button
@onready var upgrades_overlay: Control = get_node_or_null("%UpgradesOverlay") as Control
@onready var options_overlay: Control = get_node_or_null("%OptionsOverlay") as Control
@onready var upgrades_overlay_close_button: Button = get_node_or_null("%UpgradesOverlayCloseButton") as Button

# Options overlay scene contract:
# - OptionsOverlay is the full-screen modal root.
# - Backdrop is the full-screen dim/click-catcher that closes options on
#   left-click outside the menu card.
# - OverlayCenter/OverlayPanel is the centered opaque menu card.
# - ReturnButton closes the menu; ExitGameButton quits the game.
@onready var options_overlay_backdrop: Control = (options_overlay.get_node_or_null("Backdrop") if options_overlay != null else null) as Control
@onready var options_overlay_panel: Control = (options_overlay.get_node_or_null("OverlayCenter/OverlayPanel") if options_overlay != null else null) as Control
@onready var options_return_button: Button = get_node_or_null("OptionsOverlay/OverlayCenter/OverlayPanel/OverlayInnerMargin/OverlayVBox/ReturnButton") as Button
@onready var options_exit_game_button: Button = get_node_or_null("OptionsOverlay/OverlayCenter/OverlayPanel/OverlayInnerMargin/OverlayVBox/ExitGameButton") as Button
@onready var upgrades_tree_content: UpgradeTreeView = get_node_or_null("%UpgradesTreeContent") as UpgradeTreeView
@onready var spawn_layer: Control = %SpawnLayer
@onready var animal_layer: Control = %AnimalLayer
@onready var carry_layer: Control = %CarryLayer
@onready var drag_layer: Control = %DragLayer
@onready var active_container = get_node_or_null("%ActiveContainer")
@onready var creature: Control = get_node_or_null("%Creature") as Control
@onready var prey_director: Node = get_node_or_null("PreyDirector")
@onready var bone_slave_director: Node = get_node_or_null("BoneSlaveDirector")
@onready var crop_field: Control = get_node_or_null("UILayout/SafeMargin/LayoutCanvas/CropField") as Control

@onready var meters_stack: Control = get_node("UILayout/SafeMargin/LayoutCanvas/GroupA/MetersStack")
@onready var resources_placeholder: Control = get_node("UILayout/SafeMargin/LayoutCanvas/GroupC/ResourcesPlaceholder")
@onready var resources_chart: Control = %ResourcesChart
@onready var resources_list: VBoxContainer = resources_chart.get_node("ResourcesMargin/ResourcesVBox/List") as VBoxContainer
@onready var cash_panel: Control = get_node("UILayout/SafeMargin/LayoutCanvas/GroupC/CashUpgradesStack/CashPlaceholder")
@onready var cash_label: Label = get_node("UILayout/SafeMargin/LayoutCanvas/GroupC/CashUpgradesStack/CashPlaceholder/Label")
@onready var satiety_bar_root: Control = get_node_or_null("UILayout/SafeMargin/LayoutCanvas/GroupA/MetersStack/SatietyPlaceholder") as Control
@onready var satiety_bar_frame: ColorRect = get_node_or_null("UILayout/SafeMargin/LayoutCanvas/GroupA/MetersStack/SatietyPlaceholder/SatietyBarFrame") as ColorRect
@onready var satiety_bar_fill: ColorRect = get_node_or_null("UILayout/SafeMargin/LayoutCanvas/GroupA/MetersStack/SatietyPlaceholder/SatietyBarFill") as ColorRect
@onready var satiety_label: Label = get_node_or_null("UILayout/SafeMargin/LayoutCanvas/GroupA/MetersStack/SatietyPlaceholder/Label") as Label

var _displayed_satiety_fraction: float = 0.0
var _satiety_fill_tween: Tween = null
# Floating tooltip popup for the hidden satiety meter shell. Creature hover owns
# the live satiety tooltip now; this remains for the preserved bar helper path.
var _satiety_tooltip_popup: Control = null
var _resource_tooltip_popup: Control = null
var _resource_tooltip_resource_key: String = ""
var _resource_tooltip_target_kind: String = ""

# Jiggle breadcrumb state. Each _has_jiggled_* flag is a one-shot latch that
# flips the first time its UI element transitions from hidden to visible so
# the reveal-jiggle only fires once per session.
var _has_jiggled_satiety_reveal: bool = false
var _has_jiggled_upgrades_reveal: bool = false
var _has_jiggled_first_sell_button: bool = false
var _first_sell_jiggle_button: Control = null
var _first_sell_jiggle_resource_key: String = ""

const MINION_RAT_STATE_IDLE: int = 0
const MINION_RAT_STATE_ENTERING: int = 1
const MINION_RAT_STATE_WANDERING: int = 2
const MINION_RAT_STATE_PURSUING: int = 3
const MINION_RAT_STATE_EATING: int = 4
const MINION_RAT_STATE_EXITING: int = 5
const MINION_JOB_NONE: String = "none"
const MINION_JOB_EAT_FUDGE: String = "eat_fudge"
const MINION_JOB_TRANSPORT_FUDGE: String = "transport_fudge"
const MINION_JOB_COLLECT_RESOURCE: String = "collect_resource"
const MINION_RAT_SUBTYPE_STANDARD: String = "standard"
const MINION_RAT_SUBTYPE_MUTANT: String = "mutant"
const MINION_RAT_SUBTYPE_KING: String = "king"
const DEBUG_TYPED_MINION_RAT_TRACE: bool = true
const MINION_RAT_STANDARD_SIZE: Vector2 = Vector2(72.0, 36.0)
const MINION_RAT_MUTANT_SIZE: Vector2 = Vector2(86.4, 43.2)
const MINION_RAT_KING_SIZE: Vector2 = Vector2(93.6, 93.6)
const MINION_RAT_PURSUIT_REPATH_DISTANCE_PX: float = 1.0
const ANIMAL_EDGE_OUTSIDE_PX: float = 24.0
const ANIMAL_ROUTE_REACHED_EPSILON: float = 1.0
const METERS_STACK_LEFT_GUTTER: float = 0.0
const METERS_STACK_RIGHT_EDGE: float = 668.0
const BIG_METER_BAR_WIDTH_THRESHOLD: float = 334.0
# Dev test button row tuning. Five dev-only buttons sit in a row at the bottom-
# left corner: button 1 keeps the original test-button behavior, buttons 2-5 are
# placeholders. Each button matches the original button's height and uses 80% of
# its natural width, with a standard gutter between them.
const DEV_TEST_BUTTON_COUNT: int = 5
const DEV_TEST_BUTTON_WIDTH_SCALE: float = 0.8
const DEV_TEST_BUTTON_GUTTER: float = 8.0
const DEV_TEST_BUTTON_BOTTOM_INSET: float = 8.0
const DEV_TEST_BUTTON_LEFT_INSET: float = 0.0
# Preserved satiety bar shell colors. The visible creature reward bar now
# communicates claimable growth, but the preserved satiety renderer still uses these.
const SATIETY_BAR_FRAME_COLOR: Color = Color(0.12, 0.10, 0.09, 0.85)
const SATIETY_BAR_FILL_COLOR: Color = Color(0.22, 0.65, 0.35, 1.0)
const SATIETY_BAR_FILL_FULL_COLOR: Color = Color(0.85, 0.75, 0.20, 1.0)
const SATIETY_BAR_TEXT_COLOR: Color = Color(1, 1, 1, 1)
const SATIETY_BAR_SIDE_PADDING: float = 2.0
const SATIETY_BAR_VERTICAL_PADDING: float = 2.0
const MODAL_OVERLAY_Z_INDEX: int = RenderingServer.CANVAS_ITEM_Z_MAX - 1
const RESOURCE_TOOLTIP_TARGET_LABEL := "label"
const RESOURCE_TOOLTIP_TARGET_SELL := "sell"
const RESOURCE_TOOLTIP_TARGET_AUTO_SELL := "auto_sell"
const RESOURCE_TOOLTIP_MIN_WIDTH: float = 144.0
const BAR_TOOLTIP_FIXED_WIDTH: float = 360.0
const BAR_TOOLTIP_BODY_WIDTH: float = BAR_TOOLTIP_FIXED_WIDTH - 20.0
# Disabled reminder-dismiss cooldown duration. Kept so the old click/hover
# cooldown paths can be re-enabled later without rediscovering the intended
# timing, but current tracking reminders do not use it.
const TRACKED_UPGRADE_JIGGLE_COOLDOWN_SECONDS: float = 90.0
const TRACKED_UPGRADE_BUTTON_JIGGLE_STOPPER: String = "tracked_upgrade_button"
const MINION_RAT_POPULATION_SYNC_INTERVAL_SECONDS: float = 1.0

# Dormant legacy minion wandering pause behavior. New prey wandering has its
# own constants in PreyDirector.
const ANIMAL_WANDER_PAUSE_CHANCE_ON_ENTER: float = 0.85
const ANIMAL_WANDER_PAUSE_CHANCE_ON_RETARGET: float = 0.35
const ANIMAL_WANDER_PAUSE_MIN_SECONDS: float = 0.35
const ANIMAL_WANDER_PAUSE_MAX_SECONDS: float = 0.85

var _rng := RandomNumberGenerator.new()
var _active_collectibles: int = 0

var _minion_rat_population_sync_elapsed_seconds: float = 0.0

# Dormant minion-rat runtime registries.
# Bone slaves now own live worker automation. These old registries remain only
# until the legacy minion runtime can be deleted safely.
#
# Important boundary:
# - old fudge/container jobs are legacy and should not be revived
# - old resource-pickup ownership remains only as reference/compatibility; live
#   loose-resource collection now belongs to BoneSlaveDirector
# - subtype identity is legacy display/spawn state for dormant minions only
var _minion_rats: Array[Control] = []
var _fudge_to_minion_rat: Dictionary = {}
var _minion_rat_to_fudge: Dictionary = {}
var _resource_to_minion_rat: Dictionary = {}
var _minion_rat_to_resource: Dictionary = {}
var _minion_rat_job: Dictionary = {}
var _minion_rat_last_pursuit_target_pos: Dictionary = {}
# Legacy side-memory for dormant minion fudge jobs.
var _minion_rat_fudge_face_left: Dictionary = {}
var _minion_rat_subtype_id: Dictionary = {}
var _minion_rat_overwatch_refresh_requested: bool = true
# Resource-cleanup mode keeps a minion committed to a local pickup pocket for a
# short real-time sweep so nearby drops are cleaned before job priority resets.
var _minion_rat_resource_cleanup_center: Dictionary = {}
var _minion_rat_resource_cleanup_elapsed_seconds: Dictionary = {}
# Dormant legacy minion placeholders. These keep old code inert without
# restoring the removed old-zone scene wiring.
var feeding_guides: Node = null
var _contained_fudges: Array[Control] = []
var _carried_fudges: Array[Control] = []

# Passive resource placement + landing reservations
#
# Motion guard:
# Loose resources can be tween-moved during creature drops or avoidance nudges.
# While in motion they should be:
# - temporarily non-interactable
# - not counted as "landed" occupants
var _feeding_in_motion: Dictionary = {}
#
# Bounce recursion / chain guard:
# Tracks how many consecutive bounce relocations a passive object has performed
# in its current placement chain. Once it reaches 3, we accept overlap.
var _bounce_chain_depth_by_ctrl: Dictionary = {}
#
var _feeding_occupants: Array[Control] = []
# Legacy name, current live meaning: passive loose objects in SpawnLayer that
# participate in shared avoidance (creature-dropped resources, and any future
# passive drops registered through this path).
# Rect2 reservations in GLOBAL coords held while an object is drifting to a landing spot.
# Keyed by instance_id so we can release cleanly.
var _landing_reservations: Dictionary = {} # int -> Rect2

var _last_overlap_pairs: Array[Vector2i] = []
var _overlap_line: String = "Feeding_Overlap = none"

var _resource_rows: Dictionary = {}
var _resource_drop_director = null
var _syncing_resource_auto: bool = false

# Shared resource-row hold-repeat runtime state.
# main.gd owns the live hold controller so ResourceRow can stay dumb and only
# emit lifecycle signals upward.
#
# Model:
# - ResourceRow emits hold start / stop for a specific resource + action button
# - main.gd tracks one active hold session at a time
# - _update_resource_hold_repeat_runtime(delta) advances the cadence and issues
#   1-unit sell transactions through GameState
# - a short-lived suppression flag prevents the held release from also firing
#   an unwanted normal pressed action after repeat ticks have already begun
var _resource_hold_active: bool = false
var _resource_hold_action_kind: String = ""
var _resource_hold_resource_key: String = ""
var _resource_hold_elapsed_seconds: float = 0.0
var _resource_hold_tick_accumulator_seconds: float = 0.0
var _resource_hold_fired_repeat_during_current_press: bool = false
var _suppress_next_resource_pressed_action: bool = false
var _suppress_next_resource_pressed_kind: String = ""
var _suppress_next_resource_pressed_key: String = ""
var _suppress_next_resource_pressed_frame: int = -1

var _upgrade_registry: RefCounted = null
var _upgrade_service: RefCounted = null
var _is_upgrades_overlay_open: bool = false
var _is_options_overlay_open: bool = false
# Tracked-upgrade reminder runtime. The cooldown fields are intentionally idle
# while click/hover dismissal is disabled, but remain here so the old 90-second
# behavior can be restored without changing saved orchestration shape again.
var _tracked_upgrade_was_unlockable: bool = false
var _tracked_upgrade_button_cooldown_remaining: float = 0.0
var _tracked_upgrade_node_cooldown_remaining: float = 0.0
var _tracked_upgrade_button_jiggle_active: bool = false
var _tracked_upgrade_node_jiggle_active: bool = false

func _ready() -> void:
	_rng.randomize()
	_setup_upgrade_backend()
	_build_resource_chart_rows()
	_register_resource_rows()
	_connect_registered_resource_row_signals()
	_setup_resource_drop_director()
	_ensure_standard_increase_pulse(cash_label)
	_setup_top_left_meter_layout()
	
	# Dev-only test button row:
	# - In debug builds, build the five-button row and wire each handler.
	# - In release builds, hide the original button and skip the row entirely.
	# - Using get_node_or_null("%TestButton") above keeps this safe if the node is removed later.
	if test_button != null and is_instance_valid(test_button):
		if DEBUG_READOUT_ENABLED:
			_setup_dev_test_button_row()
		else:
			test_button.visible = false
	
	# Resources UI wiring 
	GameState.resource_unlocked.connect(_on_resource_unlocked)
	GameState.resource_amount_changed.connect(_on_resource_amount_changed)
	GameState.resource_auto_mode_changed.connect(_on_resource_auto_mode_changed)
	GameState.resource_wallet_capacity_changed.connect(_on_resource_wallet_capacity_changed)
	GameState.money_changed.connect(_on_money_changed)
	GameState.tracked_upgrade_changed.connect(_on_tracked_upgrade_changed)
	# Satiety wiring: satiety_changed fires on every point gained, while
	# satiety_tier_state_changed fires only at tier boundaries.
	GameState.satiety_changed.connect(_on_satiety_changed)
	GameState.satiety_tier_state_changed.connect(_on_satiety_tier_state_changed)
	GameState.minion_rat_cap_changed.connect(_on_minion_rat_cap_changed)
	GameState.minion_rat_population_config_changed.connect(_on_minion_rat_population_config_changed)
	if creature != null and creature.has_signal("prey_fed"):
		var prey_fed_callable := Callable(self, "_on_creature_prey_fed")
		if not creature.is_connected("prey_fed", prey_fed_callable):
			creature.connect("prey_fed", prey_fed_callable)

	# Relay CropField loose-seed lifecycle to the bone slave director so a
	# seed-planting slave can target landed seeds (and skip ones in motion/dragged).
	if crop_field != null and is_instance_valid(crop_field):
		if crop_field.has_signal("loose_seed_spawned") and not crop_field.is_connected("loose_seed_spawned", Callable(self, "_on_crop_field_loose_seed_spawned")):
			crop_field.connect("loose_seed_spawned", Callable(self, "_on_crop_field_loose_seed_spawned"))
		if crop_field.has_signal("loose_seed_motion_changed") and not crop_field.is_connected("loose_seed_motion_changed", Callable(self, "_on_crop_field_loose_seed_motion_changed")):
			crop_field.connect("loose_seed_motion_changed", Callable(self, "_on_crop_field_loose_seed_motion_changed"))
		if crop_field.has_signal("loose_seed_removed") and not crop_field.is_connected("loose_seed_removed", Callable(self, "_on_crop_field_loose_seed_removed")):
			crop_field.connect("loose_seed_removed", Callable(self, "_on_crop_field_loose_seed_removed"))

	_refresh_all_registered_resource_rows()
	_refresh_currency_and_satiety_ui()
	_sync_unlock_gated_ui_visibility()

	_wire_modal_overlay_ui()
	call_deferred("_deferred_initial_minion_rat_population_sync")
	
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

func _play_standard_increase_pulse(target_control: Control) -> void:
	if target_control == null or not is_instance_valid(target_control):
		return
	var helper := target_control.get_node_or_null("UIStandardIncreasePulse")
	if helper == null:
		return
	helper.play()

func _setup_top_left_meter_layout() -> void:
	_sync_top_left_meter_layout()

func _sync_top_left_meter_layout() -> void:
	if meters_stack == null or not is_instance_valid(meters_stack):
		return

	meters_stack.offset_left = METERS_STACK_LEFT_GUTTER
	meters_stack.offset_right = METERS_STACK_RIGHT_EDGE
	_layout_satiety_bar()
	_sync_meter_bar_animation_profiles()

func _set_ui_unlock_visible(target_control: Control, should_be_visible: bool) -> void:
	# Centralizes the null/instance checks for unlock-gated HUD pieces so the
	# startup sync and gain callbacks can all reuse the same safe setter.
	if target_control == null or not is_instance_valid(target_control):
		return
	target_control.visible = should_be_visible

func _sync_unlock_gated_ui_visibility() -> void:
	# Mirrors one-time discovery/progression milestones into HUD visibility.
	# These conditions live in GameState so the UI stays revealed after first
	# gain even if the current visible amount later returns to zero.
	var has_cash := GameState.has_ever_gained_money()

	_set_ui_unlock_visible(cash_panel, has_cash)
	_set_ui_unlock_visible(upgrades_button, has_cash)
	_set_ui_unlock_visible(resources_placeholder, GameState.has_any_unlocked_resource())
	_set_ui_unlock_visible(satiety_bar_root, false)

	# First-reveal breadcrumb jiggles. Each flag is latched on first fire so
	# the reveal animation only plays the first time its element becomes
	# visible in this session.
	if has_cash and not _has_jiggled_upgrades_reveal:
		_has_jiggled_upgrades_reveal = true
		_start_ui_jiggle(upgrades_button, "upgrades_click")
	_has_jiggled_satiety_reveal = GameState.has_ever_gained_satiety() or _has_jiggled_satiety_reveal

func _unhandled_input(event: InputEvent) -> void:
	# Esc closes the currently open modal overlay if there is one.
	# If no modal overlay is open, Esc opens the options menu.
	if not event.is_action_pressed("ui_cancel"):
		return

	if _is_any_modal_overlay_open():
		_close_open_modal_overlay()
	else:
		_open_options_overlay()

	get_viewport().set_input_as_handled()

func _wire_modal_overlay_ui() -> void:
	# Wires the full-screen modal menu controls that currently exist in the
	# scene. Only the shared modal mechanics live here:
	# - open/close button wiring
	# - shared Esc-close path
	# - one-overlay-at-a-time behavior
	# Per-menu interaction differences (for example: upgrades closes via its X,
	# while options closes via RETURN or left-clicking the backdrop) stay
	# menu-specific rather than being forced into this shared layer.
	_prepare_modal_overlay_draw_order(upgrades_overlay)
	_prepare_modal_overlay_draw_order(options_overlay)

	if upgrades_button != null and is_instance_valid(upgrades_button):
		if not upgrades_button.pressed.is_connected(_on_upgrades_button_pressed):
			upgrades_button.pressed.connect(_on_upgrades_button_pressed)
		_ensure_standard_hover_bounce(upgrades_button)
		# Breadcrumb jiggle helper for the first-reveal trigger. Stopper
		# fires in _on_upgrades_button_pressed when the player clicks it.
		_ensure_standard_jiggle(upgrades_button)
	else:
		push_warning("Upgrades button is missing; upgrade overlay open button was not wired.")

	if options_button != null and is_instance_valid(options_button):
		if not options_button.pressed.is_connected(_on_options_button_pressed):
			options_button.pressed.connect(_on_options_button_pressed)
		_ensure_standard_hover_bounce(options_button, GameState.HOVER_BOUNCE_TILT_PROFILE_SMALL)
	else:
		push_warning("Options button is missing; options overlay open button was not wired.")

	if upgrades_overlay_close_button != null and is_instance_valid(upgrades_overlay_close_button):
		if not upgrades_overlay_close_button.pressed.is_connected(_on_upgrades_overlay_close_button_pressed):
			upgrades_overlay_close_button.pressed.connect(_on_upgrades_overlay_close_button_pressed)
		_ensure_standard_hover_bounce(upgrades_overlay_close_button, GameState.HOVER_BOUNCE_TILT_PROFILE_SMALL)
	else:
		push_warning("Upgrade overlay close button is missing; overlay close button was not wired.")

	if options_return_button != null and is_instance_valid(options_return_button):
		if not options_return_button.pressed.is_connected(_on_options_return_button_pressed):
			options_return_button.pressed.connect(_on_options_return_button_pressed)
		_ensure_standard_hover_bounce(options_return_button)
	else:
		push_warning("Options RETURN button is missing; options return action was not wired.")

	if options_exit_game_button != null and is_instance_valid(options_exit_game_button):
		if not options_exit_game_button.pressed.is_connected(_on_options_exit_game_button_pressed):
			options_exit_game_button.pressed.connect(_on_options_exit_game_button_pressed)
		_ensure_standard_hover_bounce(options_exit_game_button)
	else:
		push_warning("Options EXIT GAME button is missing; exit action was not wired.")

	if options_overlay_backdrop != null and is_instance_valid(options_overlay_backdrop):
		if not options_overlay_backdrop.gui_input.is_connected(_on_options_overlay_backdrop_gui_input):
			options_overlay_backdrop.gui_input.connect(_on_options_overlay_backdrop_gui_input)
	else:
		push_warning("Options overlay backdrop is missing; outside-click close was not wired.")

	if upgrades_tree_content != null and is_instance_valid(upgrades_tree_content):
		if not upgrades_tree_content.node_pressed.is_connected(_on_upgrade_tree_node_pressed):
			upgrades_tree_content.node_pressed.connect(_on_upgrade_tree_node_pressed)
		if not upgrades_tree_content.node_track_requested.is_connected(_on_upgrade_tree_node_track_requested):
			upgrades_tree_content.node_track_requested.connect(_on_upgrade_tree_node_track_requested)
		if not upgrades_tree_content.node_hovered.is_connected(_on_upgrade_tree_node_hovered):
			upgrades_tree_content.node_hovered.connect(_on_upgrade_tree_node_hovered)
	else:
		push_warning("Upgrades tree content is missing or does not have upgrade_tree_view.gd attached.")

	_set_upgrades_overlay_open(false)
	_set_options_overlay_open(false)

func _ensure_standard_hover_bounce(
	target_button: Control,
	tilt_profile: StringName = GameState.HOVER_BOUNCE_TILT_PROFILE_DEFAULT
) -> void:
	# Applies the shared standard hover-bounce wrapper used by normal UI buttons.
	# Specific compact controls can opt into a stronger tilt profile while
	# keeping the shared scale timing and z-index behavior.
	if target_button == null or not is_instance_valid(target_button):
		return

	var helper := target_button.get_node_or_null("UIStandardHoverBounce")
	if helper == null:
		helper = UIStandardHoverBounceData.new()
		helper.name = "UIStandardHoverBounce"
		target_button.add_child(helper)
		helper.apply_to_control(target_button, tilt_profile)
	elif helper.has_method("set_tilt_profile"):
		helper.set_tilt_profile(tilt_profile)

func _ensure_standard_jiggle(
	target_control: Control,
	tilt_profile: StringName = GameState.HOVER_BOUNCE_TILT_PROFILE_DEFAULT
) -> Node:
	# Attaches the shared standard jiggle helper used for breadcrumb-style
	# attention animations. Returns the helper so callers can immediately
	# invoke start_jiggle / stop_jiggle without a second get_node lookup.
	# apply_to_control only runs on first-create so re-ensuring an element
	# that is already jiggling does not cancel the in-flight animation.
	if target_control == null or not is_instance_valid(target_control):
		return null

	var helper := target_control.get_node_or_null("UIStandardJiggle")
	if helper == null:
		helper = UIStandardJiggleData.new()
		helper.name = "UIStandardJiggle"
		target_control.add_child(helper)
		helper.apply_to_control(target_control, tilt_profile)
	elif helper.has_method("set_tilt_profile"):
		helper.set_tilt_profile(tilt_profile)
	return helper

func _get_meter_bar_tilt_profile(target_control: Control) -> StringName:
	# Satiety uses the gentler big-control animation profile only
	# when their actual laid-out width crosses the big meter threshold.
	if target_control != null and is_instance_valid(target_control):
		if target_control.size.x > BIG_METER_BAR_WIDTH_THRESHOLD:
			return GameState.HOVER_BOUNCE_TILT_PROFILE_BIG
	return GameState.HOVER_BOUNCE_TILT_PROFILE_DEFAULT

func _sync_meter_bar_animation_profiles() -> void:
	_sync_meter_bar_animation_profile(satiety_bar_root)

func _sync_meter_bar_animation_profile(target_control: Control) -> void:
	if target_control == null or not is_instance_valid(target_control):
		return
	var tilt_profile := _get_meter_bar_tilt_profile(target_control)
	var hover_helper := target_control.get_node_or_null("UIStandardHoverBounce")
	if hover_helper != null and hover_helper.has_method("set_tilt_profile"):
		hover_helper.set_tilt_profile(tilt_profile)
	var jiggle_helper := target_control.get_node_or_null("UIStandardJiggle")
	if jiggle_helper != null and jiggle_helper.has_method("set_tilt_profile"):
		jiggle_helper.set_tilt_profile(tilt_profile)

func _start_ui_jiggle(
	target_control: Control,
	stopper_key: String,
	tilt_profile: StringName = GameState.HOVER_BOUNCE_TILT_PROFILE_DEFAULT
) -> void:
	# Convenience wrapper: looks up the jiggle helper on the given control
	# (attaching one if missing) and starts a jiggle under stopper_key.
	var helper := _ensure_standard_jiggle(target_control, tilt_profile)
	if helper == null:
		return
	helper.start_jiggle(stopper_key)

func _stop_ui_jiggle(target_control: Control, stopper_key: String) -> void:
	# Convenience wrapper for the stop side. Safe no-op if the helper has
	# never been attached or the stopper key is not active.
	if target_control == null or not is_instance_valid(target_control):
		return
	var helper := target_control.get_node_or_null("UIStandardJiggle")
	if helper == null:
		return
	helper.stop_jiggle(stopper_key)

func _try_stop_first_sell_jiggle(resource_key: String) -> void:
	# Clears the first-sell-button breadcrumb when the player successfully
	# sells the jiggled resource. Safe no-op once already cleared.
	if _first_sell_jiggle_button == null:
		return
	if resource_key != _first_sell_jiggle_resource_key:
		return
	_stop_ui_jiggle(_first_sell_jiggle_button, "first_sell_click")
	_first_sell_jiggle_button = null

func _set_satiety_bar_hover_bounce_enabled(enabled: bool) -> void:
	# Toggles the satiety bar's standard hover-bounce helper. The bar only
	# bounces on hover while a tier reward is currently claimable, so this is
	# driven from _sync_satiety_bar() whenever the tier state changes.
	if satiety_bar_root == null or not is_instance_valid(satiety_bar_root):
		return
	var helper := satiety_bar_root.get_node_or_null("UIStandardHoverBounce")
	if helper == null:
		return
	helper.set_enabled(enabled)

func _prepare_modal_overlay_draw_order(overlay_root: Control) -> void:
	# Gameplay/world visuals can end up with elevated z_index values and otherwise
	# render above menus. Force modal overlays to a much higher draw priority so
	# their dim layer/panel always render above playfield actors and resource drops.
	if overlay_root == null or not is_instance_valid(overlay_root):
		return

	overlay_root.z_as_relative = false
	overlay_root.z_index = MODAL_OVERLAY_Z_INDEX

func _set_modal_overlay_open(overlay_root: Control, is_open: bool) -> void:
	# Shared modal overlay visibility/input-state toggle.
	# Any full-screen UI overlay that should block mouse clicks underneath should
	# flow through here so shared modal behavior stays synchronized across menus.
	# Backdrop click behavior is intentionally NOT made generic here because
	# upgrades and options have different intended close interactions.
	if overlay_root == null or not is_instance_valid(overlay_root):
		return

	overlay_root.visible = is_open
	overlay_root.mouse_filter = Control.MOUSE_FILTER_STOP if is_open else Control.MOUSE_FILTER_IGNORE

func _show_modal_overlay(overlay_root: Control) -> void:
	# Explicit generic "show" helper so menu-specific code does not re-encode
	# the same modal visibility semantics by hand.
	_set_modal_overlay_open(overlay_root, true)

func _hide_modal_overlay(overlay_root: Control) -> void:
	# Explicit generic "hide" companion to _show_modal_overlay().
	_set_modal_overlay_open(overlay_root, false)

func _is_any_modal_overlay_open() -> bool:
	# One place to answer whether gameplay clicks/Esc should currently be routed
	# to a full-screen modal overlay instead of to the main game UI.
	return _is_upgrades_overlay_open or _is_options_overlay_open

func _close_open_modal_overlay() -> bool:
	# Closes whichever full-screen modal overlay is currently open.
	# Only one should ever be open at a time; this stays generic so future
	# overlays do not need bespoke Esc-close plumbing.
	if _is_options_overlay_open:
		_close_options_overlay()
		return true
	if _is_upgrades_overlay_open:
		_close_upgrades_overlay()
		return true
	return false

func _set_upgrades_overlay_open(is_open: bool) -> void:
	# Upgrades-specific state wrapper around the shared modal overlay plumbing.
	_is_upgrades_overlay_open = is_open
	if is_open:
		_show_modal_overlay(upgrades_overlay)
	else:
		_hide_modal_overlay(upgrades_overlay)
	_hide_satiety_tooltip()
	_hide_resource_tooltip()

func _set_options_overlay_open(is_open: bool) -> void:
	# Options-specific state wrapper around the shared modal overlay plumbing.
	# Unlike upgrades, options also owns a dedicated full-screen backdrop that is
	# both the dim layer and the outside-click close target, so its visibility is
	# synchronized here alongside the shared modal root visibility.
	_is_options_overlay_open = is_open
	if is_open:
		_show_modal_overlay(options_overlay)
	else:
		_hide_modal_overlay(options_overlay)
	_hide_satiety_tooltip()
	_hide_resource_tooltip()

	if options_overlay_backdrop != null and is_instance_valid(options_overlay_backdrop):
		options_overlay_backdrop.visible = is_open

func _open_upgrades_overlay() -> void:
	# Keep modal menus exclusive even if future callers attempt to open one while
	# another is already showing.
	if _is_any_modal_overlay_open():
		return
	_refresh_upgrade_tree_ui()
	_set_upgrades_overlay_open(true)

func _close_upgrades_overlay() -> void:
	_set_upgrades_overlay_open(false)

func _open_options_overlay() -> void:
	if _is_any_modal_overlay_open():
		return
	_set_options_overlay_open(true)

func _close_options_overlay() -> void:
	_set_options_overlay_open(false)

func _on_upgrades_button_pressed() -> void:
	# Clicking the button is the stopper for the upgrades reveal breadcrumb.
	# Tracked-upgrade reminders intentionally keep jiggling through this click.
	_stop_ui_jiggle(upgrades_button, "upgrades_click")
	_open_upgrades_overlay()

func _on_options_button_pressed() -> void:
	_open_options_overlay()

func _deferred_initial_minion_rat_population_sync() -> void:
	# Startup sync must wait until after _ready() has finished and Control
	# layout/guide geometry has had a frame to settle, otherwise animals can
	# spawn against stale top-left/default positions.
	await get_tree().process_frame
	_sync_minion_rat_population_to_cap()

func _on_minion_rat_cap_changed(new_cap: int, old_cap: int) -> void:
	# Any effective minion-cap change can require both exits and later spawns now
	# that multiple subtypes share the same pool.
	if new_cap != old_cap:
		_sync_minion_rat_population_to_cap()
	_request_minion_rat_overwatch_refresh()

func _on_minion_rat_population_config_changed() -> void:
	# Minion subtype enable/cap changes can require both exits and later
	# replacement spawns, so always run the full composition sync.
	_sync_minion_rat_population_to_cap()
	_request_minion_rat_overwatch_refresh()

func _request_minion_rat_overwatch_refresh() -> void:
	# Event-driven assignment requests coalesce here and are serviced once in
	# _process(), so a burst of related events in one frame does not cause
	# repeated reassignment churn.
	_minion_rat_overwatch_refresh_requested = true

func _run_minion_rat_overwatch_refresh_if_requested() -> void:
	if not _minion_rat_overwatch_refresh_requested:
		return
	_minion_rat_overwatch_refresh_requested = false
	_refresh_all_minion_rat_overwatch_assignments()

func _refresh_all_minion_rat_overwatch_assignments() -> void:
	# Central overwatch pass:
	# - prune stale references
	# - clear impossible/stale assignments
	# - give currently idle/claimable minions a best available target
	#
	# Current live priority order:
	# 1) collect the nearest eligible loose resource with wallet room
	# 2) otherwise wander
	#
	# Important:
	# This pass is the assignment/intent layer only. Per-rat runtime handlers
	# still execute the chosen job afterward (movement, pickup timer, carry/drop,
	# eating, etc.).
	_prune_invalid_minion_rat_runtime_state()

	for minion_rat_ctrl in _minion_rats:
		_refresh_single_minion_rat_overwatch_assignment(minion_rat_ctrl)

func _assign_best_available_target_to_minion_rat(minion_rat_ctrl: Control) -> bool:
	# Picks the best new job for one currently claimable minion rat.
	#
	# This is deliberately centralized so three things stay in one place:
	# - job priority
	# - world-level ownership mutation
	# - job label assignment
	#
	# That keeps later species additions from re-implementing slightly different
	# versions of the same targeting ladder.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return false
	if _get_minion_rat_state(minion_rat_ctrl) == MINION_RAT_STATE_EXITING:
		_clear_minion_rat_job(minion_rat_ctrl)
		return false

	if _try_assign_next_resource_cleanup_target_to_minion_rat(minion_rat_ctrl):
		return true

	var resource_candidate := _find_nearest_resource_collectible_for_minion_rat_assignment(minion_rat_ctrl)
	if resource_candidate != null:
		_begin_minion_rat_resource_cleanup_mode(minion_rat_ctrl, resource_candidate)
		_assign_resource_to_minion_rat(resource_candidate, minion_rat_ctrl)
		_set_minion_rat_job(minion_rat_ctrl, MINION_JOB_COLLECT_RESOURCE)
		_trace_typed_minion_rat(
			"assignment_selected",
			minion_rat_ctrl,
			{
				"reason": "collect_resource",
				"target": resource_candidate,
			}
		)
		return true

	_clear_minion_rat_job(minion_rat_ctrl)
	return false

func _refresh_single_minion_rat_overwatch_assignment(minion_rat_ctrl: Control) -> void:
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	if _get_minion_rat_state(minion_rat_ctrl) == MINION_RAT_STATE_EXITING:
		_clear_minion_rat_job(minion_rat_ctrl)
		return

	_clear_minion_rat_assignment_for_rat(minion_rat_ctrl)

	var assigned_resource := _get_assigned_resource_for_minion_rat(minion_rat_ctrl)
	if assigned_resource != null:
		if (
			not is_instance_valid(assigned_resource)
			or not _is_resource_collectible_eligible_for_minion_rat_assignment(assigned_resource, minion_rat_ctrl)
		):
			_clear_minion_rat_resource_assignment_for_rat(minion_rat_ctrl)
			assigned_resource = null

	if assigned_resource == null and _try_assign_next_resource_cleanup_target_to_minion_rat(minion_rat_ctrl):
		return

	# Safety pass: if the minion already has a live resource assignment, keep it.
	if assigned_resource != null:
		return

	# Dormant legacy guard: old minions only claim fresh jobs after their old
	# area-return behavior finishes.
	if not _is_minion_rat_inside_feeding_area(minion_rat_ctrl):
		_clear_minion_rat_job(minion_rat_ctrl)
		return

	_assign_best_available_target_to_minion_rat(minion_rat_ctrl)

func _on_upgrades_overlay_close_button_pressed() -> void:
	_close_upgrades_overlay()

func _on_options_return_button_pressed() -> void:
	_close_options_overlay()

func _on_options_exit_game_button_pressed() -> void:
	get_tree().quit()

func _on_options_overlay_backdrop_gui_input(event: InputEvent) -> void:
	# Options-only outside-click close behavior.
	# We intentionally do not share this with upgrades: upgrades closes only via
	# its close button and Esc, while options additionally closes on left-click
	# outside its panel.
	if not _is_options_overlay_open:
		return

	var mouse_event := event as InputEventMouseButton
	if mouse_event == null:
		return
	if mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not mouse_event.pressed:
		return

	# Belt-and-suspenders guard: with the scene mouse filters set correctly, the
	# backdrop should only receive outside clicks anyway, but we still test
	# against the panel's real global rect so this logic stays correct even if
	# the surrounding layout is adjusted later.
	if options_overlay_panel != null and is_instance_valid(options_overlay_panel):
		if options_overlay_panel.get_global_rect().has_point(mouse_event.global_position):
			return

	_close_options_overlay()
	get_viewport().set_input_as_handled()

func _setup_dev_test_button_row() -> void:
	# Builds and positions the five dev test buttons as a bottom-left row. Button 1
	# reuses the scene's TestButton (retaining its handler); buttons 2-5 are created
	# here as placeholders. Every button matches the original button's height and is
	# 80% of its natural width, so the widths stay consistent regardless of label.
	if test_button == null or not is_instance_valid(test_button):
		return
	var parent := test_button.get_parent()
	if parent == null:
		return

	# Capture the original button's natural size before resizing anything, so each
	# button in the row is exactly 80% of that width and shares its height.
	var natural_size: Vector2 = test_button.get_combined_minimum_size()
	var button_height: float = test_button.offset_bottom - test_button.offset_top
	if button_height <= 0.0:
		button_height = natural_size.y
	var button_width: float = natural_size.x * DEV_TEST_BUTTON_WIDTH_SCALE

	# Per-button press handlers: index 0 keeps the original behavior; 2-5 are stubs.
	var handlers: Array[Callable] = [
		_on_test_button_pressed,
		_on_test_button_2_pressed,
		_on_test_button_3_pressed,
		_on_test_button_4_pressed,
		_on_test_button_5_pressed,
	]

	# Collect the five buttons (existing first, then four created placeholders),
	# inserting the new ones right after the original to keep draw/order consistent.
	_dev_test_buttons.clear()
	_dev_test_buttons.append(test_button)
	var insert_index: int = test_button.get_index() + 1
	for i in range(1, DEV_TEST_BUTTON_COUNT):
		var extra := Button.new()
		extra.name = "TestButton%d" % (i + 1)
		parent.add_child(extra)
		parent.move_child(extra, insert_index)
		insert_index += 1
		_dev_test_buttons.append(extra)

	# Lay the row out left-to-right from the bottom-left corner.
	for i in range(_dev_test_buttons.size()):
		var btn: Button = _dev_test_buttons[i]
		btn.text = "Test %d" % (i + 1)
		btn.clip_text = true  # let the fixed 80% width win over the text's min size
		btn.anchor_left = 0.0
		btn.anchor_right = 0.0
		btn.anchor_top = 1.0
		btn.anchor_bottom = 1.0
		btn.grow_horizontal = Control.GROW_DIRECTION_END
		btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
		var left: float = DEV_TEST_BUTTON_LEFT_INSET + float(i) * (button_width + DEV_TEST_BUTTON_GUTTER)
		btn.offset_left = left
		btn.offset_right = left + button_width
		btn.offset_bottom = -DEV_TEST_BUTTON_BOTTOM_INSET
		btn.offset_top = -DEV_TEST_BUTTON_BOTTOM_INSET - button_height
		btn.visible = true
		if not btn.pressed.is_connected(handlers[i]):
			btn.pressed.connect(handlers[i])

func _on_test_button_pressed() -> void:
	# Dev test button 1. Current behavior: cycle all spawned bone slaves to a
	# random area different from their current one. The previous behavior (complete
	# the current creature satiety tier) is retained but disabled in
	# _dev_test_button_complete_satiety_tier below.
	_dev_cycle_bone_slave_areas()

func _on_test_button_2_pressed() -> void:
	# Dev test button 2: send one random existing bone slave to the seed area.
	_dev_send_random_slave_to_seed_area()

func _dev_send_random_slave_to_seed_area() -> void:
	# Assigns a single randomly-chosen existing bone slave to the seed area, which
	# starts the seed collect/plant task. Does nothing if no slaves are spawned.
	if bone_slave_director == null or not is_instance_valid(bone_slave_director):
		return
	if not bone_slave_director.has_method("dev_assign_random_slave_to_seed_area"):
		return
	var assigned: bool = bone_slave_director.call("dev_assign_random_slave_to_seed_area")
	if DEBUG_READOUT_ENABLED and assigned:
		print("TestButton 2: sent one bone slave to the seed area.")

func _on_test_button_3_pressed() -> void:
	# Dev test button 3 — no behavior yet.
	pass

func _on_test_button_4_pressed() -> void:
	# Dev test button 4 — no behavior yet.
	pass

func _on_test_button_5_pressed() -> void:
	# Dev test button 5 — no behavior yet.
	pass

func _dev_cycle_bone_slave_areas() -> void:
	# Reassigns every spawned bone slave to one randomly chosen area that is not
	# their current area, so each click visibly relocates the workers.
	if bone_slave_director == null or not is_instance_valid(bone_slave_director):
		return
	if not bone_slave_director.has_method("dev_assign_all_slaves_to_random_other_area"):
		return
	var chosen: String = bone_slave_director.call("dev_assign_all_slaves_to_random_other_area")
	if DEBUG_READOUT_ENABLED and chosen != "":
		print("TestButton: reassigned all bone slaves to area '%s'." % chosen)

func _dev_test_button_complete_satiety_tier() -> void:
	# Dormant: previous test-button behavior, retained for quick re-enable. Filled
	# exactly the current creature satiety tier on each click.
	if creature != null and is_instance_valid(creature) and creature.has_method("dev_fill_to_next_satiety_tier"):
		creature.call("dev_fill_to_next_satiety_tier")

func _dev_set_all_resource_wallet_caps(target_capacity: int) -> void:
	# Raises every tracked resource wallet to the same effective cap using the
	# existing runtime bonus path, so the resource rows update immediately.
	var clamped_target: int = maxi(0, target_capacity)
	for resource_key in GameState.get_resource_keys_for_chart():
		var base_capacity: int = GameState.get_resource_base_wallet_capacity(resource_key)
		var needed_bonus: int = maxi(0, clamped_target - base_capacity)
		GameState.apply_resource_bonus_int(resource_key, "wallet_capacity", needed_bonus, ["test_button"])

func _process(delta: float) -> void:
	GameState.advance_tracked_upgrade_pulse(delta)
	_update_tracked_upgrade_jiggle_runtime(delta)
	_update_tracked_upgrade_button_visual()
	_tick_minion_rat_population_sync(delta)
	_update_resource_hold_repeat_runtime(delta)
	_update_resource_tooltip_hover()
	_run_minion_rat_overwatch_refresh_if_requested()
	_update_minion_rat_behavior_runtime(delta)
	_prune_invalid_minion_rat_runtime_state()
	if DEBUG_READOUT_ENABLED:
		_update_readout()

func _update_tracked_upgrade_jiggle_runtime(delta: float) -> void:
	# Drives the tracked-upgrade reminder state. Affordability changes can start
	# the breadcrumb immediately. Click/hover dismissal cooldowns are currently
	# disabled, so active reminders keep running until tracking clears, the
	# upgrade is bought, or the tracked upgrade becomes unaffordable.
	var tracked_id := GameState.get_tracked_upgrade_id()
	if tracked_id == "":
		_reset_tracked_upgrade_jiggle_state()
		return
	if _upgrade_service == null or not _upgrade_service.has_registry():
		_reset_tracked_upgrade_jiggle_state()
		return
	if _upgrade_service.is_maxed(tracked_id):
		GameState.clear_tracked_upgrade_id()
		return

	var is_unlockable: bool = _upgrade_service.can_unlock(tracked_id)
	if not is_unlockable:
		_stop_tracked_upgrade_button_jiggle()
		_stop_tracked_upgrade_node_jiggle(tracked_id)
		_tracked_upgrade_button_cooldown_remaining = 0.0
		_tracked_upgrade_node_cooldown_remaining = 0.0
		_tracked_upgrade_was_unlockable = false
		return

	if not _tracked_upgrade_was_unlockable:
		_tracked_upgrade_was_unlockable = true
		_start_tracked_upgrade_button_jiggle()
		_start_tracked_upgrade_node_jiggle(tracked_id)
		return

	_tick_tracked_upgrade_jiggle_cooldowns(delta, tracked_id)

func _tick_tracked_upgrade_jiggle_cooldowns(_delta: float, _tracked_id: String) -> void:
	# Disabled: tracked-upgrade reminders are no longer dismissed by clicking
	# the Upgrades button or hovering the tracked node. This preserves the old
	# cooldown seam for a future re-enable, but current behavior is continuous.
	return

func _reset_tracked_upgrade_jiggle_state() -> void:
	_stop_tracked_upgrade_button_jiggle()
	_stop_all_tracked_upgrade_node_jiggles()
	_tracked_upgrade_button_cooldown_remaining = 0.0
	_tracked_upgrade_node_cooldown_remaining = 0.0
	_tracked_upgrade_was_unlockable = false

func _start_tracked_upgrade_button_jiggle() -> void:
	if upgrades_button == null or not is_instance_valid(upgrades_button):
		return
	_start_ui_jiggle(upgrades_button, TRACKED_UPGRADE_BUTTON_JIGGLE_STOPPER)
	_tracked_upgrade_button_jiggle_active = true
	_tracked_upgrade_button_cooldown_remaining = 0.0

func _stop_tracked_upgrade_button_jiggle() -> void:
	_stop_ui_jiggle(upgrades_button, TRACKED_UPGRADE_BUTTON_JIGGLE_STOPPER)
	_tracked_upgrade_button_jiggle_active = false

func _start_tracked_upgrade_node_jiggle(node_id: String) -> void:
	if upgrades_tree_content == null or not is_instance_valid(upgrades_tree_content):
		return
	upgrades_tree_content.start_tracked_node_jiggle(node_id)
	_tracked_upgrade_node_jiggle_active = true
	_tracked_upgrade_node_cooldown_remaining = 0.0

func _stop_tracked_upgrade_node_jiggle(node_id: String) -> void:
	if upgrades_tree_content != null and is_instance_valid(upgrades_tree_content):
		upgrades_tree_content.stop_tracked_node_jiggle(node_id)
	_tracked_upgrade_node_jiggle_active = false

func _stop_all_tracked_upgrade_node_jiggles() -> void:
	if upgrades_tree_content != null and is_instance_valid(upgrades_tree_content):
		upgrades_tree_content.stop_all_tracked_node_jiggles()
	_tracked_upgrade_node_jiggle_active = false

func _start_tracked_upgrade_button_cooldown_if_unlockable() -> void:
	# Disabled: clicking the Upgrades button no longer pauses the tracked
	# reminder. Keep this as a no-op seam for the old 90-second cooldown.
	return

func _start_tracked_upgrade_node_cooldown_if_unlockable(_node_id: String) -> void:
	# Disabled: hovering the tracked upgrade node no longer pauses the tracked
	# reminder. Keep this as a no-op seam for the old 90-second cooldown.
	return

func _is_tracked_upgrade_currently_unlockable() -> bool:
	var tracked_id := GameState.get_tracked_upgrade_id()
	if tracked_id == "":
		return false
	if _upgrade_service == null or not _upgrade_service.has_registry():
		return false
	return _upgrade_service.can_unlock(tracked_id)

func _update_tracked_upgrade_button_visual() -> void:
	# Mirrors tracked-upgrade reminder color onto the HUD button. Affordable
	# tracked upgrades pulse text and background in opposite color phases.
	if upgrades_button == null or not is_instance_valid(upgrades_button):
		return

	var tracked_id := GameState.get_tracked_upgrade_id()
	if tracked_id == "" or _upgrade_service == null or not _upgrade_service.has_registry():
		_clear_tracked_upgrade_button_visual()
		return
	if _upgrade_service.is_maxed(tracked_id):
		_clear_tracked_upgrade_button_visual()
		return

	if _is_tracked_upgrade_currently_unlockable():
		var text_color := GameState.get_tracked_upgrade_pulse_color()
		var bg_color := GameState.get_tracked_upgrade_pulse_color(true)
		_apply_tracked_upgrade_button_text_color(text_color)
		_apply_tracked_upgrade_button_background_color(bg_color)
	else:
		_apply_tracked_upgrade_button_text_color(GameState.tracked_upgrade_purple_color)
		_clear_tracked_upgrade_button_background()

func _apply_tracked_upgrade_button_text_color(text_color: Color) -> void:
	upgrades_button.add_theme_color_override("font_color", text_color)
	upgrades_button.add_theme_color_override("font_hover_color", text_color.lightened(0.08))
	upgrades_button.add_theme_color_override("font_pressed_color", text_color.darkened(0.10))
	upgrades_button.add_theme_color_override("font_focus_color", text_color)

func _apply_tracked_upgrade_button_background_color(bg_color: Color) -> void:
	var hover_color := bg_color.lightened(0.08)
	var pressed_color := bg_color.darkened(0.10)
	upgrades_button.add_theme_stylebox_override("normal", _make_tracked_upgrade_button_style(bg_color))
	upgrades_button.add_theme_stylebox_override("hover", _make_tracked_upgrade_button_style(hover_color))
	upgrades_button.add_theme_stylebox_override("pressed", _make_tracked_upgrade_button_style(pressed_color))
	upgrades_button.add_theme_stylebox_override("focus", _make_tracked_upgrade_button_style(bg_color))

func _make_tracked_upgrade_button_style(bg_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = GameState.tracked_upgrade_pulse_light_color
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_right = 4
	style.corner_radius_bottom_left = 4
	style.content_margin_left = 8
	style.content_margin_top = 4
	style.content_margin_right = 8
	style.content_margin_bottom = 4
	return style

func _clear_tracked_upgrade_button_visual() -> void:
	if upgrades_button == null or not is_instance_valid(upgrades_button):
		return
	upgrades_button.remove_theme_color_override("font_color")
	upgrades_button.remove_theme_color_override("font_hover_color")
	upgrades_button.remove_theme_color_override("font_pressed_color")
	upgrades_button.remove_theme_color_override("font_focus_color")
	_clear_tracked_upgrade_button_background()

func _clear_tracked_upgrade_button_background() -> void:
	upgrades_button.remove_theme_stylebox_override("normal")
	upgrades_button.remove_theme_stylebox_override("hover")
	upgrades_button.remove_theme_stylebox_override("pressed")
	upgrades_button.remove_theme_stylebox_override("focus")

func _tick_minion_rat_population_sync(delta: float) -> void:
	# Drives a real-time heartbeat for minion population reconciliation so
	# replacement spawns still happen even if no other sync-triggering event fires.
	if delta <= 0.0:
		return

	_minion_rat_population_sync_elapsed_seconds += delta
	while _minion_rat_population_sync_elapsed_seconds >= MINION_RAT_POPULATION_SYNC_INTERVAL_SECONDS:
		_minion_rat_population_sync_elapsed_seconds -= MINION_RAT_POPULATION_SYNC_INTERVAL_SECONDS
		_sync_minion_rat_population_to_cap()

func _setup_upgrade_backend() -> void:
	# Builds the upgrade registry/service for real runtime use.
	# Debug logging stays behind DEBUG_READOUT_ENABLED, but the backend itself
	# must exist in all builds so the upgrade tree can render/use real state.
	_upgrade_registry = UpgradeRegistryData.new()
	var ok: bool = _upgrade_registry.rebuild_from_defs(UpgradeDefsData.NODE_DEFS)

	if ok:
		_upgrade_service = UpgradeServiceData.new()
		_upgrade_service.setup(_upgrade_registry)
		_refresh_upgrade_tree_ui()

		if DEBUG_READOUT_ENABLED:
			print("UpgradeRegistry: validation passed for %d node(s)." % _upgrade_registry.get_all_node_ids().size())
			_debug_log_supported_upgrade_tuning_keys()
			_debug_log_upgrade_runtime_summary()
	else:
		push_error("UpgradeRegistry: validation failed.")
		for err in _upgrade_registry.get_validation_errors():
			push_error("  - %s" % err)

	for warning in _upgrade_registry.get_validation_warnings():
		push_warning("UpgradeRegistry: %s" % warning)
		
func _refresh_upgrade_tree_ui() -> void:
	# Rebuilds/refreshes the rendered tree from the current registry + service.
	if upgrades_tree_content == null or not is_instance_valid(upgrades_tree_content):
		return

	if _upgrade_registry == null or _upgrade_service == null:
		upgrades_tree_content.clear_tree()
		return

	upgrades_tree_content.setup(_upgrade_registry, _upgrade_service)
	
func _debug_log_supported_upgrade_tuning_keys() -> void:
	# Prints the authoritative getter-backed tuning keys from GameState so we can
	# sanity-check what the registry validator should accept.
	if not DEBUG_READOUT_ENABLED:
		return

	print(
		"UpgradeTuningKeys: int=[%s] float=[%s]"
		% [
			GameState.get_supported_upgrade_tuning_int_keys_text(),
			GameState.get_supported_upgrade_tuning_float_keys_text(),
		]
	)
	
func _debug_log_upgrade_runtime_summary() -> void:
	# Prints a small summary of prerequisite/visibility state so we can verify
	# the service logic before any upgrade UI exists.
	if not DEBUG_READOUT_ENABLED:
		return
	if _upgrade_service == null:
		return

	var first_id := GameState.get_first_unlocked_upgrade_id()
	var radius: int = _upgrade_service.get_current_visibility_radius()
	var visible_ids: Array[String] = _upgrade_service.get_visible_node_ids()
	var ready_ids: Array[String] = _upgrade_service.get_prereq_ready_node_ids()
	var unlockable_ids: Array[String] = _upgrade_service.get_unlockable_node_ids()

	print(
		"UpgradeService: first='%s' radius=%d visible=[%s] ready=[%s] unlockable=[%s]"
		% [
			first_id,
			radius,
			", ".join(visible_ids),
			", ".join(ready_ids),
			", ".join(unlockable_ids),
		]
	)
	
func _debug_run_invalid_upgrade_registry_probe() -> void:
	# Dev-only validator probe:
	# builds a throwaway registry from cloned defs plus one intentionally invalid
	# upgrade effect targeting a non-supported tuning key. This lets us verify
	# that registry validation is reading the authoritative getter-backed key list
	# from GameState without polluting the real live registry.
	# This is kept as a manual/debug helper, but is no longer run from the test
	# button during normal development flow.
	if not DEBUG_READOUT_ENABLED:
		return

	var probe_upgrade_id: String = "dev_invalid_validator_probe"
	var probe_invalid_tuning_key: String = "not_a_real_getter_backed_key"
	var probe_defs: Array = UpgradeDefsData.NODE_DEFS.duplicate(true)
	probe_defs.append({
		"id": probe_upgrade_id,
		"title": "Dev Invalid Validator Probe",
		"desc": "Temporary validator test node.",
		"grid": "42-W",
		"max_unlocks": 1,
		"costs": {},
		"prereqs": [],
		"effects": [
			{
				"type": "add_tuning_int",
				"key": probe_invalid_tuning_key,
				"amount": 1,
			}
		],
		"ui": {},
	})

	var probe_registry = UpgradeRegistryData.new()
	var ok: bool = probe_registry.rebuild_from_defs(probe_defs)
	if ok:
		push_warning(
			"Validator probe unexpectedly passed. Invalid tuning key '%s' was accepted."
			% probe_invalid_tuning_key
		)
		return

	print(
		"Validator probe: expected failure for invalid tuning key '%s'."
		% probe_invalid_tuning_key
	)
	for err in probe_registry.get_validation_errors():
		print("  probe_error: %s" % err)
		
func _on_upgrade_tree_node_pressed(node_id: String) -> void:
	# Placeholder upgrade nodes already route through the real backend.
	# This keeps tree clicks useful for end-to-end testing before final node art.
	if _upgrade_service == null:
		return

	var result: Dictionary = _upgrade_service.unlock(node_id)
	if bool(result.get("success", false)):
		if GameState.get_tracked_upgrade_id() == node_id:
			GameState.clear_tracked_upgrade_id()
		else:
			_refresh_upgrade_tree_ui()
		if DEBUG_READOUT_ENABLED:
			print(
				"UpgradeTree: unlocked '%s' -> rank=%d"
				% [node_id, int(result.get("new_rank", 0))]
			)
			_debug_log_upgrade_runtime_summary()
	else:
		if DEBUG_READOUT_ENABLED:
			print(
				"UpgradeTree: unlock failed for '%s' -> reason=%s"
				% [node_id, String(result.get("reason", "unknown"))]
			)

func _on_upgrade_tree_node_track_requested(node_id: String) -> void:
	if upgrades_tree_content == null or not is_instance_valid(upgrades_tree_content):
		return
	if not upgrades_tree_content.is_node_trackable(node_id):
		return
	if GameState.get_tracked_upgrade_id() == node_id:
		GameState.clear_tracked_upgrade_id()
	else:
		GameState.set_tracked_upgrade_id(node_id)

func _on_upgrade_tree_node_hovered(node_id: String) -> void:
	if GameState.get_tracked_upgrade_id() != node_id:
		return
	# Hover no longer dismisses tracked-node reminders; this call is currently
	# a disabled no-op kept as a re-enable seam for the old cooldown behavior.
	_start_tracked_upgrade_node_cooldown_if_unlockable(node_id)

func _on_tracked_upgrade_changed(new_node_id: String, old_node_id: String) -> void:
	# Tracking is mutually exclusive, so changing the tracked id clears every
	# active reminder before seeding the new node's initial state.
	if old_node_id != "":
		_stop_tracked_upgrade_node_jiggle(old_node_id)
	_stop_tracked_upgrade_button_jiggle()
	_tracked_upgrade_button_cooldown_remaining = 0.0
	_tracked_upgrade_node_cooldown_remaining = 0.0
	_tracked_upgrade_was_unlockable = false
	_refresh_upgrade_tree_ui()

	if new_node_id == "":
		return

	var is_unlockable := _is_tracked_upgrade_currently_unlockable()
	if is_unlockable:
		_start_tracked_upgrade_button_jiggle()
		_start_tracked_upgrade_node_jiggle(new_node_id)
		_tracked_upgrade_was_unlockable = true
	
# Passive-object activity interface.
# - If a node implements `is_feeding_active() -> bool`, we respect it.
# - If it does NOT implement the method, we treat it as passive/static by default.
# This keeps seeds/resources easy to place while still allowing future moving
# agents to opt out of passive overlap handling.
func _is_feeding_active(node: Node) -> bool:
	if node == null:
		return false
	if node.has_method("is_feeding_active"):
		# Be defensive: if someone returns non-bool, only literal true counts as active.
		return node.call("is_feeding_active") == true
	return false
	
func _set_cycle_button_visual(btn: Button, active: bool) -> void:
	# Temporary visual until you swap in grey/green icon sprites.
	btn.add_theme_color_override("font_color", Color.GREEN if active else Color(0.6, 0.6, 0.6))

func _sync_resource_auto_buttons(resource_key: String, auto_sell_button: Button) -> void:
	# Syncs the auto-sell toggle for a given resource row.
	var mode := GameState.get_resource_auto_mode(resource_key)
	var auto_sell_pending := GameState.is_auto_sell_restore_pending(resource_key)

	auto_sell_button.button_pressed = (mode == GameState.AutoMode.SELL or auto_sell_pending)
	_set_cycle_button_visual(auto_sell_button, auto_sell_button.button_pressed and not auto_sell_pending)
	
func _build_resource_chart_rows() -> void:
	# Rebuilds the visible chart rows from the resource-key list owned by
	# GameState. main.gd only instantiates row scenes for those resource keys.
	if resources_list == null:
		push_warning("Resources list container is missing; resource chart rows were not built.")
		return
	if resource_row_scene == null:
		push_warning("Resource row scene is missing; resource chart rows were not built.")
		return

	for child in resources_list.get_children():
		child.queue_free()

	for resource_key in GameState.get_resource_keys_for_chart():
		var row := resource_row_scene.instantiate() as ResourceRow
		if row == null:
			push_warning("Instanced resource row scene is not a ResourceRow; skipping chart row build.")
			continue

		row.name = _make_resource_row_node_name(resource_key)
		row.set_resource_key(resource_key)
		resources_list.add_child(row)

func _make_resource_row_node_name(resource_key: String) -> String:
	# Builds a readable scene-tree node name for a resource row instance.
	# This is only for editor/runtime clarity; registry logic uses resource_key.
	match resource_key:
		GameState.RES_BONES:
			return "BonesRow"
		_:
			return "%sRow" % resource_key.capitalize()
			
func _dev_grant_all_resources(amount: int) -> void:
	# Adds the same debug amount to every charted resource, bypassing wallet caps
	# so each follow-up test-button click is always a visible +amount bump.
	for resource_key in GameState.get_resource_keys_for_chart():
		_dev_add_resource_ignoring_wallet_cap(resource_key, amount)

func _dev_add_resource_ignoring_wallet_cap(resource_key: String, amount: int) -> void:
	# Dev-only helper for direct resource bumps when testing UI states that need
	# amounts above the normal wallet capacity.
	if not DEBUG_READOUT_ENABLED:
		return
	if amount <= 0:
		return
	if not GameState.RESOURCE_DEFS.has(resource_key):
		push_warning("Tried to dev-add unknown resource key: %s" % resource_key)
		return

	GameState.set_resource_amount(resource_key, GameState.get_resource_amount(resource_key) + amount)

func _dev_advance_minion_rat_test_population() -> void:
	# Steps the shared minion-rat population config through a predictable debug
	# unlock ladder so the test button can reveal subtype behavior incrementally.
	if not DEBUG_READOUT_ENABLED:
		return

	if GameState.minion_rat_fa_cap == 0:
		GameState.set_minion_rat_fa_cap(GameState.minion_rat_fa_cap + 1)
		return

	if not GameState.is_minion_rat_mutant_enabled():
		GameState.set_minion_rat_mutant_enabled(true)
		GameState.set_minion_rat_mutant_cap(1)
		return

	if not GameState.is_minion_rat_king_enabled():
		GameState.set_minion_rat_king_enabled(true)
		GameState.set_minion_rat_king_cap(1)
		return

	GameState.set_minion_rat_mutant_cap(GameState.minion_rat_mutant_cap + 1)
	GameState.set_minion_rat_king_cap(GameState.minion_rat_king_cap + 1)

func _register_resource_rows() -> void:
	# Rebuilds the resource-row registry by scanning the chart list for
	# ResourceRow instances. This keeps row ownership local to the row scene
	# and prepares the chart for multiple rows without hardcoding each one here.
	_resource_rows.clear()

	if resources_list == null:
		push_warning("Resources list container is missing; resource chart registry was not built.")
		return

	for child in resources_list.get_children():
		var row := child as ResourceRow
		if row == null:
			continue
		if row.resource_key == "":
			push_warning("Found a ResourceRow with no resource_key; skipping registration.")
			continue

		_resource_rows[row.resource_key] = {
			"row": row,
			"label_group": row.left_text_group,
			"amount_label": row.resource_amount_label,
			"sell_button": row.sell_button,
			"auto_sell_button": row.auto_sell_button,
		}

func _get_resource_row_data(resource_key: String) -> Dictionary:
	# Returns the registered UI node bundle for a resource row.
	# If the resource has no registered row yet, returns an empty dictionary.
	return _resource_rows.get(resource_key, {})

func _setup_resource_drop_director() -> void:
	# Builds the resource-drop catalog used by loose pickups and creature output.
	# Main still owns placement because it owns the world layers.
	_resource_drop_director = ResourceDropDirectorData.new()
	_resource_drop_director.register_resource_variant_scene(GameState.RES_BONES, GameState.RESOURCE_VARIANT_BASE, bone_scene)
	_resource_drop_director.register_resource_variant_scene(GameState.RES_VISCERA, GameState.RESOURCE_VARIANT_BASE, viscera_scene)
	_resource_drop_director.register_resource_variant_scene(GameState.RES_HIDE, GameState.RESOURCE_VARIANT_BASE, hide_scene)
	_resource_drop_director.register_resource_variant_scene(GameState.RES_MANE, GameState.RESOURCE_VARIANT_BASE, mane_scene)

func _connect_registered_resource_row_signals() -> void:
	# Connects button/toggle signals for every currently registered ResourceRow.
	# This keeps signal hookup generic so additional rows do not need bespoke
	# wiring in _ready().
	for row_data in _resource_rows.values():
		var row := row_data.get("row", null) as ResourceRow
		if row == null:
			continue

		if not row.sell_pressed.is_connected(_on_resource_sell_pressed):
			row.sell_pressed.connect(_on_resource_sell_pressed)
		if not row.sell_hold_started.is_connected(_on_resource_sell_hold_started):
			row.sell_hold_started.connect(_on_resource_sell_hold_started)
		if not row.sell_hold_stopped.is_connected(_on_resource_sell_hold_stopped):
			row.sell_hold_stopped.connect(_on_resource_sell_hold_stopped)
		if not row.auto_sell_toggled.is_connected(_on_resource_auto_sell_toggled):
			row.auto_sell_toggled.connect(_on_resource_auto_sell_toggled)

func _get_collectible_scene_for_resource_variant(resource_key: String, resource_variant_id: String) -> PackedScene:
	if _resource_drop_director == null:
		return null
	return _resource_drop_director.get_collectible_scene(resource_key, resource_variant_id)

func _refresh_registered_resource_row(resource_key: String) -> void:
	# Refreshes a registered resource row by key.
	# If no UI row has been registered for that resource yet, do nothing.
	var row_data := _get_resource_row_data(resource_key)
	if row_data.is_empty():
		return
	_refresh_resource_row(
		resource_key,
		row_data["row"],
		row_data["amount_label"],
		row_data["sell_button"],
		row_data["auto_sell_button"]
	)

func _refresh_resource_row(
	resource_key: String,
	row: Control,
	amount_label: Label,
	sell_button: Button,
	auto_sell_button: Button
) -> void:
	# Full refresh for a resource row.
	# This is the generic row-binding pattern we can later reuse for other
	# resources while still keeping rows manually laid out for now.
	var unlocked := GameState.is_resource_unlocked(resource_key)
	row.visible = unlocked
	if not unlocked:
		sell_button.disabled = true
		return

	# First-sell-button breadcrumb: jiggle the sell button of the very first
	# resource row to become visible. Only fires once per session; the flag
	# latch prevents re-firing on later refreshes of the same or other rows.
	if not _has_jiggled_first_sell_button:
		_has_jiggled_first_sell_button = true
		_first_sell_jiggle_button = sell_button
		_first_sell_jiggle_resource_key = resource_key
		_start_ui_jiggle(sell_button, "first_sell_click", GameState.HOVER_BOUNCE_TILT_PROFILE_SMALL)

	var amount := GameState.get_resource_amount(resource_key)
	amount_label.text = _format_resource_wallet_amount_text(resource_key, amount)
	sell_button.disabled = not GameState.can_sell_resource(resource_key)
	_syncing_resource_auto = true
	_sync_resource_auto_buttons(resource_key, auto_sell_button)
	_syncing_resource_auto = false

func _format_resource_wallet_amount_text(resource_key: String, amount: int) -> String:
	# Shows both held amount and wallet cap so the compact row still tells
	# players how much pickup room remains.
	var wallet_capacity := GameState.get_resource_wallet_capacity(resource_key)
	return "%d / %d" % [maxi(0, amount), wallet_capacity]
	
func _refresh_all_registered_resource_rows() -> void:
	# Refreshes every currently registered row. This becomes more useful as the
	# chart grows beyond a single resource row.
	for resource_key in _resource_rows.keys():
		_refresh_registered_resource_row(resource_key)

func _on_resource_unlocked(resource_key: String) -> void:
	_refresh_registered_resource_row(resource_key)
	_sync_unlock_gated_ui_visibility()

func _on_resource_amount_changed(resource_key: String, _new_amount: int, _delta: int) -> void:
	_refresh_registered_resource_row(resource_key)
	_request_minion_rat_overwatch_refresh()
	_request_bone_slave_assignment_refresh()
	_update_tracked_upgrade_jiggle_runtime(0.0)
	# Positive resource changes normally pulse the row text block.
	# When auto-sell is active, the resource still truly enters the
	# wallet first, but it is immediately consumed again in GameState. In that
	# case we suppress only the row's "amount increased" celebration so the UI
	# does not visually celebrate a resource that was auto-processed away.
	#
	# Cash pulses are intentionally NOT suppressed; those continue to reflect the
	# real sell result of the auto-processing.
	if _delta > 0 and GameState.get_resource_auto_mode(resource_key) == GameState.AutoMode.NONE:
		var row_data := _get_resource_row_data(resource_key)
		if not row_data.is_empty():
			var row := row_data.get("row") as ResourceRow
			if row != null and is_instance_valid(row):
				row.play_amount_increase_pulse()

func _on_resource_auto_mode_changed(resource_key: String, _new_mode: int) -> void:
	_refresh_registered_resource_row(resource_key)

func _on_resource_wallet_capacity_changed(resource_key: String, _new_capacity: int, _old_capacity: int) -> void:
	# Wallet-capacity changes can alter whether loose resource collectibles are
	# currently valid worker targets, even when the wallet amount itself did not
	# change. Refresh both live bone slaves and dormant minion compatibility state
	# so upgrades/modifiers do not rely on a later amount event.
	_refresh_registered_resource_row(resource_key)
	_request_minion_rat_overwatch_refresh()
	_request_bone_slave_assignment_refresh()

func _request_bone_slave_assignment_refresh() -> void:
	# Main owns resource spawn/landing events; the director owns assignment. This
	# handoff nudges the director whenever landed/collectable state may have changed.
	if bone_slave_director == null or not is_instance_valid(bone_slave_director):
		return
	if bone_slave_director.has_method("request_assignment_refresh"):
		bone_slave_director.call("request_assignment_refresh")

func _register_bone_slave_resource_collectible(resource_ctrl: Control) -> void:
	# Register once when a creature drop is created so bone slaves can claim it
	# after the drop has landed and ResourceCollectible.can_collect() allows it.
	if bone_slave_director == null or not is_instance_valid(bone_slave_director):
		return
	if bone_slave_director.has_method("register_resource_collectible"):
		bone_slave_director.call("register_resource_collectible", resource_ctrl)

func _set_bone_slave_resource_collectible_in_motion(resource_ctrl: Control, is_in_motion: bool) -> void:
	# Passive placement tweens mark resources in motion so the director waits for
	# the final landing position before assigning a slave target.
	if bone_slave_director == null or not is_instance_valid(bone_slave_director):
		return
	if bone_slave_director.has_method("set_resource_collectible_in_motion"):
		bone_slave_director.call("set_resource_collectible_in_motion", resource_ctrl, is_in_motion)

func _on_crop_field_loose_seed_spawned(seed_ctrl: Control) -> void:
	# CropField owns seed spawning; the director tracks them as collection targets
	# for seed-planting slaves. Mirrors the resource-collectible registration path.
	if bone_slave_director == null or not is_instance_valid(bone_slave_director):
		return
	if bone_slave_director.has_method("register_loose_seed"):
		bone_slave_director.call("register_loose_seed", seed_ctrl)

func _on_crop_field_loose_seed_motion_changed(seed_ctrl: Control, is_in_motion: bool) -> void:
	# Settle/drag tweens mark seeds in motion so a slave only targets landed seeds.
	if bone_slave_director == null or not is_instance_valid(bone_slave_director):
		return
	if bone_slave_director.has_method("set_loose_seed_in_motion"):
		bone_slave_director.call("set_loose_seed_in_motion", seed_ctrl, is_in_motion)

func _on_crop_field_loose_seed_removed(seed_ctrl: Control) -> void:
	# Player planting consumes a loose seed (it lingers during growth before it is
	# freed), so drop the director's claim/registration immediately.
	if bone_slave_director == null or not is_instance_valid(bone_slave_director):
		return
	if bone_slave_director.has_method("unregister_loose_seed"):
		bone_slave_director.call("unregister_loose_seed", seed_ctrl)

func _refresh_currency_and_satiety_ui() -> void:
	# Refreshes the cash label with current money and the wallet size.
	# Satiety text is now owned by _sync_satiety_bar().
	if cash_label != null and is_instance_valid(cash_label):
		var current_money_text := GameState.format_money_from_cents(GameState.get_money_cents())
		var wallet_size_text := GameState.format_money_from_cents(GameState.get_cash_wallet_capacity_cents())
		cash_label.text = "%s / %s" % [current_money_text, wallet_size_text]

func _on_money_changed(_new_amount_cents: int, _delta_cents: int) -> void:
	_refresh_currency_and_satiety_ui()
	_refresh_all_registered_resource_rows()
	_sync_unlock_gated_ui_visibility()
	_update_tracked_upgrade_jiggle_runtime(0.0)
	if _delta_cents > 0:
		_play_standard_increase_pulse(cash_label)

func _setup_satiety_bar() -> void:
	# Initializes the satiety bar's visual properties and wires the resize
	# and click signals. Called once during _ready().
	if satiety_bar_root == null or not is_instance_valid(satiety_bar_root):
		return

	satiety_bar_root.clip_contents = true

	if satiety_bar_frame != null and is_instance_valid(satiety_bar_frame):
		satiety_bar_frame.offset_left = 0.0
		satiety_bar_frame.offset_top = 0.0
		satiety_bar_frame.offset_right = 0.0
		satiety_bar_frame.offset_bottom = 0.0
		satiety_bar_frame.color = SATIETY_BAR_FRAME_COLOR
		satiety_bar_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if satiety_bar_fill != null and is_instance_valid(satiety_bar_fill):
		satiety_bar_fill.color = SATIETY_BAR_FILL_COLOR
		satiety_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if satiety_label != null and is_instance_valid(satiety_label):
		satiety_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		satiety_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		satiety_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		satiety_label.add_theme_color_override("font_color", SATIETY_BAR_TEXT_COLOR)

	_layout_satiety_bar()
	_apply_satiety_fill_fraction()

	if not satiety_bar_root.resized.is_connected(_on_satiety_bar_resized):
		satiety_bar_root.resized.connect(_on_satiety_bar_resized)
	# Connect click input so the player can claim tier rewards.
	if not satiety_bar_root.gui_input.is_connected(_on_satiety_bar_gui_input):
		satiety_bar_root.gui_input.connect(_on_satiety_bar_gui_input)
	# Mouse enter/exit drive the reward tooltip lifecycle. Kept separate from
	# gui_input so they fire reliably once per hover transition even if no
	# other input events come through.
	if not satiety_bar_root.mouse_entered.is_connected(_on_satiety_bar_mouse_entered):
		satiety_bar_root.mouse_entered.connect(_on_satiety_bar_mouse_entered)
	if not satiety_bar_root.mouse_exited.is_connected(_on_satiety_bar_mouse_exited):
		satiety_bar_root.mouse_exited.connect(_on_satiety_bar_mouse_exited)

	# The satiety bar always shows the standard arrow cursor, even while it is
	# clickable — it plugs into the shared hover-bounce system for its hover
	# feedback instead of a cursor shape change.
	satiety_bar_root.mouse_default_cursor_shape = Control.CURSOR_ARROW

	# Attach the shared hover bounce but start it disabled: the bar only
	# bounces on hover while a tier reward is currently claimable, which is
	# driven by _set_satiety_bar_hover_bounce_enabled from _sync_satiety_bar().
	_ensure_standard_hover_bounce(satiety_bar_root, _get_meter_bar_tilt_profile(satiety_bar_root))
	_set_satiety_bar_hover_bounce_enabled(false)

	# Attach the breadcrumb jiggle helper. The bar has two independent jiggle
	# triggers with different stoppers: the first-reveal trigger cleared on
	# mouse enter, and the tier-full trigger cleared on a successful claim.
	_ensure_standard_jiggle(satiety_bar_root, _get_meter_bar_tilt_profile(satiety_bar_root))

func _layout_satiety_bar() -> void:
	# Resets frame and label offsets after a resize event.
	if satiety_bar_root == null or not is_instance_valid(satiety_bar_root):
		return
	if satiety_bar_frame != null and is_instance_valid(satiety_bar_frame):
		satiety_bar_frame.offset_left = 0.0
		satiety_bar_frame.offset_top = 0.0
		satiety_bar_frame.offset_right = 0.0
		satiety_bar_frame.offset_bottom = 0.0
	if satiety_label != null and is_instance_valid(satiety_label):
		satiety_label.offset_left = 0.0
		satiety_label.offset_top = 0.0
		satiety_label.offset_right = 0.0
		satiety_label.offset_bottom = 0.0
	_apply_satiety_fill_fraction()

func _apply_satiety_fill_fraction() -> void:
	# Renders the fill bar width from the current _displayed_satiety_fraction.
	# The fill ColorRect grows from the left edge to this fraction of the
	# available inner width (parent width minus side padding on both sides).
	if satiety_bar_root == null or not is_instance_valid(satiety_bar_root):
		return
	if satiety_bar_fill == null or not is_instance_valid(satiety_bar_fill):
		return
	var fill_width: float = maxf(satiety_bar_root.size.x - (SATIETY_BAR_SIDE_PADDING * 2.0), 0.0)
	var applied_width: float = fill_width * _displayed_satiety_fraction
	satiety_bar_fill.offset_left = SATIETY_BAR_SIDE_PADDING
	satiety_bar_fill.offset_top = SATIETY_BAR_VERTICAL_PADDING
	satiety_bar_fill.offset_right = SATIETY_BAR_SIDE_PADDING + applied_width
	satiety_bar_fill.offset_bottom = -SATIETY_BAR_VERTICAL_PADDING

func _set_displayed_satiety_fraction_for_tween(value: float) -> void:
	# Tween callback: store the new fraction and re-render the fill width.
	_displayed_satiety_fraction = clampf(value, 0.0, 1.0)
	_apply_satiety_fill_fraction()

func _tween_satiety_bar_fraction(target_fraction: float, duration_seconds: float) -> void:
	# Smoothly animates the satiety fill bar to a new fraction.
	# Uses the same TRANS_SINE + EASE_OUT curve as the old meter bars.
	var clamped_target: float = clampf(target_fraction, 0.0, 1.0)
	var safe_duration: float = maxf(0.0, duration_seconds)

	if _satiety_fill_tween != null and is_instance_valid(_satiety_fill_tween):
		_satiety_fill_tween.kill()
		_satiety_fill_tween = null

	if is_zero_approx(safe_duration):
		_displayed_satiety_fraction = clamped_target
		_apply_satiety_fill_fraction()
		return

	_satiety_fill_tween = create_tween()
	_satiety_fill_tween.set_trans(Tween.TRANS_SINE)
	_satiety_fill_tween.set_ease(Tween.EASE_OUT)
	_satiety_fill_tween.tween_method(
		_set_displayed_satiety_fraction_for_tween,
		_displayed_satiety_fraction,
		clamped_target,
		safe_duration
	)
	_satiety_fill_tween.finished.connect(_on_satiety_fill_tween_finished)

func _on_satiety_fill_tween_finished() -> void:
	_satiety_fill_tween = null

func _on_satiety_bar_resized() -> void:
	_layout_satiety_bar()
	_sync_meter_bar_animation_profile(satiety_bar_root)

func _on_satiety_bar_gui_input(event: InputEvent) -> void:
	# Handles input on the satiety bar. Mouse motion updates the reward
	# tooltip's screen position so it follows the cursor. Left-mouse-press on
	# a full tier claims the reward via GameState, which in turn advances the
	# tier and emits satiety_tier_state_changed to refresh the UI. All other
	# input is ignored.
	if event is InputEventMouseMotion:
		_update_satiety_tooltip_position()
		return
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	if not GameState.is_satiety_tier_full():
		return
	GameState.claim_satiety_tier_reward()
	# Clicking a full tier is the stopper for the tier-full breadcrumb. The
	# subsequent satiety_tier_state_changed fires with the new (empty) tier
	# and therefore does not re-start the jiggle.
	_stop_ui_jiggle(satiety_bar_root, "satiety_tierfull_click")

func _on_satiety_bar_mouse_entered() -> void:
	# Show the reward tooltip on hover. _show_satiety_tooltip itself decides
	# whether there is anything worth showing (skipped when all tiers are
	# already complete).
	_show_satiety_tooltip()
	# Mouse-over is the stopper for the satiety first-reveal breadcrumb.
	# The tier-full breadcrumb uses a different stopper (click), so it
	# stays running if it was also active.
	_stop_ui_jiggle(satiety_bar_root, "satiety_reveal_mouseover")

func _on_satiety_bar_mouse_exited() -> void:
	_hide_satiety_tooltip()

func _on_satiety_tier_state_changed() -> void:
	# Fires when a tier fills up, a reward is claimed, or all tiers complete.
	# Refreshes the satiety bar visuals and every resource row.
	# Also refreshes the tooltip in case its reward text just changed or the
	# player finished the final tier while still hovering.
	_sync_satiety_bar()
	_refresh_all_registered_resource_rows()
	_refresh_satiety_tooltip_if_visible()

	# Tier just became claimable -> start the breadcrumb jiggle. The stop
	# side lives in _on_satiety_bar_gui_input after a successful claim.
	if GameState.is_satiety_tier_full():
		_start_ui_jiggle(satiety_bar_root, "satiety_tierfull_click")

# -----------------------------------------------------------------------------
# Satiety reward tooltip
# -----------------------------------------------------------------------------
# Hover tooltip shown over the satiety bar. Mirrors the visual style of the
# upgrade tree node tooltip (same background, border, colors, padding) but
# uses a REWARD header above a horizontal rule above the current tier's
# reward text. Only shown while at least one tier is still available.

func _get_tooltip_host() -> Node:
	# Centralizes where floating tooltips are parented so every tooltip can
	# escape local clip/mouse layers and paint above the main UI cleanly.
	var host: Node = get_tree().current_scene
	if host == null:
		host = self
	return host

func _make_floating_tooltip_root(min_width: float) -> VBoxContainer:
	# Shared floating-tooltip shell: top-level, mouse-ignoring, and drawn above
	# modal overlays. Individual tooltip builders only supply body content.
	var root := VBoxContainer.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.custom_minimum_size = Vector2(min_width, 0)
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	root.top_level = true
	root.z_as_relative = false
	root.z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	return root

func _make_standard_tooltip_margin_panel(root: Control) -> MarginContainer:
	# Shared tooltip panel wrapper so gameplay tooltips use the same dark
	# surface, border, and inner padding.
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_standard_tooltip_panel_style())
	root.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)
	return margin

func _make_standard_tooltip_panel_style() -> StyleBoxFlat:
	# Shared tooltip surface styling so all gameplay tooltips read as one
	# coherent family.
	var style := StyleBoxFlat.new()
	style.bg_color = UpgradeTreeNodeWidget.TOOLTIP_PLAYER_BG
	style.border_color = UpgradeTreeNodeWidget.TOOLTIP_PLAYER_BORDER
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_right = 8
	style.corner_radius_bottom_left = 8
	return style

func _make_fixed_width_tooltip_body_label(body_text: String) -> Label:
	# Shared wrapping label for fixed-width tooltip layouts. The explicit inner
	# width keeps long satiety/reward text wrapping downward instead of
	# expanding the tooltip wider.
	var body := Label.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.text = body_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.custom_minimum_size = Vector2(BAR_TOOLTIP_BODY_WIDTH, 0)
	body.add_theme_font_size_override("font_size", 13)
	body.add_theme_color_override("font_color", UpgradeTreeNodeWidget.TOOLTIP_BODY_COLOR)
	return body

func _update_tooltip_popup_position(popup: Control) -> void:
	# Shared cursor-follow placement used by floating gameplay tooltips.
	if popup == null or not is_instance_valid(popup):
		return
	popup.reset_size()
	var tooltip_size: Vector2 = popup.get_combined_minimum_size()
	if tooltip_size.x <= 0.0 or tooltip_size.y <= 0.0:
		return
	var viewport_rect: Rect2 = get_viewport_rect()
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var target_pos := mouse_pos + Vector2(UpgradeTreeNodeWidget.TOOLTIP_X_OFFSET, 0.0)
	var max_x: float = viewport_rect.size.x - tooltip_size.x - UpgradeTreeNodeWidget.TOOLTIP_SCREEN_MARGIN
	var max_y: float = viewport_rect.size.y - tooltip_size.y - UpgradeTreeNodeWidget.TOOLTIP_SCREEN_MARGIN
	target_pos.x = clampf(target_pos.x, UpgradeTreeNodeWidget.TOOLTIP_SCREEN_MARGIN, max_x)
	target_pos.y = clampf(target_pos.y, UpgradeTreeNodeWidget.TOOLTIP_SCREEN_MARGIN, max_y)
	popup.global_position = target_pos

func _show_satiety_tooltip() -> void:
	# Builds and parents a fresh tooltip popup. Skipped when all tiers are
	# already complete or the current tier has no reward text.
	if GameState.is_satiety_all_complete():
		return
	var reward_text: String = GameState.get_satiety_reward_text()
	if reward_text.strip_edges() == "":
		return
	if _satiety_tooltip_popup != null and is_instance_valid(_satiety_tooltip_popup):
		_satiety_tooltip_popup.queue_free()
	_satiety_tooltip_popup = _build_satiety_tooltip_popup(reward_text)
	_get_tooltip_host().add_child(_satiety_tooltip_popup)
	_update_satiety_tooltip_position()

func _hide_satiety_tooltip() -> void:
	if _satiety_tooltip_popup != null and is_instance_valid(_satiety_tooltip_popup):
		_satiety_tooltip_popup.queue_free()
	_satiety_tooltip_popup = null

func _refresh_satiety_tooltip_if_visible() -> void:
	# If the tooltip is currently showing and the tier state just changed,
	# rebuild it so the reward text matches the new current tier. Hides the
	# tooltip entirely when the player just finished the final tier.
	if _satiety_tooltip_popup == null or not is_instance_valid(_satiety_tooltip_popup):
		return
	_hide_satiety_tooltip()
	if GameState.is_satiety_all_complete():
		return
	_show_satiety_tooltip()

func _update_satiety_tooltip_position() -> void:
	# Satiety uses the shared floating-tooltip placement helper so it stays in
	# sync with resource tooltips.
	_update_tooltip_popup_position(_satiety_tooltip_popup)

func _build_satiety_tooltip_popup(reward_text: String) -> Control:
	return _build_titled_fixed_width_tooltip_popup("REWARD", reward_text)

func _build_titled_fixed_width_tooltip_popup(title_text: String, body_text: String) -> Control:
	# Constructs the floating tooltip node tree: a single panel containing a
	# title, a 1px horizontal rule, and fixed-width body text. Satiety and Chum
	# use this shared chrome so their tooltips stay visually consistent.
	var root := _make_floating_tooltip_root(BAR_TOOLTIP_FIXED_WIDTH)
	var margin := _make_standard_tooltip_margin_panel(root)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 4)
	margin.add_child(vbox)

	var title := Label.new()
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.text = title_text
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", UpgradeTreeNodeWidget.TOOLTIP_BODY_COLOR)
	vbox.add_child(title)

	var underline := ColorRect.new()
	underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	underline.custom_minimum_size = Vector2(0, 1)
	underline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	underline.color = UpgradeTreeNodeWidget.TOOLTIP_BODY_COLOR
	vbox.add_child(underline)

	vbox.add_child(_make_fixed_width_tooltip_body_label(body_text))

	return root

func _update_resource_tooltip_hover() -> void:
	# Resolves which resource-row hotspot is under the cursor each frame so the
	# tooltip works even for disabled buttons that do not emit hover signals.
	if _is_any_modal_overlay_open():
		_hide_resource_tooltip()
		return

	var hovered_target := _get_hovered_resource_tooltip_target()
	var resource_key := String(hovered_target.get("resource_key", ""))
	var target_kind := String(hovered_target.get("target_kind", ""))

	if resource_key == "" or target_kind == "":
		_hide_resource_tooltip()
		return

	if _resource_tooltip_popup == null or not is_instance_valid(_resource_tooltip_popup):
		_show_resource_tooltip(resource_key, target_kind)
		return

	if resource_key != _resource_tooltip_resource_key or target_kind != _resource_tooltip_target_kind:
		_show_resource_tooltip(resource_key, target_kind)
		return

	_update_resource_tooltip_position()

func _get_hovered_resource_tooltip_target() -> Dictionary:
	# Manual rect hit-testing keeps tooltip behavior independent from button
	# enabled state and from each row scene's internal signal wiring.
	for resource_key in GameState.get_resource_keys_for_chart():
		var row_data := _get_resource_row_data(resource_key)
		if row_data.is_empty():
			continue

		var row := row_data.get("row", null) as Control
		if row == null or not is_instance_valid(row) or not row.visible:
			continue

		var label_group := row_data.get("label_group", null) as Control
		var sell_button := row_data.get("sell_button", null) as Control
		var auto_sell_button := row_data.get("auto_sell_button", null) as Control

		if _is_mouse_over_control(label_group):
			return { "resource_key": resource_key, "target_kind": RESOURCE_TOOLTIP_TARGET_LABEL }
		if _is_mouse_over_control(sell_button):
			return { "resource_key": resource_key, "target_kind": RESOURCE_TOOLTIP_TARGET_SELL }
		if _is_mouse_over_control(auto_sell_button):
			return { "resource_key": resource_key, "target_kind": RESOURCE_TOOLTIP_TARGET_AUTO_SELL }

	return {}

func _is_mouse_over_control(target: Control) -> bool:
	# Lightweight screen-space hover check used by the resource tooltip system.
	if target == null or not is_instance_valid(target):
		return false
	if not target.visible:
		return false
	return target.get_global_rect().has_point(get_viewport().get_mouse_position())

func _show_resource_tooltip(resource_key: String, target_kind: String) -> void:
	# Builds the current resource tooltip on demand so runtime sell values are
	# always sourced fresh from GameState.
	var bbcode_text := _build_resource_tooltip_bbcode(resource_key, target_kind)
	if bbcode_text.strip_edges() == "":
		_hide_resource_tooltip()
		return

	if _resource_tooltip_popup != null and is_instance_valid(_resource_tooltip_popup):
		_resource_tooltip_popup.queue_free()

	_resource_tooltip_resource_key = resource_key
	_resource_tooltip_target_kind = target_kind
	_resource_tooltip_popup = _build_resource_tooltip_popup(bbcode_text)
	_get_tooltip_host().add_child(_resource_tooltip_popup)
	_update_resource_tooltip_position()

func _hide_resource_tooltip() -> void:
	if _resource_tooltip_popup != null and is_instance_valid(_resource_tooltip_popup):
		_resource_tooltip_popup.queue_free()
	_resource_tooltip_popup = null
	_resource_tooltip_resource_key = ""
	_resource_tooltip_target_kind = ""

func _update_resource_tooltip_position() -> void:
	# Resource tooltips reuse the same cursor-follow placement as the satiety bar.
	_update_tooltip_popup_position(_resource_tooltip_popup)

func _build_resource_tooltip_popup(body_bbcode: String) -> Control:
	# Builds a compact body-only tooltip so the resource chart can show action
	# guidance without the satiety tooltip's extra title/underline chrome.
	var root := _make_floating_tooltip_root(RESOURCE_TOOLTIP_MIN_WIDTH)
	var margin := _make_standard_tooltip_margin_panel(root)

	var body := RichTextLabel.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.bbcode_enabled = true
	body.fit_content = true
	body.scroll_active = false
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_color_override("default_color", UpgradeTreeNodeWidget.TOOLTIP_BODY_COLOR)
	body.add_theme_font_size_override("normal_font_size", 13)
	body.add_theme_font_size_override("bold_font_size", 13)
	body.text = body_bbcode
	margin.add_child(body)

	return root

func _build_resource_tooltip_bbcode(resource_key: String, target_kind: String) -> String:
	# Produces the tooltip body for the hovered resource hotspot.
	if not GameState.resource_exists(resource_key):
		return ""

	var sell_line := "SELL VALUE: %s" % GameState.format_money_from_cents(GameState.get_resource_sell_value_cents(resource_key))
	var lines: Array[String] = []

	match target_kind:
		RESOURCE_TOOLTIP_TARGET_LABEL:
			lines.append(sell_line)
		RESOURCE_TOOLTIP_TARGET_SELL:
			lines.append(sell_line)
		RESOURCE_TOOLTIP_TARGET_AUTO_SELL:
			lines.append("AUTO-SELL")
		_:
			return ""

	return "\n".join(lines)

func _wrap_tooltip_line_with_bold_if_needed(line_text: String, should_bold: bool) -> String:
	# Small formatting helper so the label tooltip can bold exactly one full
	# line when sell or feed is the recommended action.
	if should_bold:
		return "[b]%s[/b]" % line_text
	return line_text

func _sync_satiety_bar() -> void:
	# Central refresh for the satiety bar. Updates the label text, the fill
	# fraction (tweened), and the fill color based on the current tier state.
	# Called from _on_satiety_changed and _on_satiety_tier_state_changed.
	if satiety_bar_root == null or not is_instance_valid(satiety_bar_root):
		return
	if satiety_label == null or not is_instance_valid(satiety_label):
		return

	# --- Text ---
	# Hide the "SATIETY" header while the bar is in its reward-claim state so
	# "CLICK FOR REWARD" stands alone and reads as the call to action.
	if GameState.is_satiety_tier_full():
		satiety_label.text = GameState.get_satiety_progress_text()
	else:
		satiety_label.text = "SATIETY\n%s" % GameState.get_satiety_progress_text()

	# --- Fill fraction ---
	var target_fraction: float = 0.0
	if GameState.is_satiety_all_complete():
		target_fraction = 1.0
	elif GameState.is_satiety_tier_full():
		target_fraction = 1.0
	else:
		var target_points: int = GameState.get_satiety_target_points()
		if target_points > 0:
			target_fraction = clampf(
				float(GameState.get_satiety_points()) / float(target_points),
				0.0, 1.0
			)

	_tween_satiety_bar_fraction(target_fraction, 0.18)

	# --- Fill color: green while filling, gold when full or complete ---
	if satiety_bar_fill != null and is_instance_valid(satiety_bar_fill):
		if GameState.is_satiety_tier_full() or GameState.is_satiety_all_complete():
			satiety_bar_fill.color = SATIETY_BAR_FILL_FULL_COLOR
		else:
			satiety_bar_fill.color = SATIETY_BAR_FILL_COLOR

	# --- Hover bounce gate: only bounce on hover while the bar is clickable ---
	# Cursor stays as the standard arrow regardless of state (set once during
	# _setup_satiety_bar); the shared hover-bounce helper is what signals
	# interactivity to the player now.
	_set_satiety_bar_hover_bounce_enabled(GameState.is_satiety_tier_full())

func _on_satiety_changed(_new_amount: int, _delta: int) -> void:
	_sync_satiety_bar()
	_sync_unlock_gated_ui_visibility()
	if _delta > 0:
		_play_standard_increase_pulse(satiety_label)

# Resource exchange handlers:
# These are generic UI routing helpers. Main does not perform the transaction
# math itself; it simply requests a sell operation for a given resource key.
func _on_resource_sell_pressed(resource_key: String) -> void:
	# Requests a 1-unit sell transaction for the provided resource.
	# This lets multiple rows/buttons reuse the same handler later.
	if _should_suppress_resource_pressed_action("sell", resource_key):
		return
	var sold := GameState.sell_one_resource(resource_key)
	if sold:
		_try_stop_first_sell_jiggle(resource_key)

func _on_resource_sell_hold_started(resource_key: String) -> void:
	_start_resource_hold("sell", resource_key)

func _on_resource_sell_hold_stopped(resource_key: String) -> void:
	_stop_resource_hold("sell", resource_key)

func _start_resource_hold(action_kind: String, resource_key: String) -> void:
	# Starts a shared hold-repeat session for resource selling.
	# The initial single-click action is still handled by the normal pressed
	# signal on release. Hold-repeat only begins after time has accumulated.
	#
	# Any stale pressed-suppression state is cleared here so a prior held release
	# can never poison a new, unrelated press.
	_clear_suppressed_resource_pressed_action()
	_resource_hold_active = true
	_resource_hold_action_kind = action_kind
	_resource_hold_resource_key = resource_key
	_resource_hold_elapsed_seconds = 0.0
	_resource_hold_tick_accumulator_seconds = 0.0
	_resource_hold_fired_repeat_during_current_press = false

func _stop_resource_hold(action_kind: String, resource_key: String) -> void:
	# Stops the active hold session if it matches the advertised row/button
	# lifecycle event. If at least one repeat tick already fired during this
	# press, suppress the upcoming pressed signal so held input does not also
	# perform an extra single-click action on release.
	if not _resource_hold_active:
		return
	if _resource_hold_action_kind != action_kind:
		return
	if _resource_hold_resource_key != resource_key:
		return

	if _resource_hold_fired_repeat_during_current_press:
		_suppress_next_resource_pressed_action = true
		_suppress_next_resource_pressed_kind = action_kind
		_suppress_next_resource_pressed_key = resource_key
		_suppress_next_resource_pressed_frame = Engine.get_process_frames()

	_resource_hold_active = false
	_resource_hold_action_kind = ""
	_resource_hold_resource_key = ""
	_resource_hold_elapsed_seconds = 0.0
	_resource_hold_tick_accumulator_seconds = 0.0
	_resource_hold_fired_repeat_during_current_press = false

func _should_suppress_resource_pressed_action(action_kind: String, resource_key: String) -> bool:
	# Prevents a held button from also triggering a redundant single-click
	# transaction on release after repeat ticks have already fired.
	if not _suppress_next_resource_pressed_action:
		return false
	# Suppression is only meant to eat the immediate pressed event generated by
	# the just-finished hold release. If that matching pressed event does not
	# arrive right away, clear the stale suppression so it cannot affect a later
	# genuine click.
	var current_frame := Engine.get_process_frames()
	if current_frame > (_suppress_next_resource_pressed_frame + 1):
		_clear_suppressed_resource_pressed_action()
		return false
	if _suppress_next_resource_pressed_kind != action_kind:
		return false
	if _suppress_next_resource_pressed_key != resource_key:
		return false

	_clear_suppressed_resource_pressed_action()
	return true

func _clear_suppressed_resource_pressed_action() -> void:
	# Clears the one-shot held-release suppression state.
	# This suppression is intentionally short-lived and should only ever apply to
	# the immediate pressed event generated by the just-finished hold release.
	_suppress_next_resource_pressed_action = false
	_suppress_next_resource_pressed_kind = ""
	_suppress_next_resource_pressed_key = ""
	_suppress_next_resource_pressed_frame = -1

func _update_resource_hold_repeat_runtime(delta: float) -> void:
	# Shared hold-repeat runtime for resource sell buttons.
	# It reads authored cadence from GameState and performs exactly one
	# single-unit transaction per repeat tick.
	#
	# Tier schedule:
	# - initial slow tier
	# - then medium tier
	# - then indefinite fast tier
	if not _resource_hold_active:
		return
	if delta <= 0.0:
		return

	_resource_hold_elapsed_seconds += delta
	_resource_hold_tick_accumulator_seconds += delta

	var repeat_interval_seconds := _get_resource_hold_repeat_interval_seconds(_resource_hold_elapsed_seconds)
	if not is_finite(repeat_interval_seconds):
		return
	if repeat_interval_seconds <= 0.0:
		return

	while _resource_hold_tick_accumulator_seconds >= repeat_interval_seconds:
		_resource_hold_tick_accumulator_seconds -= repeat_interval_seconds
		if not _perform_resource_hold_repeat_tick(_resource_hold_action_kind, _resource_hold_resource_key):
			continue
		_resource_hold_fired_repeat_during_current_press = true
		repeat_interval_seconds = _get_resource_hold_repeat_interval_seconds(_resource_hold_elapsed_seconds)
		if not is_finite(repeat_interval_seconds) or repeat_interval_seconds <= 0.0:
			return

func _get_resource_hold_repeat_interval_seconds(elapsed_hold_seconds: float) -> float:
	# Resolves which authored cadence tier is currently active and returns the
	# current repeat interval in seconds.
	var slow_duration := GameState.get_resource_hold_slow_duration_seconds()
	var slow_ticks := GameState.get_resource_hold_slow_ticks()
	var medium_duration := GameState.get_resource_hold_medium_duration_seconds()
	var medium_ticks := GameState.get_resource_hold_medium_ticks()
	var fast_ticks_per_second := GameState.get_resource_hold_fast_ticks_per_second()

	if elapsed_hold_seconds < slow_duration:
		if slow_ticks <= 0 or slow_duration <= 0.0:
			return INF
		return slow_duration / float(slow_ticks)

	if elapsed_hold_seconds < (slow_duration + medium_duration):
		if medium_ticks <= 0 or medium_duration <= 0.0:
			return INF
		return medium_duration / float(medium_ticks)

	if fast_ticks_per_second <= 0.0:
		return INF
	return 1.0 / fast_ticks_per_second

func _perform_resource_hold_repeat_tick(action_kind: String, resource_key: String) -> bool:
	# Executes exactly one 1-unit transaction for the active hold action.
	if action_kind == "sell":
		var sold := GameState.sell_one_resource(resource_key)
		if sold:
			_try_stop_first_sell_jiggle(resource_key)
		return sold
	return false
	
func _register_minion_rat(minion_rat_ctrl: Control) -> void:
	# Registers a live minion-rat instance with Main's central world registry.
	# We also register it as a feeding occupant so future overlap/blocker logic
	# can treat animals consistently regardless of species.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	if _minion_rats.has(minion_rat_ctrl):
		return

	_minion_rats.append(minion_rat_ctrl)
	if _get_minion_rat_subtype_id(minion_rat_ctrl) == "":
		_set_minion_rat_subtype_id(minion_rat_ctrl, MINION_RAT_SUBTYPE_STANDARD)
	_set_minion_rat_job(minion_rat_ctrl, MINION_JOB_NONE)
	_clear_minion_rat_resource_cleanup_mode(minion_rat_ctrl)
	_register_feeding_occupant(minion_rat_ctrl)

	minion_rat_ctrl.tree_exiting.connect(func():
		if minion_rat_ctrl != null and is_instance_valid(minion_rat_ctrl) and minion_rat_ctrl.is_queued_for_deletion():
			_unregister_minion_rat(minion_rat_ctrl)
	)

func _unregister_minion_rat(minion_rat_ctrl: Control) -> void:
	# Removes a minion rat from the live registry.
	if minion_rat_ctrl == null:
		return

	_clear_minion_rat_assignment_for_rat(minion_rat_ctrl)
	_clear_minion_rat_resource_assignment_for_rat(minion_rat_ctrl)
	_clear_minion_rat_resource_cleanup_mode(minion_rat_ctrl)
	_clear_minion_rat_job(minion_rat_ctrl)
	_minion_rat_last_pursuit_target_pos.erase(minion_rat_ctrl)
	_minion_rat_subtype_id.erase(minion_rat_ctrl)

	var idx := _minion_rats.find(minion_rat_ctrl)
	if idx != -1:
		_minion_rats.remove_at(idx)

	_unregister_feeding_occupant(minion_rat_ctrl)

func _normalize_minion_rat_subtype_id(subtype_id: String) -> String:
	match String(subtype_id).strip_edges().to_lower():
		MINION_RAT_SUBTYPE_MUTANT, MINION_RAT_SUBTYPE_KING:
			return String(subtype_id).strip_edges().to_lower()
		_:
			return MINION_RAT_SUBTYPE_STANDARD

func _get_minion_rat_display_title_for_subtype(subtype_id: String) -> String:
	match _normalize_minion_rat_subtype_id(subtype_id):
		MINION_RAT_SUBTYPE_MUTANT:
			return "MRM"
		MINION_RAT_SUBTYPE_KING:
			return "MRK"
		_:
			return "MINION RAT"

func _apply_minion_rat_subtype_presentation(minion_rat_ctrl: Control) -> void:
	# Keeps one reused MinionRat scene visually/routingly aligned with its
	# runtime subtype identity without needing authored scene variants.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	var subtype_id: String = _get_minion_rat_subtype_id(minion_rat_ctrl)
	var subtype_size: Vector2 = _get_minion_rat_size_for_subtype(subtype_id)
	minion_rat_ctrl.custom_minimum_size = subtype_size
	minion_rat_ctrl.size = subtype_size
	match subtype_id:
		MINION_RAT_SUBTYPE_MUTANT:
			minion_rat_ctrl.name = "MinionRatMutant_%d" % minion_rat_ctrl.get_instance_id()
		MINION_RAT_SUBTYPE_KING:
			minion_rat_ctrl.name = "MinionRatKing_%d" % minion_rat_ctrl.get_instance_id()
		_:
			minion_rat_ctrl.name = "MinionRat_%d" % minion_rat_ctrl.get_instance_id()
	if minion_rat_ctrl.has_method("set_visual_subtype"):
		minion_rat_ctrl.call("set_visual_subtype", subtype_id)
	if minion_rat_ctrl.has_method("set_display_title"):
		minion_rat_ctrl.call("set_display_title", _get_minion_rat_display_title_for_subtype(subtype_id))

func _set_minion_rat_subtype_id(minion_rat_ctrl: Control, subtype_id: String) -> void:
	# Subtype id is the central identity seam for minion variants. Size, speed,
	# eat timing, transport permissions, and rebalance targeting all branch here.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	var normalized_subtype: String = _normalize_minion_rat_subtype_id(subtype_id)
	_minion_rat_subtype_id[minion_rat_ctrl] = normalized_subtype
	_apply_minion_rat_subtype_presentation(minion_rat_ctrl)
	_trace_typed_minion_rat(
		"subtype_applied",
		minion_rat_ctrl,
		{
			"subtype": normalized_subtype,
			"size": _get_minion_rat_size(minion_rat_ctrl),
		}
	)

func _get_minion_rat_subtype_id(minion_rat_ctrl: Control) -> String:
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return ""
	var stored: String = String(_minion_rat_subtype_id.get(minion_rat_ctrl, "")).strip_edges().to_lower()
	if stored != "":
		return _normalize_minion_rat_subtype_id(stored)
	var lowered_name: String = String(minion_rat_ctrl.name).to_lower()
	if lowered_name.begins_with("minionratking") or lowered_name.begins_with("minion_rat_king"):
		return MINION_RAT_SUBTYPE_KING
	if lowered_name.begins_with("minionratmutant") or lowered_name.begins_with("minion_rat_mutant"):
		return MINION_RAT_SUBTYPE_MUTANT
	if lowered_name.begins_with("minionrat") or lowered_name.begins_with("minion_rat"):
		return MINION_RAT_SUBTYPE_STANDARD
	return ""

func _get_minion_rat_size_for_subtype(subtype_id: String) -> Vector2:
	match _normalize_minion_rat_subtype_id(subtype_id):
		MINION_RAT_SUBTYPE_MUTANT:
			return MINION_RAT_MUTANT_SIZE
		MINION_RAT_SUBTYPE_KING:
			return MINION_RAT_KING_SIZE
		_:
			return MINION_RAT_STANDARD_SIZE

func _get_minion_rat_state_debug_name(state: int) -> String:
	match state:
		MINION_RAT_STATE_IDLE:
			return "idle"
		MINION_RAT_STATE_ENTERING:
			return "entering"
		MINION_RAT_STATE_WANDERING:
			return "wandering"
		MINION_RAT_STATE_PURSUING:
			return "pursuing"
		MINION_RAT_STATE_EATING:
			return "eating"
		MINION_RAT_STATE_EXITING:
			return "exiting"
		_:
			return "unknown"

func _format_minion_trace_value(value: Variant) -> String:
	if value is Array:
		var parts: Array[String] = []
		for item in value:
			parts.append(_format_minion_trace_value(item))
		return "[" + ", ".join(parts) + "]"
	if value is Vector2:
		var vec: Vector2 = value
		return "(%.1f, %.1f)" % [vec.x, vec.y]
	if value is Rect2:
		var rect: Rect2 = value
		return "Rect2(pos=(%.1f, %.1f), size=(%.1f, %.1f))" % [
			rect.position.x,
			rect.position.y,
			rect.size.x,
			rect.size.y,
		]
	if value is Control:
		var ctrl := value as Control
		if ctrl == null or not is_instance_valid(ctrl):
			return "null"
		return "%s#%d" % [ctrl.name, ctrl.get_instance_id()]
	return str(value)

func _trace_typed_minion_rat(event_name: String, minion_rat_ctrl: Control, extra: Dictionary = {}) -> void:
	# Focused typed-minion tracing keeps the debug stream narrow enough to follow
	# one MRM/MRK through assignment, delivery, and re-entry without frame spam.
	if not DEBUG_TYPED_MINION_RAT_TRACE:
		return
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	var subtype_id: String = _get_minion_rat_subtype_id(minion_rat_ctrl)
	if subtype_id != MINION_RAT_SUBTYPE_MUTANT and subtype_id != MINION_RAT_SUBTYPE_KING:
		return

	var assigned_fudge := _get_assigned_fudge_for_minion_rat(minion_rat_ctrl)
	var assigned_resource := _get_assigned_resource_for_minion_rat(minion_rat_ctrl)
	var route_count: int = 0
	var route_head := Vector2.ZERO
	if minion_rat_ctrl.has_method("get_route_waypoints"):
		var route: Array[Vector2] = minion_rat_ctrl.call("get_route_waypoints")
		route_count = route.size()
		if not route.is_empty():
			route_head = route[0]

	var message := (
		"[TypedMinionTrace] %s | rat=%s#%d subtype=%s state=%s job=%s inside=%s pos=%s route_count=%d"
		% [
			event_name,
			minion_rat_ctrl.name,
			minion_rat_ctrl.get_instance_id(),
			subtype_id,
			_get_minion_rat_state_debug_name(_get_minion_rat_state(minion_rat_ctrl)),
			_get_minion_rat_job(minion_rat_ctrl),
			str(_is_minion_rat_inside_feeding_area(minion_rat_ctrl)),
			_format_minion_trace_value(minion_rat_ctrl.global_position),
			route_count,
		]
	)
	if route_count > 0:
		message += " route_head=%s" % _format_minion_trace_value(route_head)
	if assigned_fudge != null:
		message += " fudge=%s[%s]" % [
			_format_minion_trace_value(assigned_fudge),
			_get_fudge_type_id(assigned_fudge),
		]
	if assigned_resource != null:
		message += " resource=%s" % _format_minion_trace_value(assigned_resource)
	for key in extra.keys():
		message += " %s=%s" % [str(key), _format_minion_trace_value(extra[key])]
	print(message)

func _set_minion_rat_return_route_with_trace(
	minion_rat_ctrl: Control,
	target_pos: Vector2,
	reason: String
) -> void:
	# Return-route tracing only logs when the destination meaningfully changes,
	# so a stuck rat still surfaces without flooding identical lines every frame.
	var should_log: bool = false
	if (
		DEBUG_TYPED_MINION_RAT_TRACE
		and minion_rat_ctrl != null
		and is_instance_valid(minion_rat_ctrl)
		and minion_rat_ctrl.has_method("get_route_waypoints")
	):
		var current_route: Array[Vector2] = minion_rat_ctrl.call("get_route_waypoints")
		if current_route.size() != 1:
			should_log = true
		elif current_route[0].distance_to(target_pos) > 0.1:
			should_log = true

	_set_actor_route_waypoints(minion_rat_ctrl, [target_pos])
	if should_log:
		_trace_typed_minion_rat(
			"return_route_set",
			minion_rat_ctrl,
			{
				"reason": reason,
				"target": target_pos,
			}
		)

func _get_minion_rat_target_counts_by_subtype() -> Dictionary:
	# Resolves the authored target mix for the shared minion population.
	var fa_cap: int = GameState.get_minion_rat_cap()
	var king_target: int = 0
	if GameState.is_minion_rat_king_enabled():
		king_target = mini(fa_cap, GameState.get_minion_rat_king_cap())
	var remaining: int = maxi(0, fa_cap - king_target)
	var mutant_target: int = 0
	if GameState.is_minion_rat_mutant_enabled():
		mutant_target = mini(remaining, GameState.get_minion_rat_mutant_cap())
	remaining = maxi(0, remaining - mutant_target)
	return {
		MINION_RAT_SUBTYPE_STANDARD: remaining,
		MINION_RAT_SUBTYPE_MUTANT: mutant_target,
		MINION_RAT_SUBTYPE_KING: king_target,
	}

func _get_live_minion_rat_counts_by_subtype(include_exiting: bool = false) -> Dictionary:
	var counts: Dictionary = {
		MINION_RAT_SUBTYPE_STANDARD: 0,
		MINION_RAT_SUBTYPE_MUTANT: 0,
		MINION_RAT_SUBTYPE_KING: 0,
	}
	for minion_rat_ctrl in _minion_rats:
		if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
			continue
		if not include_exiting and _get_minion_rat_state(minion_rat_ctrl) == MINION_RAT_STATE_EXITING:
			continue
		var subtype_id: String = _get_minion_rat_subtype_id(minion_rat_ctrl)
		if subtype_id == "":
			subtype_id = MINION_RAT_SUBTYPE_STANDARD
		counts[subtype_id] = int(counts.get(subtype_id, 0)) + 1
	return counts

func _actor_route_ends_near(actor_ctrl: Control, target_pos: Vector2, epsilon: float = 1.0) -> bool:
	if actor_ctrl == null or not is_instance_valid(actor_ctrl):
		return false
	if not actor_ctrl.has_method("get_route_waypoints"):
		return false
	var route: Variant = actor_ctrl.call("get_route_waypoints")
	if not (route is Array):
		return false
	var waypoints: Array = route
	if waypoints.is_empty():
		return false
	if not (waypoints[waypoints.size() - 1] is Vector2):
		return false
	return (waypoints[waypoints.size() - 1] as Vector2).distance_to(target_pos) <= epsilon

func _move_actor_directly_toward_target(
	actor_ctrl: Control,
	target_pos: Vector2,
	delta: float,
	move_speed_px_per_second: float,
	epsilon: float = 1.0
) -> bool:
	if actor_ctrl == null or not is_instance_valid(actor_ctrl):
		return true

	var to_target: Vector2 = target_pos - actor_ctrl.global_position
	var dist: float = to_target.length()
	if dist <= epsilon:
		actor_ctrl.global_position = target_pos
		return true

	var step: float = maxf(0.0, delta) * maxf(0.0, move_speed_px_per_second)
	if step <= 0.0:
		return false
	if step >= dist:
		actor_ctrl.global_position = target_pos
		return true

	actor_ctrl.global_position += to_target.normalized() * step
	return false

func _track_fudge_for_animal_runtime(fudge_ctrl: Control) -> void:
	# Legacy minion seam: if old fudge nodes are spawned during debugging, keep
	# dormant assignment maps from retaining stale references after deletion.
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return

	_clear_unattended_wild_rat_timer_for_fudge(fudge_ctrl)

	fudge_ctrl.tree_exiting.connect(func():
		if fudge_ctrl != null and is_instance_valid(fudge_ctrl) and fudge_ctrl.is_queued_for_deletion():
			_clear_wild_rat_tracking_for_fudge(fudge_ctrl)
			_clear_minion_rat_tracking_for_fudge(fudge_ctrl)
			_clear_removed_animal_tracking_for_fudge(fudge_ctrl)
	)

func _get_fudge_size_with_fallback(fudge_ctrl: Control) -> Vector2:
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return GameState.fudge_fallback_size_px

	var fudge_size := fudge_ctrl.size
	if fudge_size == Vector2.ZERO and fudge_ctrl.custom_minimum_size != Vector2.ZERO:
		fudge_size = fudge_ctrl.custom_minimum_size
	if fudge_size == Vector2.ZERO:
		fudge_size = GameState.fudge_fallback_size_px
	return fudge_size

func _assign_fudge_to_minion_rat(fudge_ctrl: Control, minion_rat_ctrl: Control) -> void:
	# Dormant legacy job path. Resource pickup uses the analogous resource
	# ownership helpers below; this remains only until old minions are deleted.
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return

	var existing_minion_rat := _get_assigned_minion_rat_for_fudge(fudge_ctrl)
	var existing_fudge := _get_assigned_fudge_for_minion_rat(minion_rat_ctrl)
	if existing_minion_rat == minion_rat_ctrl and existing_fudge == fudge_ctrl:
		return

	# Wild-rat ownership is now a no-op seam, but keep the call so old debug
	# spawns still pass through the same cleanup order.
	_clear_wild_rat_assignment_for_fudge(fudge_ctrl)
	_clear_minion_rat_assignment_for_fudge(fudge_ctrl)
	_clear_minion_rat_assignment_for_rat(minion_rat_ctrl)

	_fudge_to_minion_rat[fudge_ctrl] = minion_rat_ctrl
	_minion_rat_to_fudge[minion_rat_ctrl] = fudge_ctrl

	if minion_rat_ctrl.has_method("assign_fudge"):
		minion_rat_ctrl.call("assign_fudge", fudge_ctrl)
	_request_minion_rat_overwatch_refresh()

func _clear_minion_rat_assignment_for_fudge(fudge_ctrl: Control) -> void:
	# Clears whichever dormant minion currently owns this legacy fudge target.
	if fudge_ctrl == null:
		return
	if not _fudge_to_minion_rat.has(fudge_ctrl):
		return

	var minion_rat_ctrl := _fudge_to_minion_rat.get(fudge_ctrl, null) as Control
	_fudge_to_minion_rat.erase(fudge_ctrl)

	if minion_rat_ctrl != null and _minion_rat_to_fudge.get(minion_rat_ctrl, null) == fudge_ctrl:
		_minion_rat_to_fudge.erase(minion_rat_ctrl)
		_clear_remembered_rat_fudge_face_left(_minion_rat_fudge_face_left, minion_rat_ctrl)

	if minion_rat_ctrl != null and is_instance_valid(minion_rat_ctrl) and minion_rat_ctrl.has_method("clear_assigned_fudge"):
		minion_rat_ctrl.call("clear_assigned_fudge")
		_refresh_minion_rat_job_display(minion_rat_ctrl)
	_request_minion_rat_overwatch_refresh()

func _clear_minion_rat_assignment_for_rat(minion_rat_ctrl: Control) -> void:
	# Clears whichever legacy fudge target this dormant minion currently owns.
	if minion_rat_ctrl == null:
		return
	if not _minion_rat_to_fudge.has(minion_rat_ctrl):
		return

	var fudge_ctrl := _minion_rat_to_fudge.get(minion_rat_ctrl, null) as Control
	_minion_rat_to_fudge.erase(minion_rat_ctrl)
	_clear_remembered_rat_fudge_face_left(_minion_rat_fudge_face_left, minion_rat_ctrl)

	if fudge_ctrl != null and _fudge_to_minion_rat.get(fudge_ctrl, null) == minion_rat_ctrl:
		_fudge_to_minion_rat.erase(fudge_ctrl)

	if minion_rat_ctrl != null and is_instance_valid(minion_rat_ctrl) and minion_rat_ctrl.has_method("clear_assigned_fudge"):
		minion_rat_ctrl.call("clear_assigned_fudge")
		_refresh_minion_rat_job_display(minion_rat_ctrl)
	_request_minion_rat_overwatch_refresh()

func _get_assigned_minion_rat_for_fudge(fudge_ctrl: Control) -> Control:
	if fudge_ctrl == null:
		return null
	var minion_rat_ctrl := _fudge_to_minion_rat.get(fudge_ctrl, null) as Control
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return null
	return minion_rat_ctrl

func _get_assigned_fudge_for_minion_rat(minion_rat_ctrl: Control) -> Control:
	if minion_rat_ctrl == null:
		return null
	var fudge_ctrl := _minion_rat_to_fudge.get(minion_rat_ctrl, null) as Control
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return null
	return fudge_ctrl

func _has_minion_rat_assignment_for_fudge(fudge_ctrl: Control) -> bool:
	return _get_assigned_minion_rat_for_fudge(fudge_ctrl) != null

func _clear_minion_rat_tracking_for_fudge(fudge_ctrl: Control) -> void:
	# Dormant legacy cleanup path for old minion fudge assignments.
	_clear_minion_rat_assignment_for_fudge(fudge_ctrl)
	_request_minion_rat_overwatch_refresh()

func _assign_resource_to_minion_rat(resource_ctrl: Control, minion_rat_ctrl: Control) -> void:
	# Dormant legacy assignment model between a loose resource collectible and a
	# minion rat. BoneSlaveDirector owns live resource collection now.
	# - one loose resource may belong to at most one minion rat
	# - one minion rat may own at most one loose resource target
	# - rebinding either side first clears any previous relationship
	if resource_ctrl == null or not is_instance_valid(resource_ctrl):
		return
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return

	var existing_minion_rat := _get_assigned_minion_rat_for_resource(resource_ctrl)
	var existing_resource := _get_assigned_resource_for_minion_rat(minion_rat_ctrl)
	if existing_minion_rat == minion_rat_ctrl and existing_resource == resource_ctrl:
		return

	_clear_minion_rat_resource_assignment_for_resource(resource_ctrl)
	_clear_minion_rat_resource_assignment_for_rat(minion_rat_ctrl)

	_resource_to_minion_rat[resource_ctrl] = minion_rat_ctrl
	_minion_rat_to_resource[minion_rat_ctrl] = resource_ctrl

func _begin_minion_rat_resource_cleanup_mode(minion_rat_ctrl: Control, resource_ctrl: Control) -> void:
	# Seeds one minion rat's temporary local pickup pocket from the first claimed
	# resource so nearby drops can be chained before normal job priority resumes.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	if resource_ctrl == null or not is_instance_valid(resource_ctrl):
		return
	if _is_minion_rat_resource_cleanup_mode_active(minion_rat_ctrl):
		return

	_minion_rat_resource_cleanup_center[minion_rat_ctrl] = resource_ctrl.global_position
	_minion_rat_resource_cleanup_elapsed_seconds[minion_rat_ctrl] = 0.0
	_trace_typed_minion_rat(
		"resource_cleanup_started",
		minion_rat_ctrl,
		{
			"origin": resource_ctrl.global_position,
			"radius_px": GameState.get_minion_resource_pickup_cleanup_radius_px(),
			"duration_seconds": GameState.get_minion_resource_pickup_cleanup_duration_seconds(),
		}
	)

func _clear_minion_rat_resource_cleanup_mode(minion_rat_ctrl: Control) -> void:
	# Clears the temporary local pickup pocket so later job selection returns to
	# normal resource-pickup selection. Old transport/eat jobs are dormant.
	if minion_rat_ctrl == null:
		return
	_minion_rat_resource_cleanup_center.erase(minion_rat_ctrl)
	_minion_rat_resource_cleanup_elapsed_seconds.erase(minion_rat_ctrl)

func _is_minion_rat_resource_cleanup_mode_active(minion_rat_ctrl: Control) -> bool:
	if minion_rat_ctrl == null:
		return false
	if not is_instance_valid(minion_rat_ctrl):
		return false
	if not _minion_rat_resource_cleanup_center.has(minion_rat_ctrl):
		return false
	return _get_minion_rat_resource_cleanup_elapsed_seconds(minion_rat_ctrl) < GameState.get_minion_resource_pickup_cleanup_duration_seconds()

func _get_minion_rat_resource_cleanup_center(minion_rat_ctrl: Control) -> Vector2:
	if minion_rat_ctrl == null:
		return Vector2.ZERO
	if not _minion_rat_resource_cleanup_center.has(minion_rat_ctrl):
		return Vector2.ZERO
	var cleanup_center: Variant = _minion_rat_resource_cleanup_center.get(minion_rat_ctrl, Vector2.ZERO)
	if cleanup_center is Vector2:
		return cleanup_center
	return Vector2.ZERO

func _get_minion_rat_resource_cleanup_elapsed_seconds(minion_rat_ctrl: Control) -> float:
	if minion_rat_ctrl == null:
		return 0.0
	return float(_minion_rat_resource_cleanup_elapsed_seconds.get(minion_rat_ctrl, 0.0))

func _advance_minion_rat_resource_cleanup_elapsed(minion_rat_ctrl: Control, delta: float) -> void:
	if not _minion_rat_resource_cleanup_center.has(minion_rat_ctrl):
		return
	_minion_rat_resource_cleanup_elapsed_seconds[minion_rat_ctrl] = (
		_get_minion_rat_resource_cleanup_elapsed_seconds(minion_rat_ctrl)
		+ maxf(0.0, delta)
	)

func _is_resource_collectible_inside_minion_resource_cleanup_radius(
	resource_ctrl: Control,
	cleanup_center: Vector2
) -> bool:
	if resource_ctrl == null or not is_instance_valid(resource_ctrl):
		return false
	var radius_px: float = GameState.get_minion_resource_pickup_cleanup_radius_px()
	return resource_ctrl.global_position.distance_squared_to(cleanup_center) <= radius_px * radius_px

func _find_nearest_resource_collectible_for_minion_rat_within_cleanup_radius(
	minion_rat_ctrl: Control,
	cleanup_center: Vector2
) -> Control:
	# Keeps a cleanup-mode minion focused on the best eligible resource still
	# inside its anchored local pickup pocket.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return null

	var best_resource: Control = null
	var best_dist_sq: float = INF

	for ctrl in _feeding_occupants:
		var resource_ctrl := ctrl as Control
		if not _is_resource_collectible_eligible_for_minion_rat_assignment(resource_ctrl, minion_rat_ctrl):
			continue
		if not _is_resource_collectible_inside_minion_resource_cleanup_radius(resource_ctrl, cleanup_center):
			continue

		var dist_sq: float = minion_rat_ctrl.global_position.distance_squared_to(resource_ctrl.global_position)
		if best_resource == null or dist_sq < best_dist_sq:
			best_resource = resource_ctrl
			best_dist_sq = dist_sq

	return best_resource

func _try_assign_next_resource_cleanup_target_to_minion_rat(minion_rat_ctrl: Control) -> bool:
	# Reclaims the next eligible loose resource inside a minion rat's active
	# cleanup pocket. Returning false means the pocket expired or emptied out.
	if not _is_minion_rat_resource_cleanup_mode_active(minion_rat_ctrl):
		_clear_minion_rat_resource_cleanup_mode(minion_rat_ctrl)
		return false

	var cleanup_center: Vector2 = _get_minion_rat_resource_cleanup_center(minion_rat_ctrl)
	var resource_candidate := _find_nearest_resource_collectible_for_minion_rat_within_cleanup_radius(
		minion_rat_ctrl,
		cleanup_center
	)
	if resource_candidate == null:
		_clear_minion_rat_resource_cleanup_mode(minion_rat_ctrl)
		return false

	_assign_resource_to_minion_rat(resource_candidate, minion_rat_ctrl)
	_set_minion_rat_job(minion_rat_ctrl, MINION_JOB_COLLECT_RESOURCE)
	_trace_typed_minion_rat(
		"assignment_selected",
		minion_rat_ctrl,
		{
			"reason": "collect_resource_cleanup",
			"target": resource_candidate,
			"origin": cleanup_center,
		}
	)
	return true

func _clear_minion_rat_resource_assignment_for_resource(resource_ctrl: Control) -> void:
	# Clears whichever minion rat currently owns this loose resource, if any.
	if resource_ctrl == null:
		return
	if not _resource_to_minion_rat.has(resource_ctrl):
		return

	var minion_rat_ctrl := _resource_to_minion_rat.get(resource_ctrl, null) as Control
	_resource_to_minion_rat.erase(resource_ctrl)

	if minion_rat_ctrl != null and _minion_rat_to_resource.get(minion_rat_ctrl, null) == resource_ctrl:
		_minion_rat_to_resource.erase(minion_rat_ctrl)

func _clear_minion_rat_resource_assignment_for_rat(minion_rat_ctrl: Control) -> void:
	# Clears whichever loose resource this minion rat currently owns, if any.
	if minion_rat_ctrl == null:
		return
	if not _minion_rat_to_resource.has(minion_rat_ctrl):
		return

	var resource_ctrl := _minion_rat_to_resource.get(minion_rat_ctrl, null) as Control
	_minion_rat_to_resource.erase(minion_rat_ctrl)

	if resource_ctrl != null and _resource_to_minion_rat.get(resource_ctrl, null) == minion_rat_ctrl:
		_resource_to_minion_rat.erase(resource_ctrl)

func _get_assigned_minion_rat_for_resource(resource_ctrl: Control) -> Control:
	if resource_ctrl == null:
		return null
	var minion_rat_ref: Variant = _resource_to_minion_rat.get(resource_ctrl, null)
	if minion_rat_ref == null or not is_instance_valid(minion_rat_ref):
		return null
	var minion_rat_ctrl := minion_rat_ref as Control
	if minion_rat_ctrl == null:
		return null
	return minion_rat_ctrl

func _get_assigned_resource_for_minion_rat(minion_rat_ctrl: Control) -> Control:
	if minion_rat_ctrl == null:
		return null
	var resource_ref: Variant = _minion_rat_to_resource.get(minion_rat_ctrl, null)
	if resource_ref == null or not is_instance_valid(resource_ref):
		return null
	var resource_ctrl := resource_ref as Control
	if resource_ctrl == null:
		return null
	return resource_ctrl

func _clear_minion_rat_tracking_for_resource(resource_ctrl: Control) -> void:
	# Full cleanup path for a loose resource collectible that should no longer
	# participate in minion-rat selection/tracking (picked up, despawned, deleted, etc.).
	_clear_minion_rat_resource_assignment_for_resource(resource_ctrl)
	_request_minion_rat_overwatch_refresh()

func _normalize_minion_job(job: String) -> String:
	match job:
		MINION_JOB_NONE, MINION_JOB_EAT_FUDGE, MINION_JOB_TRANSPORT_FUDGE, MINION_JOB_COLLECT_RESOURCE:
			return job
		_:
			return MINION_JOB_NONE

func _set_minion_rat_job(minion_rat_ctrl: Control, job: String) -> void:
	# World-owned minion "job" label, intentionally separate from locomotion
	# state. These legacy values still exist while minions are dormant:
	# - collect_resource
	# - eat_fudge
	# - transport_fudge
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	var old_job: String = _get_minion_rat_job(minion_rat_ctrl)
	var new_job: String = _normalize_minion_job(job)
	_minion_rat_job[minion_rat_ctrl] = new_job
	_refresh_minion_rat_job_display(minion_rat_ctrl)
	if old_job != new_job:
		_trace_typed_minion_rat(
			"job_changed",
			minion_rat_ctrl,
			{
				"old_job": old_job,
				"new_job": new_job,
			}
		)

func _get_minion_rat_job(minion_rat_ctrl: Control) -> String:
	if minion_rat_ctrl == null:
		return MINION_JOB_NONE
	if not is_instance_valid(minion_rat_ctrl):
		return MINION_JOB_NONE
	return _normalize_minion_job(str(_minion_rat_job.get(minion_rat_ctrl, MINION_JOB_NONE)))

func _clear_minion_rat_job(minion_rat_ctrl: Control) -> void:
	if minion_rat_ctrl == null:
		return
	var old_job: String = _get_minion_rat_job(minion_rat_ctrl)
	_minion_rat_job.erase(minion_rat_ctrl)
	_refresh_minion_rat_job_display(minion_rat_ctrl)
	if old_job != MINION_JOB_NONE:
		_trace_typed_minion_rat(
			"job_changed",
			minion_rat_ctrl,
			{
				"old_job": old_job,
				"new_job": MINION_JOB_NONE,
			}
		)

func _is_minion_rat_job_none(minion_rat_ctrl: Control) -> bool:
	return _get_minion_rat_job(minion_rat_ctrl) == MINION_JOB_NONE

func _is_minion_rat_job_eat_fudge(minion_rat_ctrl: Control) -> bool:
	return _get_minion_rat_job(minion_rat_ctrl) == MINION_JOB_EAT_FUDGE

func _is_minion_rat_job_transport_fudge(minion_rat_ctrl: Control) -> bool:
	return _get_minion_rat_job(minion_rat_ctrl) == MINION_JOB_TRANSPORT_FUDGE

func _is_minion_rat_job_collect_resource(minion_rat_ctrl: Control) -> bool:
	return _get_minion_rat_job(minion_rat_ctrl) == MINION_JOB_COLLECT_RESOURCE

func _get_minion_rat_job_display_name(minion_rat_ctrl: Control) -> String:
	match _get_minion_rat_job(minion_rat_ctrl):
		MINION_JOB_EAT_FUDGE:
			return "EAT"
		MINION_JOB_TRANSPORT_FUDGE:
			return "TRANSPORT"
		MINION_JOB_COLLECT_RESOURCE:
			return "PICKUP"
		_:
			return ""

func _clear_removed_animal_tracking_for_fudge(_fudge_ctrl: Control) -> void:
	# Old container-feeding reservations are gone; dormant minion code can still
	# call this cleanup seam without reviving removed animal bookkeeping.
	return

func _clear_wild_rat_tracking_for_fudge(_fudge_ctrl: Control) -> void:
	# Wild-rat fudge behavior is disconnected for the refactor baseline.
	return

func _clear_wild_rat_assignment_for_fudge(_fudge_ctrl: Control) -> void:
	return

func _clear_unattended_wild_rat_timer_for_fudge(_fudge_ctrl: Control) -> void:
	return

func _prune_invalid_contained_fudges() -> void:
	_contained_fudges.clear()

func _get_contained_fudge_total_value_in_fudges() -> int:
	return 0

func _can_accept_fudge_into_active_container(_fudge_ctrl: Control) -> bool:
	return false

func _accept_fudge_into_active_container(_fudge_ctrl: Control) -> void:
	return

func _settle_fudge_into_feeding_area(_fudge_ctrl: Control) -> void:
	# Door/fudge landing is removed; dormant minion carry code can still safely
	# fall through this seam until the old minion runtime is deleted.
	return

func _prune_invalid_minion_rat_runtime_state() -> void:
	# Defensive cleanup so minion-rat runtime registries cannot retain dead refs
	# if objects are freed through alternate code paths.
	#
	# This is the main consistency sweep for dormant minion bookkeeping. It keeps
	# the following legacy structures aligned until old minions are deleted:
	# - live minion registry
	# - fudge <-> minion one-to-one ownership
	# - resource <-> minion one-to-one ownership
	# - minion -> job labeling
	# - minion -> resource-cleanup pocket timers/anchors
	#
	# Treat this as the first place to harden if stale minion
	# state ever appears again.
	for i in range(_minion_rats.size() - 1, -1, -1):
		var minion_rat_ctrl := _minion_rats[i] as Control
		if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
			_minion_rats.remove_at(i)

	var stale_fudge_keys: Array = []
	for fudge_ctrl in _fudge_to_minion_rat.keys():
		var minion_rat_ctrl := _fudge_to_minion_rat.get(fudge_ctrl, null) as Control
		if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
			stale_fudge_keys.append(fudge_ctrl)
			continue
		if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
			stale_fudge_keys.append(fudge_ctrl)
			continue
		if _minion_rat_to_fudge.get(minion_rat_ctrl, null) != fudge_ctrl:
			stale_fudge_keys.append(fudge_ctrl)
	for fudge_ctrl in stale_fudge_keys:
		_fudge_to_minion_rat.erase(fudge_ctrl)

	var stale_minion_rat_keys: Array = []
	for minion_rat_ctrl in _minion_rat_to_fudge.keys():
		var fudge_ctrl := _minion_rat_to_fudge.get(minion_rat_ctrl, null) as Control
		if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
			stale_minion_rat_keys.append(minion_rat_ctrl)
			continue
		if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
			stale_minion_rat_keys.append(minion_rat_ctrl)
			continue
		if _fudge_to_minion_rat.get(fudge_ctrl, null) != minion_rat_ctrl:
			stale_minion_rat_keys.append(minion_rat_ctrl)
	for minion_rat_ctrl in stale_minion_rat_keys:
		_minion_rat_to_fudge.erase(minion_rat_ctrl)

	var stale_resource_keys: Array = []
	for resource_ctrl in _resource_to_minion_rat.keys():
		if resource_ctrl == null or not is_instance_valid(resource_ctrl):
			stale_resource_keys.append(resource_ctrl)
			continue
		var minion_rat_ref: Variant = _resource_to_minion_rat.get(resource_ctrl, null)
		if minion_rat_ref == null or not is_instance_valid(minion_rat_ref):
			stale_resource_keys.append(resource_ctrl)
			continue
		var minion_rat_ctrl := minion_rat_ref as Control
		if minion_rat_ctrl == null:
			stale_resource_keys.append(resource_ctrl)
			continue
		if _minion_rat_to_resource.get(minion_rat_ctrl, null) != resource_ctrl:
			stale_resource_keys.append(resource_ctrl)
	for resource_ctrl in stale_resource_keys:
		_resource_to_minion_rat.erase(resource_ctrl)

	var stale_resource_minion_keys: Array = []
	for minion_rat_ctrl in _minion_rat_to_resource.keys():
		if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
			stale_resource_minion_keys.append(minion_rat_ctrl)
			continue
		var resource_ref: Variant = _minion_rat_to_resource.get(minion_rat_ctrl, null)
		if resource_ref == null or not is_instance_valid(resource_ref):
			stale_resource_minion_keys.append(minion_rat_ctrl)
			continue
		var resource_ctrl := resource_ref as Control
		if resource_ctrl == null:
			stale_resource_minion_keys.append(minion_rat_ctrl)
			continue
		if _resource_to_minion_rat.get(resource_ctrl, null) != minion_rat_ctrl:
			stale_resource_minion_keys.append(minion_rat_ctrl)
	for minion_rat_ctrl in stale_resource_minion_keys:
		_minion_rat_to_resource.erase(minion_rat_ctrl)

	var stale_job_keys: Array = []
	for minion_rat_ctrl in _minion_rat_job.keys():
		if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
			stale_job_keys.append(minion_rat_ctrl)
			continue
		if not _minion_rats.has(minion_rat_ctrl):
			stale_job_keys.append(minion_rat_ctrl)
	for minion_rat_ctrl in stale_job_keys:
		_minion_rat_job.erase(minion_rat_ctrl)

	var stale_subtype_keys: Array = []
	for minion_rat_ctrl in _minion_rat_subtype_id.keys():
		if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
			stale_subtype_keys.append(minion_rat_ctrl)
			continue
		if not _minion_rats.has(minion_rat_ctrl):
			stale_subtype_keys.append(minion_rat_ctrl)
	for minion_rat_ctrl in stale_subtype_keys:
		_minion_rat_subtype_id.erase(minion_rat_ctrl)

	var stale_cleanup_keys: Array = []
	for minion_rat_ctrl in _minion_rat_resource_cleanup_center.keys():
		if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
			stale_cleanup_keys.append(minion_rat_ctrl)
			continue
		if not _minion_rats.has(minion_rat_ctrl):
			stale_cleanup_keys.append(minion_rat_ctrl)
	for minion_rat_ctrl in stale_cleanup_keys:
		_clear_minion_rat_resource_cleanup_mode(minion_rat_ctrl)

func _minion_rats_line() -> String:
	if _minion_rats.is_empty():
		return "Minion_Rats = (none)"

	var parts: Array[String] = []
	for minion_rat_ctrl in _minion_rats:
		if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
			continue
		parts.append(minion_rat_ctrl.name)
	if parts.is_empty():
		return "Minion_Rats = (none)"
	return "Minion_Rats = " + ", ".join(parts)

func _minion_rat_states_line() -> String:
	if _minion_rats.is_empty():
		return "Minion_Rat_States = (none)"

	var parts: Array[String] = []
	for minion_rat_ctrl in _minion_rats:
		if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
			continue
		var state_name := "UNKNOWN"
		if minion_rat_ctrl.has_method("get_state_name"):
			state_name = str(minion_rat_ctrl.call("get_state_name"))
		parts.append("%s:%s" % [minion_rat_ctrl.name, state_name])
	if parts.is_empty():
		return "Minion_Rat_States = (none)"
	return "Minion_Rat_States = " + ", ".join(parts)

func _is_loose_fudge_ctrl_for_animal_runtime(ctrl: Control) -> bool:
	# Conservative "is this a normal loose fudge piece?" test.
	# Keep this narrow so crumbs / other passive objects do not accidentally
	# start participating in animal targeting just because they are passive.
	if ctrl == null or not is_instance_valid(ctrl):
		return false
	return (
		ctrl.has_method("is_contained") and
		ctrl.has_signal("drag_started") and
		ctrl.has_signal("drag_released")
	)

func _get_fudge_type_id(fudge_ctrl: Control) -> String:
	# Runtime metadata helpers below keep the rest of main.gd from poking at
	# scene exports directly. That gives us one seam for typed-fudge behavior.
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return GameState.FUDGE_TYPE_REGULAR
	if fudge_ctrl.has_method("get_fudge_type_id"):
		return String(fudge_ctrl.call("get_fudge_type_id")).strip_edges().to_lower()
	return GameState.FUDGE_TYPE_REGULAR

func _get_fudge_value_in_fudges(fudge_ctrl: Control) -> int:
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return 1
	if fudge_ctrl.has_method("get_fudge_value_in_fudges"):
		return maxi(1, int(fudge_ctrl.call("get_fudge_value_in_fudges")))
	return 1

func _can_minion_transport_fudge_authored(fudge_ctrl: Control) -> bool:
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return false
	if fudge_ctrl.has_method("can_minion_transport"):
		return bool(fudge_ctrl.call("can_minion_transport"))
	return true

func _can_minion_rat_transport_fudge(minion_rat_ctrl: Control, fudge_ctrl: Control) -> bool:
	# Typed minion transport rules are centralized here so selection, carry
	# runtime, and reservation accounting all agree on which subtype may handle
	# which loose fudge variant.
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return false
	var fudge_type_id: String = _get_fudge_type_id(fudge_ctrl)
	match _get_minion_rat_subtype_id(minion_rat_ctrl):
		MINION_RAT_SUBTYPE_MUTANT:
			return (
				(fudge_type_id == GameState.FUDGE_TYPE_REGULAR and _can_minion_transport_fudge_authored(fudge_ctrl))
				or fudge_type_id == GameState.FUDGE_TYPE_SUPER
			)
		MINION_RAT_SUBTYPE_KING:
			return (
				(fudge_type_id == GameState.FUDGE_TYPE_REGULAR and _can_minion_transport_fudge_authored(fudge_ctrl))
				or fudge_type_id == GameState.FUDGE_TYPE_SUPER
				or fudge_type_id == GameState.FUDGE_TYPE_MEGA
			)
		_:
			return fudge_type_id == GameState.FUDGE_TYPE_REGULAR and _can_minion_transport_fudge_authored(fudge_ctrl)

func _can_minion_eat_fudge(fudge_ctrl: Control) -> bool:
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return false
	if fudge_ctrl.has_method("can_minion_eat"):
		return bool(fudge_ctrl.call("can_minion_eat"))
	return true

func _is_multi_value_fudge(fudge_ctrl: Control) -> bool:
	return _get_fudge_value_in_fudges(fudge_ctrl) > 1

func _spawn_one_minion_rat(subtype_id: String = MINION_RAT_SUBTYPE_STANDARD) -> bool:
	# Dormant legacy spawner. With minion cap 0 this should not run in the live
	# loop, but it is kept parseable until the old minion runtime is removed.
	if legacy_minion_rat_scene == null:
		push_warning("Main: legacy_minion_rat_scene is not set on the Main node.")
		return false
	if animal_layer == null or not is_instance_valid(animal_layer):
		push_warning("Main: AnimalLayer is missing; cannot spawn minion rats.")
		return false

	var minion_rat := legacy_minion_rat_scene.instantiate()
	var minion_rat_ctrl := minion_rat as Control
	if minion_rat_ctrl == null:
		push_error("Main: legacy_minion_rat_scene did not instance as a Control.")
		return false

	animal_layer.add_child(minion_rat_ctrl)
	_set_minion_rat_subtype_id(minion_rat_ctrl, subtype_id)
	_begin_actor_edge_entry(
		minion_rat_ctrl,
		MINION_RAT_STATE_ENTERING,
		ANIMAL_EDGE_OUTSIDE_PX,
		_get_minion_rat_size(minion_rat_ctrl)
	)

	_register_minion_rat(minion_rat_ctrl)
	_trace_typed_minion_rat("spawned", minion_rat_ctrl, {"requested_subtype": subtype_id})
	return true

func _get_live_non_exiting_minion_rats_for_subtype(subtype_id: String) -> Array[Control]:
	var subtype_rats: Array[Control] = []
	var normalized_subtype: String = _normalize_minion_rat_subtype_id(subtype_id)
	for i in range(_minion_rats.size() - 1, -1, -1):
		var minion_rat_ctrl := _minion_rats[i] as Control
		if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
			continue
		if _get_minion_rat_state(minion_rat_ctrl) == MINION_RAT_STATE_EXITING:
			continue
		if _get_minion_rat_subtype_id(minion_rat_ctrl) != normalized_subtype:
			continue
		subtype_rats.append(minion_rat_ctrl)
	return subtype_rats

func _has_exiting_minion_rats() -> bool:
	for minion_rat_ctrl in _minion_rats:
		if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
			continue
		if _get_minion_rat_state(minion_rat_ctrl) == MINION_RAT_STATE_EXITING:
			return true
	return false

func _begin_minion_rat_exit(minion_rat_ctrl: Control) -> void:
	# Exiting minions must release any active local pickup pocket immediately so
	# other workers can claim resources they are no longer going to sweep.
	_clear_minion_rat_resource_cleanup_mode(minion_rat_ctrl)
	_begin_actor_exit(
		minion_rat_ctrl,
		MINION_RAT_STATE_EXITING,
		ANIMAL_EDGE_OUTSIDE_PX,
		_get_minion_rat_size(minion_rat_ctrl)
	)

func _begin_minion_rat_population_rebalance_exit(minion_rat_ctrl: Control) -> void:
	# Rebalance exits free up low-priority subtype slots without deleting the rat
	# in place, so the shared movement system still owns the visible departure.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	if _get_minion_rat_state(minion_rat_ctrl) == MINION_RAT_STATE_EXITING:
		return
	var target_counts: Dictionary = _get_minion_rat_target_counts_by_subtype()
	var live_counts: Dictionary = _get_live_minion_rat_counts_by_subtype(true)
	var assigned_fudge := _get_assigned_fudge_for_minion_rat(minion_rat_ctrl)
	var assigned_resource := _get_assigned_resource_for_minion_rat(minion_rat_ctrl)
	if assigned_resource != null:
		_clear_minion_rat_resource_assignment_for_rat(minion_rat_ctrl)
	if assigned_fudge != null and _is_fudge_carried_by_minion_rat(assigned_fudge, minion_rat_ctrl):
		if _is_minion_rat_inside_feeding_area(minion_rat_ctrl):
			_release_fudge_from_carry_to_feeding_area(assigned_fudge)
		else:
			_drop_fudge_from_carry_and_settle_to_feeding_area(assigned_fudge)
	_clear_minion_rat_assignment_for_rat(minion_rat_ctrl)
	_clear_minion_rat_job(minion_rat_ctrl)
	_reset_minion_rat_eating_progress(minion_rat_ctrl)
	if minion_rat_ctrl.has_method("clear_route_waypoints"):
		minion_rat_ctrl.call("clear_route_waypoints")
	_trace_typed_minion_rat(
		"rebalance_exit_begin",
		minion_rat_ctrl,
		{
			"target_counts": target_counts,
			"live_counts": live_counts,
		}
	)
	_begin_minion_rat_exit(minion_rat_ctrl)
	_request_minion_rat_overwatch_refresh()

func _sync_minion_rat_population_to_cap() -> void:
	# Keeps the live minion population aligned with the authored subtype mix:
	# higher-priority variants reserve slots first, lower-priority variants exit,
	# and replacements only spawn after current exits have fully completed.
	_prune_invalid_minion_rat_runtime_state()
	var target_counts: Dictionary = _get_minion_rat_target_counts_by_subtype()
	var current_counts: Dictionary = _get_live_minion_rat_counts_by_subtype(false)
	var scheduled_exits: int = 0

	for subtype_id in [MINION_RAT_SUBTYPE_STANDARD, MINION_RAT_SUBTYPE_MUTANT, MINION_RAT_SUBTYPE_KING]:
		var target_count: int = int(target_counts.get(subtype_id, 0))
		var current_count: int = int(current_counts.get(subtype_id, 0))
		var surplus: int = maxi(0, current_count - target_count)
		if surplus <= 0:
			continue
		for minion_rat_ctrl in _get_live_non_exiting_minion_rats_for_subtype(subtype_id):
			if surplus <= 0:
				break
			_begin_minion_rat_population_rebalance_exit(minion_rat_ctrl)
			scheduled_exits += 1
			surplus -= 1

	if scheduled_exits > 0 or _has_exiting_minion_rats():
		return

	current_counts = _get_live_minion_rat_counts_by_subtype(false)
	for subtype_id in [MINION_RAT_SUBTYPE_KING, MINION_RAT_SUBTYPE_MUTANT, MINION_RAT_SUBTYPE_STANDARD]:
		var target_count: int = int(target_counts.get(subtype_id, 0))
		var current_count: int = int(current_counts.get(subtype_id, 0))
		while current_count < target_count:
			if not _spawn_one_minion_rat(subtype_id):
				return
			current_count += 1
			current_counts[subtype_id] = current_count

func _get_actor_size(actor_ctrl: Control, fallback_size: Vector2 = Vector2(72.0, 36.0)) -> Vector2:
	if actor_ctrl == null or not is_instance_valid(actor_ctrl):
		return fallback_size

	var actor_size := actor_ctrl.size
	if actor_size == Vector2.ZERO and actor_ctrl.custom_minimum_size != Vector2.ZERO:
		actor_size = actor_ctrl.custom_minimum_size
	if actor_size == Vector2.ZERO:
		actor_size = fallback_size
	return actor_size

# --- Dormant legacy minion movement architecture ---
# These helpers used to own edge entry, old-area wandering, and edge exit for
# rats/old animals. They remain only for retained legacy minion code; live prey
# and bone slave movement now live in their focused directors.
#
# These helpers intentionally do NOT own species-specific decisions such as:
# - why an animal is moving
# - what target it is pursuing
# - whether it should eat / collect / idle / leave
# - per-species quit rules or mode logic
# - what should happen when entry/exit completes
#
# The intended split is:
# - shared runtime handles ENTERING / WANDERING / EXITING movement states
# - species-specific runtime handles PURSUING / EATING / assignment / mode logic
# - per-species callbacks decide what happens after shared movement milestones
#   such as "finished entering" or "finished exiting"

func _get_actor_state(actor_ctrl: Control, fallback_state: int = 0) -> int:
	if actor_ctrl == null or not is_instance_valid(actor_ctrl):
		return fallback_state
	if actor_ctrl.has_method("get_state"):
		return int(actor_ctrl.call("get_state"))
	return fallback_state

func _set_actor_state(actor_ctrl: Control, state: int) -> void:
	if actor_ctrl == null or not is_instance_valid(actor_ctrl):
		return
	if actor_ctrl.has_method("set_state"):
		actor_ctrl.call("set_state", state)

func _get_random_feeding_pos_for_actor(actor_ctrl: Control, fallback_size: Vector2 = Vector2(72.0, 36.0)) -> Vector2:
	var actor_size := _get_actor_size(actor_ctrl, fallback_size)
	var fallback_pos := Vector2.ZERO
	if actor_ctrl != null and is_instance_valid(actor_ctrl):
		fallback_pos = actor_ctrl.global_position

	if feeding_guides != null and is_instance_valid(feeding_guides):
		if feeding_guides.has_method("get_random_feeding_pos_for_size_global"):
			return feeding_guides.call(
				"get_random_feeding_pos_for_size_global",
				actor_size,
				_rng
			)
		if feeding_guides.has_method("nearest_valid_pos_for_size_global"):
			return feeding_guides.call(
				"nearest_valid_pos_for_size_global",
				fallback_pos,
				actor_size
			)

	return fallback_pos

func _get_random_feeding_pos_for_actor_on_side(
	actor_ctrl: Control,
	side: String,
	fallback_size: Vector2 = Vector2(72.0, 36.0)
) -> Vector2:
	var actor_size := _get_actor_size(actor_ctrl, fallback_size)
	var fallback_pos := _get_random_feeding_pos_for_actor(actor_ctrl, fallback_size)

	if feeding_guides != null and is_instance_valid(feeding_guides):
		if feeding_guides.has_method("get_edge_feeding_rects_global"):
			var side_rects: Array = feeding_guides.call("get_edge_feeding_rects_global", side)
			var allowed_top_left_rects: Array[Rect2] = []

			for rect_any in side_rects:
				if not (rect_any is Rect2):
					continue

				var rect: Rect2 = rect_any
				var allowed_width: float = rect.size.x - actor_size.x
				var allowed_height: float = rect.size.y - actor_size.y
				if allowed_width < 0.0 or allowed_height < 0.0:
					continue

				allowed_top_left_rects.append(
					Rect2(
						rect.position,
						Vector2(allowed_width, allowed_height)
					)
				)

			if not allowed_top_left_rects.is_empty():
				var chosen: Rect2 = allowed_top_left_rects[_rng.randi_range(0, allowed_top_left_rects.size() - 1)]
				return Vector2(
					_rng.randf_range(chosen.position.x, chosen.position.x + chosen.size.x),
					_rng.randf_range(chosen.position.y, chosen.position.y + chosen.size.y)
				)

	return fallback_pos
	
func _get_random_center_feeding_pos_for_actor(
	actor_ctrl: Control,
	fallback_size: Vector2 = Vector2(72.0, 36.0)
) -> Vector2:
	var actor_size := _get_actor_size(actor_ctrl, fallback_size)
	var fallback_pos := _get_random_feeding_pos_for_actor(actor_ctrl, fallback_size)

	if feeding_guides != null and is_instance_valid(feeding_guides):
		if feeding_guides.has_method("get_feeding_rects_global"):
			var all_rects: Array = feeding_guides.call("get_feeding_rects_global")
			# The removed old-zone helper returned rects in this order:
			# 0 = center, 1 = left, 2 = right, 3 = right-lower
			# We intentionally use index 0 here as the temporary center-excursion target.
			if all_rects.size() > 0 and all_rects[0] is Rect2:
				var center_rect: Rect2 = all_rects[0]
				var allowed_width: float = center_rect.size.x - actor_size.x
				var allowed_height: float = center_rect.size.y - actor_size.y
				if allowed_width >= 0.0 and allowed_height >= 0.0:
					return Vector2(
						_rng.randf_range(center_rect.position.x, center_rect.position.x + allowed_width),
						_rng.randf_range(center_rect.position.y, center_rect.position.y + allowed_height)
					)

	return fallback_pos

func _begin_actor_edge_entry_from_side(
	actor_ctrl: Control,
	entering_state: int,
	entry_side: String,
	outside_px: float,
	fallback_size: Vector2 = Vector2(72.0, 36.0)
) -> void:
	if actor_ctrl == null or not is_instance_valid(actor_ctrl):
		return

	var actor_size := _get_actor_size(actor_ctrl, fallback_size)
	var inside_pos := actor_ctrl.global_position
	var outside_pos := actor_ctrl.global_position

	if feeding_guides != null and is_instance_valid(feeding_guides):
		if feeding_guides.has_method("get_random_edge_entry_data_for_size_global"):
			var entry_data: Dictionary = feeding_guides.call(
				"get_random_edge_entry_data_for_size_global",
				entry_side,
				actor_size,
				outside_px,
				_rng
			)
			inside_pos = entry_data.get("inside_pos", inside_pos)
			outside_pos = entry_data.get("outside_pos", inside_pos)
		elif feeding_guides.has_method("get_random_feeding_pos_for_size_global"):
			inside_pos = feeding_guides.call(
				"get_random_feeding_pos_for_size_global",
				actor_size,
				_rng
			)
			outside_pos = inside_pos

	actor_ctrl.global_position = outside_pos
	if actor_ctrl.has_method("set_entry_side"):
		actor_ctrl.call("set_entry_side", entry_side)
	_set_actor_state(actor_ctrl, entering_state)
	_set_actor_route_waypoints(actor_ctrl, [inside_pos])

func _begin_actor_edge_entry(
	actor_ctrl: Control,
	entering_state: int,
	outside_px: float,
	fallback_size: Vector2 = Vector2(72.0, 36.0)
) -> void:
	var entry_side: String = "left" if _rng.randi_range(0, 1) == 0 else "right"
	_begin_actor_edge_entry_from_side(actor_ctrl, entering_state, entry_side, outside_px, fallback_size)

func _choose_new_actor_wander_route(
	actor_ctrl: Control,
	wandering_state: int,
	fallback_size: Vector2 = Vector2(72.0, 36.0)
) -> void:
	if actor_ctrl == null or not is_instance_valid(actor_ctrl):
		return

	var target_pos := _get_random_feeding_pos_for_actor(actor_ctrl, fallback_size)
	var route := _build_actor_route_to_pos(actor_ctrl, target_pos, fallback_size)

	var pause_chance: float = ANIMAL_WANDER_PAUSE_CHANCE_ON_RETARGET
	if _get_actor_state(actor_ctrl, wandering_state) != wandering_state:
		pause_chance = ANIMAL_WANDER_PAUSE_CHANCE_ON_ENTER
	var pause_seconds: float = 0.0
	if _rng.randf() < pause_chance:
		pause_seconds = _get_random_animal_wander_pause_seconds()

	if actor_ctrl.has_method("set_wander_target_global"):
		actor_ctrl.call("set_wander_target_global", target_pos)
	if actor_ctrl.has_method("set_wander_retarget_remaining_seconds"):
		actor_ctrl.call("set_wander_retarget_remaining_seconds", _get_random_animal_wander_interval_seconds())
	if actor_ctrl.has_method("set_wander_pause_remaining_seconds"):
		actor_ctrl.call("set_wander_pause_remaining_seconds", pause_seconds)
	_set_actor_route_waypoints(actor_ctrl, route)

	_set_actor_state(actor_ctrl, wandering_state)

func _is_actor_currently_in_wander_pause(actor_ctrl: Control) -> bool:
	if actor_ctrl == null or not is_instance_valid(actor_ctrl):
		return false
	if not actor_ctrl.has_method("get_wander_pause_remaining_seconds"):
		return false
	return float(actor_ctrl.call("get_wander_pause_remaining_seconds")) > 0.0

func _begin_actor_exit(
	actor_ctrl: Control,
	exiting_state: int,
	outside_px: float,
	fallback_size: Vector2 = Vector2(72.0, 36.0)
) -> void:
	if actor_ctrl == null or not is_instance_valid(actor_ctrl):
		return
	if _get_actor_state(actor_ctrl, exiting_state) == exiting_state:
		return

	var actor_size := _get_actor_size(actor_ctrl, fallback_size)
	var inside_pos := actor_ctrl.global_position
	var outside_pos := actor_ctrl.global_position
	var exit_side: String = "right"

	if feeding_guides != null and is_instance_valid(feeding_guides) and feeding_guides.has_method("get_nearest_edge_exit_data_for_size_global"):
		var exit_data: Dictionary = feeding_guides.call(
			"get_nearest_edge_exit_data_for_size_global",
			actor_ctrl.global_position,
			actor_size,
			outside_px
		)
		inside_pos = exit_data.get("inside_pos", inside_pos)
		outside_pos = exit_data.get("outside_pos", outside_pos)
		exit_side = exit_data.get("side", exit_side)

	var route := _build_actor_route_to_pos(actor_ctrl, inside_pos, fallback_size)
	if route.is_empty() or route[route.size() - 1].distance_to(inside_pos) > 0.001:
		route.append(inside_pos)
	route.append(outside_pos)

	if actor_ctrl.has_method("set_exit_side"):
		actor_ctrl.call("set_exit_side", exit_side)
	_set_actor_route_waypoints(actor_ctrl, route)
	_set_actor_state(actor_ctrl, exiting_state)

func _begin_actor_exit_via_side(
	actor_ctrl: Control,
	exiting_state: int,
	exit_side: String,
	outside_px: float,
	fallback_size: Vector2 = Vector2(72.0, 36.0)
) -> void:
	if actor_ctrl == null or not is_instance_valid(actor_ctrl):
		return
	if _get_actor_state(actor_ctrl, exiting_state) == exiting_state:
		return

	var actor_size := _get_actor_size(actor_ctrl, fallback_size)
	var inside_pos := actor_ctrl.global_position
	var outside_pos := actor_ctrl.global_position

	if feeding_guides != null and is_instance_valid(feeding_guides):
		if feeding_guides.has_method("get_random_edge_entry_data_for_size_global"):
			var exit_data: Dictionary = feeding_guides.call(
				"get_random_edge_entry_data_for_size_global",
				exit_side,
				actor_size,
				outside_px,
				_rng
			)
			inside_pos = exit_data.get("inside_pos", inside_pos)
			outside_pos = exit_data.get("outside_pos", outside_pos)

	var route := _build_actor_route_to_pos(actor_ctrl, inside_pos, fallback_size)
	if route.is_empty() or route[route.size() - 1].distance_to(inside_pos) > 0.001:
		route.append(inside_pos)
	route.append(outside_pos)

	if actor_ctrl.has_method("set_exit_side"):
		actor_ctrl.call("set_exit_side", exit_side)
	_set_actor_route_waypoints(actor_ctrl, route)
	_set_actor_state(actor_ctrl, exiting_state)

func _get_minion_rat_move_speed_px_per_second(minion_rat_ctrl: Control) -> float:
	match _get_minion_rat_subtype_id(minion_rat_ctrl):
		MINION_RAT_SUBTYPE_MUTANT:
			return GameState.get_minion_rat_mutant_move_speed_px_per_second()
		MINION_RAT_SUBTYPE_KING:
			return GameState.get_minion_rat_king_move_speed_px_per_second()
		_:
			return GameState.get_rat_move_speed_px_per_second()

func _get_minion_rat_eat_time_seconds(minion_rat_ctrl: Control) -> float:
	match _get_minion_rat_subtype_id(minion_rat_ctrl):
		MINION_RAT_SUBTYPE_MUTANT:
			return GameState.get_minion_rat_mutant_eat_time_seconds()
		MINION_RAT_SUBTYPE_KING:
			return GameState.get_minion_rat_king_eat_time_seconds()
		_:
			return GameState.get_rat_eat_time_seconds()

func _actor_has_route_waypoints(actor_ctrl: Control) -> bool:
	if actor_ctrl == null or not is_instance_valid(actor_ctrl):
		return false
	if not actor_ctrl.has_method("has_route_waypoints"):
		return false
	return bool(actor_ctrl.call("has_route_waypoints"))

func _set_actor_route_waypoints(actor_ctrl: Control, route: Array) -> void:
	if actor_ctrl == null or not is_instance_valid(actor_ctrl):
		return
	if actor_ctrl.has_method("set_route_waypoints"):
		actor_ctrl.call("set_route_waypoints", route)

func _build_actor_route_to_pos(
	actor_ctrl: Control,
	target_pos: Vector2,
	fallback_size: Vector2 = Vector2(72.0, 36.0)
) -> Array[Vector2]:
	if actor_ctrl == null or not is_instance_valid(actor_ctrl):
		var empty_route: Array[Vector2] = []
		return empty_route

	var actor_size := _get_actor_size(actor_ctrl, fallback_size)
	if feeding_guides != null and is_instance_valid(feeding_guides):
		if feeding_guides.has_method("get_routed_waypoints_for_size_global"):
			return feeding_guides.call(
				"get_routed_waypoints_for_size_global",
				actor_ctrl.global_position,
				target_pos,
				actor_size
			)
	var fallback: Array[Vector2] = [target_pos]
	return fallback

func _advance_actor_along_route(
	actor_ctrl: Control,
	delta: float,
	move_speed_px_per_second: float,
	route_reached_epsilon: float = 1.0
) -> bool:
	# Returns true once the actor has finished its current route.
	if actor_ctrl == null or not is_instance_valid(actor_ctrl):
		return true
	if not _actor_has_route_waypoints(actor_ctrl):
		return true

	var remaining_distance: float = maxf(0.0, move_speed_px_per_second) * maxf(0.0, delta)
	if remaining_distance <= 0.0:
		return false

	while remaining_distance > 0.0 and _actor_has_route_waypoints(actor_ctrl):
		var waypoint: Vector2 = actor_ctrl.call("peek_route_waypoint")
		var to_waypoint: Vector2 = waypoint - actor_ctrl.global_position
		var dist: float = to_waypoint.length()

		if dist <= route_reached_epsilon:
			actor_ctrl.global_position = waypoint
			actor_ctrl.call("pop_route_waypoint")
			continue

		if dist <= remaining_distance:
			if actor_ctrl.has_method("update_facing_from_motion"):
				actor_ctrl.call("update_facing_from_motion", to_waypoint)
			actor_ctrl.global_position = waypoint
			actor_ctrl.call("pop_route_waypoint")
			remaining_distance -= dist
			continue

		var movement_delta: Vector2 = to_waypoint.normalized() * remaining_distance
		if actor_ctrl.has_method("update_facing_from_motion"):
			actor_ctrl.call("update_facing_from_motion", movement_delta)
		actor_ctrl.global_position += movement_delta
		remaining_distance = 0.0

	return not _actor_has_route_waypoints(actor_ctrl)

func _update_actor_shared_movement_runtime(
	actor_ctrl: Control,
	delta: float,
	move_speed_px_per_second: float,
	entering_state: int,
	wandering_state: int,
	exiting_state: int,
	choose_wander_route_fn: Callable,
	on_enter_finished_fn: Callable,
	on_exit_finished_fn: Callable,
	interrupt_shared_wander_fn: Callable = Callable()
) -> bool:
	# Shared movement-state runner used by all animals that follow the common
	# feeding-area movement pattern.
	#
	# It fully owns movement for:
	# - ENTERING
	# - WANDERING
	# - EXITING
	#
	# It intentionally does NOT own species-specific states such as PURSUING or
	# EATING. Callers can also supply an optional interrupt hook so species code
	# can reclaim control while currently in shared WANDERING if some bespoke
	# condition becomes true again (for example, a previously invalid target
	# becomes pursuable after the player drops it).
	if actor_ctrl == null or not is_instance_valid(actor_ctrl):
		return true

	var state: int = _get_actor_state(actor_ctrl)

	if state == entering_state:
		if _advance_actor_along_route(actor_ctrl, delta, move_speed_px_per_second, ANIMAL_ROUTE_REACHED_EPSILON):
			if on_enter_finished_fn.is_valid():
				on_enter_finished_fn.call(actor_ctrl)
		return true

	if state == exiting_state:
		if _advance_actor_along_route(actor_ctrl, delta, move_speed_px_per_second, ANIMAL_ROUTE_REACHED_EPSILON):
			if on_exit_finished_fn.is_valid():
				on_exit_finished_fn.call(actor_ctrl)
		return true

	if state != wandering_state:
		return false

	if interrupt_shared_wander_fn.is_valid():
		if bool(interrupt_shared_wander_fn.call(actor_ctrl)):
			return false

	if actor_ctrl.has_method("add_wander_retarget_remaining_seconds"):
		actor_ctrl.call("add_wander_retarget_remaining_seconds", -delta)
	if actor_ctrl.has_method("add_wander_pause_remaining_seconds"):
		actor_ctrl.call("add_wander_pause_remaining_seconds", -delta)

	var remaining: float = 0.0
	if actor_ctrl.has_method("get_wander_retarget_remaining_seconds"):
		remaining = float(actor_ctrl.call("get_wander_retarget_remaining_seconds"))
	var needs_route := not _actor_has_route_waypoints(actor_ctrl)
	if remaining <= 0.0 or needs_route:
		if choose_wander_route_fn.is_valid():
			choose_wander_route_fn.call(actor_ctrl)

	if _get_actor_state(actor_ctrl, wandering_state) == wandering_state and _is_actor_currently_in_wander_pause(actor_ctrl):
		return true

	_advance_actor_along_route(actor_ctrl, delta, move_speed_px_per_second, ANIMAL_ROUTE_REACHED_EPSILON)
	return true

func _get_minion_rat_size(minion_rat_ctrl: Control) -> Vector2:
	return _get_actor_size(
		minion_rat_ctrl,
		_get_minion_rat_size_for_subtype(_get_minion_rat_subtype_id(minion_rat_ctrl))
	)

func _get_minion_rat_state(minion_rat_ctrl: Control) -> int:
	return _get_actor_state(minion_rat_ctrl, MINION_RAT_STATE_IDLE)

func _set_minion_rat_state(minion_rat_ctrl: Control, state: int) -> void:
	var old_state: int = _get_minion_rat_state(minion_rat_ctrl)
	_set_actor_state(minion_rat_ctrl, state)
	_refresh_minion_rat_job_display(minion_rat_ctrl)
	if old_state != state:
		_trace_typed_minion_rat(
			"state_changed",
			minion_rat_ctrl,
			{
				"old_state": _get_minion_rat_state_debug_name(old_state),
				"new_state": _get_minion_rat_state_debug_name(state),
			}
		)

func _refresh_minion_rat_job_display(minion_rat_ctrl: Control) -> void:
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	if not minion_rat_ctrl.has_method("set_job_display_name"):
		return

	var display_name: String = ""
	var state: int = _get_minion_rat_state(minion_rat_ctrl)
	if state == MINION_RAT_STATE_PURSUING or state == MINION_RAT_STATE_EATING:
		display_name = _get_minion_rat_job_display_name(minion_rat_ctrl)

	minion_rat_ctrl.call("set_job_display_name", display_name)

func _get_random_animal_wander_interval_seconds() -> float:
	var min_seconds: float = GameState.get_rat_wander_retarget_min_seconds()
	var max_seconds: float = GameState.get_rat_wander_retarget_max_seconds()
	if max_seconds < min_seconds:
		max_seconds = min_seconds
	return _rng.randf_range(min_seconds, max_seconds)
	
func _get_random_animal_wander_pause_seconds() -> float:
	var min_seconds: float = ANIMAL_WANDER_PAUSE_MIN_SECONDS
	var max_seconds: float = ANIMAL_WANDER_PAUSE_MAX_SECONDS
	if max_seconds < min_seconds:
		max_seconds = min_seconds
	return _rng.randf_range(min_seconds, max_seconds)

func _is_fudge_pursuable_for_minion_rat(fudge_ctrl: Control) -> bool:
	# Dormant legacy predicate for old loose-fudge minion jobs.
	if not _is_loose_fudge_ctrl_for_animal_runtime(fudge_ctrl):
		return false
	if _is_fudge_in_container(fudge_ctrl):
		return false
	if _is_fudge_carried(fudge_ctrl):
		return false
	if fudge_ctrl.get_parent() != spawn_layer:
		return false
	if _feeding_in_motion.has(fudge_ctrl) and bool(_feeding_in_motion[fudge_ctrl]) == true:
		return false
	if not _is_control_fully_inside_feeding_area(fudge_ctrl):
		return false
	return true

func _is_fudge_available_for_minion_rat_assignment(fudge_ctrl: Control, requesting_minion_rat_ctrl: Control = null) -> bool:
	# Dormant legacy availability check for old minion fudge jobs.
	if not _is_fudge_pursuable_for_minion_rat(fudge_ctrl):
		return false

	var assigned_minion_rat := _get_assigned_minion_rat_for_fudge(fudge_ctrl)
	if assigned_minion_rat != null and assigned_minion_rat != requesting_minion_rat_ctrl:
		return false
	if requesting_minion_rat_ctrl != null and not _can_minion_rat_reach_target_control(requesting_minion_rat_ctrl, fudge_ctrl):
		return false
	return true

func _is_minion_rat_available_for_new_fudge_claim(minion_rat_ctrl: Control) -> bool:
	# Dormant legacy helper for old minion fudge claims.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return false
	if _get_minion_rat_state(minion_rat_ctrl) == MINION_RAT_STATE_EXITING:
		return false
	if _get_assigned_fudge_for_minion_rat(minion_rat_ctrl) != null:
		return false
	if feeding_guides != null and is_instance_valid(feeding_guides):
		if feeding_guides.has_method("is_control_fully_inside_feeding_area"):
			if not bool(feeding_guides.call("is_control_fully_inside_feeding_area", minion_rat_ctrl)):
				return false
	return true

func _is_fudge_claimable_by_available_minion_now(fudge_ctrl: Control) -> bool:
	# Dormant legacy helper for old minion fudge-priority claims.
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return false
	if _has_minion_rat_assignment_for_fudge(fudge_ctrl):
		return true
	if not _is_fudge_pursuable_for_minion_rat(fudge_ctrl):
		return false

	for minion_rat_ctrl in _minion_rats:
		if not _is_minion_rat_available_for_new_fudge_claim(minion_rat_ctrl):
			continue
		var best_fudge := _find_nearest_loose_fudge_for_minion_rat_eat_assignment(minion_rat_ctrl)
		if best_fudge == fudge_ctrl:
			return true

	return false
	
func _is_loose_fudge_eligible_for_minion_rat_eat_assignment(
	fudge_ctrl: Control,
	requesting_minion_rat_ctrl: Control = null
) -> bool:
	# Dormant legacy selector for old minion fudge-eating jobs.
	if not _can_minion_eat_fudge(fudge_ctrl):
		return false
	return _is_fudge_available_for_minion_rat_assignment(fudge_ctrl, requesting_minion_rat_ctrl)

func _is_loose_fudge_eligible_for_minion_rat_transport_assignment(
	fudge_ctrl: Control,
	requesting_minion_rat_ctrl: Control = null
) -> bool:
	# Dormant legacy selector for old minion fudge-transport jobs.
	if not _can_minion_rat_transport_fudge(requesting_minion_rat_ctrl, fudge_ctrl):
		return false
	return _is_fudge_available_for_minion_rat_assignment(fudge_ctrl, requesting_minion_rat_ctrl)

func _is_resource_collectible_eligible_for_minion_rat_assignment(
	resource_ctrl: Control,
	requesting_minion_rat_ctrl: Control = null
) -> bool:
	# Answers whether this loose resource collectible is a valid pickup target.
	# Eligibility means:
	# - valid live control
	# - landed in SpawnLayer / registered as a passive occupant
	# - not currently in motion
	# - collectible rules currently allow collection (including wallet room)
	# - not already assigned to some OTHER minion rat
	if resource_ctrl == null or not is_instance_valid(resource_ctrl):
		return false
	if resource_ctrl.get_parent() != spawn_layer:
		return false
	if not _feeding_occupants.has(resource_ctrl):
		return false
	if _feeding_in_motion.has(resource_ctrl) and bool(_feeding_in_motion[resource_ctrl]) == true:
		return false
	if not resource_ctrl.has_method("can_collect"):
		return false
	if not bool(resource_ctrl.call("can_collect")):
		return false
	if not _is_control_fully_inside_feeding_area(resource_ctrl):
		return false
	if requesting_minion_rat_ctrl != null and not _can_minion_rat_reach_target_control(requesting_minion_rat_ctrl, resource_ctrl):
		return false
	if _is_resource_collectible_claimed_by_other_minion_cleanup_pocket(resource_ctrl, requesting_minion_rat_ctrl):
		return false

	var assigned_minion_rat := _get_assigned_minion_rat_for_resource(resource_ctrl)
	if assigned_minion_rat != null and assigned_minion_rat != requesting_minion_rat_ctrl:
		return false

	return true

func _is_resource_collectible_claimed_by_other_minion_cleanup_pocket(
	resource_ctrl: Control,
	requesting_minion_rat_ctrl: Control = null
) -> bool:
	# Prevents other minions from stealing resources that belong to another
	# minion rat's still-active local cleanup sweep.
	if resource_ctrl == null or not is_instance_valid(resource_ctrl):
		return false

	for minion_rat_ctrl in _minion_rat_resource_cleanup_center.keys():
		if minion_rat_ctrl == requesting_minion_rat_ctrl:
			continue
		if not _is_minion_rat_resource_cleanup_mode_active(minion_rat_ctrl):
			continue
		var cleanup_center: Vector2 = _get_minion_rat_resource_cleanup_center(minion_rat_ctrl)
		if _is_resource_collectible_inside_minion_resource_cleanup_radius(resource_ctrl, cleanup_center):
			return true

	return false

func _find_nearest_loose_fudge_for_minion_rat_eat_assignment(minion_rat_ctrl: Control) -> Control:
	# Dormant legacy selector for the nearest loose fudge eat target.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return null

	var best_fudge: Control = null
	var best_dist_sq: float = INF

	for ctrl in _feeding_occupants:
		var fudge_ctrl := ctrl as Control
		if not _is_loose_fudge_eligible_for_minion_rat_eat_assignment(fudge_ctrl, minion_rat_ctrl):
			continue

		var dist_sq: float = minion_rat_ctrl.global_position.distance_squared_to(fudge_ctrl.global_position)
		if best_fudge == null or dist_sq < best_dist_sq:
			best_fudge = fudge_ctrl
			best_dist_sq = dist_sq

	return best_fudge

func _find_nearest_loose_fudge_for_minion_rat_transport_assignment(minion_rat_ctrl: Control) -> Control:
	# Dormant legacy selector for the nearest loose fudge transport target.
	# With the container removed, this normally returns null at the guard below.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return null
	if not _can_minion_rat_collect_into_active_container_now():
		return null

	var best_fudge: Control = null
	var best_dist_sq: float = INF

	for ctrl in _feeding_occupants:
		var fudge_ctrl := ctrl as Control
		if not _is_loose_fudge_eligible_for_minion_rat_transport_assignment(fudge_ctrl, minion_rat_ctrl):
			continue

		var dist_sq: float = minion_rat_ctrl.global_position.distance_squared_to(fudge_ctrl.global_position)
		if best_fudge == null or dist_sq < best_dist_sq:
			best_fudge = fudge_ctrl
			best_dist_sq = dist_sq

	return best_fudge

func _find_nearest_resource_collectible_for_minion_rat_assignment(minion_rat_ctrl: Control) -> Control:
	# Dormant legacy resource-pickup selector retained for old minion code.
	# Returns the nearest eligible loose collectible whose wallet can accept it.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return null

	var best_resource: Control = null
	var best_dist_sq: float = INF

	for ctrl in _feeding_occupants:
		var resource_ctrl := ctrl as Control
		if not _is_resource_collectible_eligible_for_minion_rat_assignment(resource_ctrl, minion_rat_ctrl):
			continue

		var dist_sq: float = minion_rat_ctrl.global_position.distance_squared_to(resource_ctrl.global_position)
		if best_resource == null or dist_sq < best_dist_sq:
			best_resource = resource_ctrl
			best_dist_sq = dist_sq

	return best_resource

func _find_best_fudge_for_minion_rat_assignment(minion_rat_ctrl: Control) -> Control:
	# Back-compat wrapper for pre-Step-2.6 callers.
	# Existing runtime keeps its current behavior for now; later overwatch work
	# should call the intent-specific helpers directly.
	return _find_nearest_loose_fudge_for_minion_rat_eat_assignment(minion_rat_ctrl)

func _build_minion_rat_route_to_pos(minion_rat_ctrl: Control, target_pos: Vector2) -> Array[Vector2]:
	return _build_actor_route_to_pos(minion_rat_ctrl, target_pos, _get_minion_rat_size(minion_rat_ctrl))

func _get_rect_overlap_strict(a: Rect2, b: Rect2) -> Rect2:
	var min_x: float = maxf(a.position.x, b.position.x)
	var min_y: float = maxf(a.position.y, b.position.y)
	var max_x: float = minf(a.position.x + a.size.x, b.position.x + b.size.x)
	var max_y: float = minf(a.position.y + a.size.y, b.position.y + b.size.y)
	return Rect2(
		Vector2(min_x, min_y),
		Vector2(maxf(0.0, max_x - min_x), maxf(0.0, max_y - min_y))
	)

func _get_actor_overlap_target_info(
	preferred_from_pos: Vector2,
	actor_size: Vector2,
	target_rect: Rect2
) -> Dictionary:
	# Finds the nearest legal actor top-left position that still intersects the
	# target rect. Dormant minion helpers use this so larger workers only claim
	# passive objects they can actually reach inside their allowed bounds.
	var fallback_target: Vector2 = preferred_from_pos
	if feeding_guides == null or not is_instance_valid(feeding_guides):
		return {
			"reachable": false,
			"target_pos": fallback_target,
		}
	if not feeding_guides.has_method("get_allowed_top_left_rects_global"):
		return {
			"reachable": false,
			"target_pos": fallback_target,
		}

	var allowed_any: Array = feeding_guides.call("get_allowed_top_left_rects_global", actor_size)
	if allowed_any.is_empty():
		return {
			"reachable": false,
			"target_pos": fallback_target,
		}

	# Require a small but real overlap margin, not just mathematical edge-touch.
	# Large rats were still getting anchors that only grazed the target, which
	# looked correct in the route trace but never satisfied Rect2.intersects().
	const INTERACTION_MARGIN_PX: float = 2.0
	var overlap_domain := Rect2(
		Vector2(
			target_rect.position.x - actor_size.x + INTERACTION_MARGIN_PX,
			target_rect.position.y - actor_size.y + INTERACTION_MARGIN_PX
		),
		Vector2(
			maxf(0.0, actor_size.x + target_rect.size.x - INTERACTION_MARGIN_PX * 2.0),
			maxf(0.0, actor_size.y + target_rect.size.y - INTERACTION_MARGIN_PX * 2.0)
		)
	)

	var best_target: Vector2 = fallback_target
	var best_dist_sq: float = INF
	for rect_any in allowed_any:
		if not (rect_any is Rect2):
			continue
		var allowed_rect: Rect2 = rect_any
		var reachable_rect := _get_rect_overlap_strict(allowed_rect, overlap_domain)
		if reachable_rect.size.x <= 0.0 or reachable_rect.size.y <= 0.0:
			continue

		var candidate := Vector2(
			clampf(
				preferred_from_pos.x,
				reachable_rect.position.x,
				reachable_rect.position.x + reachable_rect.size.x
			),
			clampf(
				preferred_from_pos.y,
				reachable_rect.position.y,
				reachable_rect.position.y + reachable_rect.size.y
			)
		)
		var dist_sq: float = preferred_from_pos.distance_squared_to(candidate)
		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best_target = candidate

	if best_dist_sq == INF:
		return {
			"reachable": false,
			"target_pos": fallback_target,
		}

	return {
		"reachable": true,
		"target_pos": best_target,
	}

func _get_actor_anchor_point_target_info(
	preferred_from_pos: Vector2,
	actor_size: Vector2,
	anchor_local: Vector2,
	target_rect: Rect2
) -> Dictionary:
	# Finds the nearest legal actor top-left position that places one authored
	# anchor point inside the target rect. Dormant minion helpers used this to
	# line up mouth anchors with small legacy targets instead of relying on
	# whole-rect overlap.
	var fallback_target: Vector2 = preferred_from_pos
	if feeding_guides == null or not is_instance_valid(feeding_guides):
		return {
			"reachable": false,
			"target_pos": fallback_target,
		}
	if not feeding_guides.has_method("get_allowed_top_left_rects_global"):
		return {
			"reachable": false,
			"target_pos": fallback_target,
		}

	var allowed_any: Array = feeding_guides.call("get_allowed_top_left_rects_global", actor_size)
	if allowed_any.is_empty():
		return {
			"reachable": false,
			"target_pos": fallback_target,
		}

	const INTERACTION_MARGIN_PX: float = 2.0
	var usable_target_rect: Rect2 = target_rect.grow(-INTERACTION_MARGIN_PX)
	if usable_target_rect.size.x <= 0.0 or usable_target_rect.size.y <= 0.0:
		usable_target_rect = target_rect

	var anchor_domain := Rect2(usable_target_rect.position - anchor_local, usable_target_rect.size)
	var best_target: Vector2 = fallback_target
	var best_dist_sq: float = INF
	for rect_any in allowed_any:
		if not (rect_any is Rect2):
			continue
		var allowed_rect: Rect2 = rect_any
		var reachable_rect := _get_rect_overlap_strict(allowed_rect, anchor_domain)
		if reachable_rect.size.x <= 0.0 or reachable_rect.size.y <= 0.0:
			continue

		var candidate := Vector2(
			clampf(
				preferred_from_pos.x,
				reachable_rect.position.x,
				reachable_rect.position.x + reachable_rect.size.x
			),
			clampf(
				preferred_from_pos.y,
				reachable_rect.position.y,
				reachable_rect.position.y + reachable_rect.size.y
			)
		)
		var dist_sq: float = preferred_from_pos.distance_squared_to(candidate)
		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best_target = candidate

	if best_dist_sq == INF:
		return {
			"reachable": false,
			"target_pos": fallback_target,
		}

	return {
		"reachable": true,
		"target_pos": best_target,
	}

func _is_minion_rat_target_fudge(target_ctrl: Control) -> bool:
	return target_ctrl != null and is_instance_valid(target_ctrl) and target_ctrl.has_method("get_fudge_type_id")

func _get_fudge_mouth_interaction_rect(fudge_ctrl: Control, face_left: bool) -> Rect2:
	# Dormant legacy bite-strip helper for old minion fudge interactions.
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return Rect2()

	var fudge_rect := fudge_ctrl.get_global_rect()
	if fudge_rect.size.x <= 0.0 or fudge_rect.size.y <= 0.0:
		return fudge_rect

	const MOUTH_Y_BAND_FRACTION: float = 0.25
	const MOUTH_EDGE_INSET_FRACTION: float = 0.05
	var band_height: float = maxf(1.0, fudge_rect.size.y * MOUTH_Y_BAND_FRACTION)
	var band_top: float = fudge_rect.position.y + (fudge_rect.size.y - band_height) * 0.5
	var interaction_x: float = fudge_rect.position.x + fudge_rect.size.x * MOUTH_EDGE_INSET_FRACTION
	if face_left:
		interaction_x = fudge_rect.position.x + fudge_rect.size.x * (1.0 - MOUTH_EDGE_INSET_FRACTION)

	return Rect2(Vector2(interaction_x, band_top), Vector2(1.0, band_height))

func _get_fudge_mouth_interaction_local_point(fudge_ctrl: Control, face_left: bool) -> Vector2:
	# Dormant legacy carry helper: old carried targets used the same side-specific
	# bite point as loose-target interactions.
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return Vector2.ZERO

	var fudge_size: Vector2 = fudge_ctrl.size
	if fudge_size.x <= 0.0 or fudge_size.y <= 0.0:
		fudge_size = fudge_ctrl.get_global_rect().size
	if fudge_size.x <= 0.0 or fudge_size.y <= 0.0:
		return Vector2.ZERO

	const MOUTH_EDGE_INSET_FRACTION: float = 0.05
	var interaction_x: float = fudge_size.x * MOUTH_EDGE_INSET_FRACTION
	if face_left:
		interaction_x = fudge_size.x * (1.0 - MOUTH_EDGE_INSET_FRACTION)
	return Vector2(interaction_x, fudge_size.y * 0.5)

func _get_current_rat_facing_left(rat_ctrl: Control, default_face_left: bool = true) -> bool:
	if rat_ctrl == null or not is_instance_valid(rat_ctrl):
		return default_face_left
	if rat_ctrl.has_method("is_facing_left"):
		return bool(rat_ctrl.call("is_facing_left"))
	return default_face_left

func _get_remembered_rat_fudge_face_left(
	side_memory: Dictionary,
	rat_ctrl: Control,
	default_face_left: bool
) -> bool:
	# Returns the side this rat is already committed to for its current fudge,
	# falling back to a caller-provided preference when nothing is pinned yet.
	# Dormant with old minion fudge jobs.
	if rat_ctrl == null or not is_instance_valid(rat_ctrl):
		return default_face_left
	if side_memory.has(rat_ctrl):
		return bool(side_memory.get(rat_ctrl, default_face_left))
	return default_face_left

func _remember_rat_fudge_face_left(side_memory: Dictionary, rat_ctrl: Control, face_left: bool) -> void:
	if rat_ctrl == null or not is_instance_valid(rat_ctrl):
		return
	side_memory[rat_ctrl] = face_left

func _clear_remembered_rat_fudge_face_left(side_memory: Dictionary, rat_ctrl: Control) -> void:
	if rat_ctrl == null:
		return
	side_memory.erase(rat_ctrl)

func _get_actor_fudge_side_target_info(
	preferred_from_pos: Vector2,
	actor_size: Vector2,
	anchor_local: Vector2,
	fudge_ctrl: Control,
	face_left: bool
) -> Dictionary:
	# Keeps the dormant minion on the chosen side of the legacy target while its
	# mouth lines up with that side's bite strip.
	var fallback_target: Vector2 = preferred_from_pos
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return {
			"reachable": false,
			"target_pos": fallback_target,
			"face_left": face_left,
		}
	if feeding_guides == null or not is_instance_valid(feeding_guides):
		return {
			"reachable": false,
			"target_pos": fallback_target,
			"face_left": face_left,
		}
	if not feeding_guides.has_method("get_allowed_top_left_rects_global"):
		return {
			"reachable": false,
			"target_pos": fallback_target,
			"face_left": face_left,
		}

	var allowed_any: Array = feeding_guides.call("get_allowed_top_left_rects_global", actor_size)
	if allowed_any.is_empty():
		return {
			"reachable": false,
			"target_pos": fallback_target,
			"face_left": face_left,
		}

	var bite_rect := _get_fudge_mouth_interaction_rect(fudge_ctrl, face_left)
	var fudge_rect := fudge_ctrl.get_global_rect()
	const INTERACTION_MARGIN_PX: float = 2.0
	var usable_bite_rect: Rect2 = bite_rect.grow(-INTERACTION_MARGIN_PX)
	if usable_bite_rect.size.x <= 0.0 or usable_bite_rect.size.y <= 0.0:
		usable_bite_rect = bite_rect

	var anchor_domain := Rect2(usable_bite_rect.position - anchor_local, usable_bite_rect.size)
	var side_limit_x: float = fudge_rect.position.x - actor_size.x * 0.5
	if face_left:
		side_limit_x = fudge_rect.position.x + fudge_rect.size.x - actor_size.x * 0.5

	var best_target: Vector2 = fallback_target
	var best_dist_sq: float = INF
	for rect_any in allowed_any:
		if not (rect_any is Rect2):
			continue
		var allowed_rect: Rect2 = rect_any
		var reachable_rect := _get_rect_overlap_strict(allowed_rect, anchor_domain)
		if reachable_rect.size.x <= 0.0 or reachable_rect.size.y <= 0.0:
			continue

		var constrained_min_x: float = reachable_rect.position.x
		var constrained_max_x: float = reachable_rect.position.x + reachable_rect.size.x
		if face_left:
			constrained_min_x = maxf(constrained_min_x, side_limit_x)
		else:
			constrained_max_x = minf(constrained_max_x, side_limit_x)
		if constrained_max_x < constrained_min_x:
			continue

		var candidate := Vector2(
			clampf(preferred_from_pos.x, constrained_min_x, constrained_max_x),
			clampf(
				preferred_from_pos.y,
				reachable_rect.position.y,
				reachable_rect.position.y + reachable_rect.size.y
			)
		)
		var dist_sq: float = preferred_from_pos.distance_squared_to(candidate)
		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best_target = candidate

	if best_dist_sq == INF:
		return {
			"reachable": false,
			"target_pos": fallback_target,
			"face_left": face_left,
		}

	return {
		"reachable": true,
		"target_pos": best_target,
		"face_left": face_left,
	}

func _should_minion_rat_face_left_for_target(minion_rat_ctrl: Control, target_ctrl: Control) -> bool:
	# Dormant legacy fallback for which side of a target a minion should approach
	# when sprite-facing alone does not determine a bite side.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return true
	if target_ctrl == null or not is_instance_valid(target_ctrl):
		if minion_rat_ctrl.has_method("is_facing_left"):
			return bool(minion_rat_ctrl.call("is_facing_left"))
		return true

	var target_center_x: float = target_ctrl.get_global_rect().get_center().x
	var rat_center_x: float = minion_rat_ctrl.get_global_rect().get_center().x
	if absf(target_center_x - rat_center_x) <= 0.001 and minion_rat_ctrl.has_method("is_facing_left"):
		return bool(minion_rat_ctrl.call("is_facing_left"))
	return target_center_x < rat_center_x

func _get_minion_rat_mouth_anchor_global(minion_rat_ctrl: Control, face_left_override: Variant = null) -> Vector2:
	# Optional facing override lets dormant minion pursuit/range logic query the
	# mouth position for the orientation it should use against a specific target.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return Vector2.ZERO
	if face_left_override != null and minion_rat_ctrl.has_method("get_mouth_anchor_global_for_facing"):
		return Vector2(minion_rat_ctrl.call("get_mouth_anchor_global_for_facing", bool(face_left_override)))
	if minion_rat_ctrl.has_method("get_mouth_anchor_global"):
		return Vector2(minion_rat_ctrl.call("get_mouth_anchor_global"))
	return minion_rat_ctrl.global_position

func _get_fudge_carry_anchor_global(carrier_ctrl: Control) -> Vector2:
	if carrier_ctrl == null or not is_instance_valid(carrier_ctrl):
		return Vector2.ZERO
	if carrier_ctrl.has_method("get_mouth_anchor_global"):
		return Vector2(carrier_ctrl.call("get_mouth_anchor_global"))
	return carrier_ctrl.global_position

func _get_dynamic_rat_fudge_carry_anchor_offset(fudge_ctrl: Control, carrier_ctrl: Control) -> Dictionary:
	# Dormant legacy carry helper. Rat carriers kept carried targets attached to
	# the side-specific bite point so turning flipped which side met the mouth.
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return {"available": false, "offset": Vector2.ZERO}
	if carrier_ctrl == null or not is_instance_valid(carrier_ctrl):
		return {"available": false, "offset": Vector2.ZERO}
	if not carrier_ctrl.has_method("is_facing_left"):
		return {"available": false, "offset": Vector2.ZERO}
	if not carrier_ctrl.has_method("get_mouth_anchor_global"):
		return {"available": false, "offset": Vector2.ZERO}

	var bite_local := _get_fudge_mouth_interaction_local_point(
		fudge_ctrl,
		_get_current_rat_facing_left(carrier_ctrl)
	)
	return {
		"available": true,
		"offset": -bite_local,
	}

func _align_minion_rat_facing_for_fudge_target(minion_rat_ctrl: Control, fudge_ctrl: Control) -> void:
	# Zero-length pursuit routes can reach a valid mouth-anchor target without any
	# movement step, so we explicitly snap facing before carry/eat transitions.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return
	if not _is_minion_rat_target_fudge(fudge_ctrl):
		return
	if minion_rat_ctrl.has_method("set_facing_left"):
		var target_info := _get_minion_rat_interaction_target_info(minion_rat_ctrl, fudge_ctrl)
		minion_rat_ctrl.call(
			"set_facing_left",
			bool(target_info.get("face_left", _get_current_rat_facing_left(minion_rat_ctrl)))
		)

func _build_minion_rat_interaction_target_info_for_facing(
	minion_rat_ctrl: Control,
	target_ctrl: Control,
	face_left: bool
) -> Dictionary:
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return {
			"reachable": false,
			"target_pos": Vector2.ZERO,
			"face_left": face_left,
		}
	if target_ctrl == null or not is_instance_valid(target_ctrl):
		return {
			"reachable": false,
			"target_pos": minion_rat_ctrl.global_position,
			"face_left": face_left,
		}
	if not minion_rat_ctrl.has_method("get_mouth_anchor_local_for_facing"):
		return {
			"reachable": false,
			"target_pos": minion_rat_ctrl.global_position,
			"face_left": face_left,
		}

	var mouth_anchor_local: Vector2 = minion_rat_ctrl.call("get_mouth_anchor_local_for_facing", face_left)
	return _get_actor_fudge_side_target_info(
		minion_rat_ctrl.global_position,
		_get_minion_rat_size(minion_rat_ctrl),
		mouth_anchor_local,
		target_ctrl,
		face_left
	)

func _get_minion_rat_interaction_target_info(minion_rat_ctrl: Control, target_ctrl: Control) -> Dictionary:
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return {
			"reachable": false,
			"target_pos": Vector2.ZERO,
			"face_left": true,
		}
	if target_ctrl == null or not is_instance_valid(target_ctrl):
		return {
			"reachable": false,
			"target_pos": minion_rat_ctrl.global_position,
			"face_left": _get_current_rat_facing_left(minion_rat_ctrl),
		}
	if _is_minion_rat_target_fudge(target_ctrl) and minion_rat_ctrl.has_method("get_mouth_anchor_local_for_facing"):
		var preferred_face_left: bool = _get_remembered_rat_fudge_face_left(
			_minion_rat_fudge_face_left,
			minion_rat_ctrl,
			_get_current_rat_facing_left(
				minion_rat_ctrl,
				_should_minion_rat_face_left_for_target(minion_rat_ctrl, target_ctrl)
			)
		)
		var preferred_info := _build_minion_rat_interaction_target_info_for_facing(
			minion_rat_ctrl,
			target_ctrl,
			preferred_face_left
		)
		if bool(preferred_info.get("reachable", false)):
			_remember_rat_fudge_face_left(_minion_rat_fudge_face_left, minion_rat_ctrl, preferred_face_left)
			return preferred_info

		var alternate_info := _build_minion_rat_interaction_target_info_for_facing(
			minion_rat_ctrl,
			target_ctrl,
			not preferred_face_left
		)
		if bool(alternate_info.get("reachable", false)):
			_remember_rat_fudge_face_left(_minion_rat_fudge_face_left, minion_rat_ctrl, not preferred_face_left)
			return alternate_info
		return preferred_info
	var overlap_info := _get_actor_overlap_target_info(
		minion_rat_ctrl.global_position,
		_get_minion_rat_size(minion_rat_ctrl),
		target_ctrl.get_global_rect()
	)
	overlap_info["face_left"] = _should_minion_rat_face_left_for_target(minion_rat_ctrl, target_ctrl)
	return overlap_info

func _can_minion_rat_reach_target_control(minion_rat_ctrl: Control, target_ctrl: Control) -> bool:
	return bool(_get_minion_rat_interaction_target_info(minion_rat_ctrl, target_ctrl).get("reachable", false))

func _get_minion_rat_interaction_target_pos(minion_rat_ctrl: Control, target_ctrl: Control) -> Vector2:
	var info := _get_minion_rat_interaction_target_info(minion_rat_ctrl, target_ctrl)
	return Vector2(info.get("target_pos", minion_rat_ctrl.global_position))

func _remember_minion_rat_pursuit_target_pos(minion_rat_ctrl: Control, target_pos: Vector2) -> void:
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	_minion_rat_last_pursuit_target_pos[minion_rat_ctrl] = target_pos

func _set_minion_rat_pursuit_route(
	minion_rat_ctrl: Control,
	route: Array[Vector2],
	target_ctrl: Control,
	target_pos: Vector2,
	reason: String
) -> void:
	# Centralizes typed-minion pursuit route updates so debug traces show the
	# exact target and waypoint plan that the shared routing helpers produced.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	_set_actor_route_waypoints(minion_rat_ctrl, route)
	_remember_minion_rat_pursuit_target_pos(minion_rat_ctrl, target_pos)
	_trace_typed_minion_rat(
		"pursuit_route_set",
		minion_rat_ctrl,
		{
			"reason": reason,
			"target": target_ctrl,
			"target_pos": target_pos,
			"target_world_pos": target_ctrl.global_position if target_ctrl != null and is_instance_valid(target_ctrl) else target_pos,
			"target_inside": _is_control_fully_inside_feeding_area(target_ctrl),
			"route": route,
		}
	)

func _should_refresh_minion_rat_pursuit_route(minion_rat_ctrl: Control, target_pos: Vector2) -> bool:
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return false

	# If we are transitioning out of shared wandering, any currently queued
	# route is a stale wander route and must be replaced immediately.
	if _get_minion_rat_state(minion_rat_ctrl) == MINION_RAT_STATE_WANDERING:
		return true

	if not _actor_has_route_waypoints(minion_rat_ctrl):
		return true

	var previous_target: Variant = _minion_rat_last_pursuit_target_pos.get(minion_rat_ctrl, null)
	if previous_target == null:
		return true
	if not (previous_target is Vector2):
		return true

	return (previous_target as Vector2).distance_to(target_pos) > MINION_RAT_PURSUIT_REPATH_DISTANCE_PX

func _is_minion_rat_in_eating_range(minion_rat_ctrl: Control, fudge_ctrl: Control) -> bool:
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return false
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return false

	var fudge_rect := fudge_ctrl.get_global_rect()
	if minion_rat_ctrl.has_method("get_mouth_anchor_global"):
		const MOUTH_INTERACTION_PADDING_PX: float = 2.0
		var target_info := _get_minion_rat_interaction_target_info(minion_rat_ctrl, fudge_ctrl)
		var face_left: bool = bool(target_info.get("face_left", _get_current_rat_facing_left(minion_rat_ctrl)))
		var interaction_rect := _get_fudge_mouth_interaction_rect(fudge_ctrl, face_left)
		var mouth_anchor: Vector2 = _get_minion_rat_mouth_anchor_global(
			minion_rat_ctrl,
			face_left
		)
		return interaction_rect.grow(MOUTH_INTERACTION_PADDING_PX).has_point(mouth_anchor)

	var minion_rat_rect := minion_rat_ctrl.get_global_rect()
	return minion_rat_rect.intersects(fudge_rect)

func _is_minion_rat_in_resource_pickup_range(minion_rat_ctrl: Control, resource_ctrl: Control) -> bool:
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return false
	if resource_ctrl == null or not is_instance_valid(resource_ctrl):
		return false

	var minion_rat_rect := minion_rat_ctrl.get_global_rect()
	var resource_rect := resource_ctrl.get_global_rect()
	return minion_rat_rect.intersects(resource_rect)

func _is_control_fully_inside_feeding_area(ctrl: Control) -> bool:
	# Shared containment gate for passive targets and actors. This keeps route
	# planning and assignment selection from chasing objects that have drifted
	# outside the legal feeding-area union.
	if ctrl == null or not is_instance_valid(ctrl):
		return false
	if feeding_guides == null or not is_instance_valid(feeding_guides):
		return true
	if feeding_guides.has_method("is_control_fully_inside_feeding_area"):
		return bool(feeding_guides.call("is_control_fully_inside_feeding_area", ctrl))
	return true

func _is_minion_rat_inside_feeding_area(minion_rat_ctrl: Control) -> bool:
	return _is_control_fully_inside_feeding_area(minion_rat_ctrl)

func _is_fudge_carried_by_minion_rat(fudge_ctrl: Control, minion_rat_ctrl: Control) -> bool:
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return false
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return false
	if not _is_fudge_carried(fudge_ctrl):
		return false
	if not fudge_ctrl.has_method("get_carrier"):
		return false
	return fudge_ctrl.call("get_carrier") == minion_rat_ctrl

func _get_minion_rat_container_delivery_target_global(minion_rat_ctrl: Control) -> Vector2:
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return Vector2.ZERO
	if active_container == null or not is_instance_valid(active_container):
		return minion_rat_ctrl.global_position

	var container_rect: Rect2 = active_container.get_global_rect()
	var rat_size := _get_minion_rat_size(minion_rat_ctrl)
	return container_rect.get_center() - rat_size * 0.5

func _is_minion_rat_touching_active_container(minion_rat_ctrl: Control) -> bool:
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return false
	if active_container == null or not is_instance_valid(active_container):
		return false

	return minion_rat_ctrl.get_global_rect().intersects(active_container.get_global_rect())

func _get_minion_rat_return_to_feeding_area_target(minion_rat_ctrl: Control) -> Vector2:
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return Vector2.ZERO
	if feeding_guides == null or not is_instance_valid(feeding_guides):
		return minion_rat_ctrl.global_position
	var current_pos: Vector2 = minion_rat_ctrl.global_position
	var rat_size: Vector2 = _get_minion_rat_size(minion_rat_ctrl)
	var nearest_target := current_pos
	var geometry_debug: Dictionary = {}
	if feeding_guides.has_method("describe_rect_against_feeding_area_global"):
		geometry_debug = feeding_guides.call(
			"describe_rect_against_feeding_area_global",
			minion_rat_ctrl.get_global_rect()
		)

	if feeding_guides.has_method("nearest_valid_pos_for_size_global"):
		nearest_target = feeding_guides.call(
			"nearest_valid_pos_for_size_global",
			current_pos,
			rat_size
		)
		if nearest_target.distance_to(current_pos) > 0.1 or _is_minion_rat_inside_feeding_area(minion_rat_ctrl):
			return nearest_target

	# If the generic clamp says "stay where you are" while the rat is still
	# considered outside, choose the nearest interior point before falling back
	# to an edge anchor.
	if feeding_guides.has_method("get_nearest_interior_pos_for_size_global"):
		var interior_target: Vector2 = feeding_guides.call(
			"get_nearest_interior_pos_for_size_global",
			current_pos,
			rat_size
		)
		if interior_target.distance_to(current_pos) > 0.1:
			_trace_typed_minion_rat(
				"return_route_interior_fallback",
				minion_rat_ctrl,
				{
					"nearest_target": nearest_target,
					"fallback_target": interior_target,
					"geometry": geometry_debug,
				}
			)
			return interior_target

	if feeding_guides.has_method("get_nearest_edge_exit_data_for_size_global"):
		var entry_data: Dictionary = feeding_guides.call(
			"get_nearest_edge_exit_data_for_size_global",
			current_pos,
			rat_size,
			0.0
		)
		var edge_inside: Vector2 = entry_data.get("inside_pos", nearest_target)
		if edge_inside.distance_to(current_pos) > 0.1:
			_trace_typed_minion_rat(
				"return_route_fallback",
				minion_rat_ctrl,
				{
					"nearest_target": nearest_target,
					"fallback_target": edge_inside,
					"side": entry_data.get("side", ""),
					"geometry": geometry_debug,
				}
			)
			return edge_inside

	return nearest_target
	
func _can_minion_rat_collect_into_active_container_now() -> bool:
	# Dormant legacy guard for old minion transport jobs. Always false while the
	# container node is absent, which keeps this path inert.
	if active_container == null or not is_instance_valid(active_container):
		return false
	return _get_effective_reserved_container_fudge_load() < active_container.get_capacity()

func _get_effective_reserved_container_fudge_load() -> int:
	# Dormant legacy planning view for old container transport. The live resource
	# pickup flow does not use this, but keeping it harmless makes minion cleanup
	# low-risk until the old minion runtime is deleted.
	_prune_invalid_contained_fudges()
	_prune_invalid_minion_rat_runtime_state()

	var reserved_load: int = _get_contained_fudge_total_value_in_fudges()
	for minion_rat_ctrl in _minion_rat_to_fudge.keys():
		if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
			continue

		var fudge_ctrl := _minion_rat_to_fudge.get(minion_rat_ctrl, null) as Control
		if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
			continue
		if not _can_minion_rat_transport_fudge(minion_rat_ctrl, fudge_ctrl):
			continue

		# Only legacy transport jobs reserve future capacity.
		if (
			not _is_minion_rat_job_transport_fudge(minion_rat_ctrl)
			and not _is_fudge_carried_by_minion_rat(fudge_ctrl, minion_rat_ctrl)
		):
			continue

		# Contained legacy fudge is already represented by _contained_fudges.
		if _is_fudge_in_container(fudge_ctrl):
			continue

		reserved_load += _get_fudge_value_in_fudges(fudge_ctrl)

	return reserved_load

func _drop_fudge_from_carry_and_settle_to_feeding_area(fudge_ctrl: Control) -> bool:
	# Dormant legacy carry-release path for old minion transport jobs.
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return false
	if not _is_fudge_carried(fudge_ctrl):
		return false

	if fudge_ctrl.has_method("release_from_carrier"):
		fudge_ctrl.call("release_from_carrier")

	var idx := _carried_fudges.find(fudge_ctrl)
	if idx != -1:
		_carried_fudges.remove_at(idx)

	fudge_ctrl.z_index = 0
	_reparent_keep_global(fudge_ctrl, spawn_layer)
	call_deferred("_deferred_settle_dropped_carried_fudge", fudge_ctrl)
	return true

func _deferred_settle_dropped_carried_fudge(fudge_ctrl: Control) -> void:
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return
	_settle_fudge_into_feeding_area(fudge_ctrl)

func _continue_minion_rat_carried_delivery_runtime(minion_rat_ctrl: Control, assigned_fudge: Control, delta: float) -> bool:
	# Dormant legacy delivery path for old minion transport jobs.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return false
	if assigned_fudge == null or not is_instance_valid(assigned_fudge):
		return false
	if not _is_fudge_carried_by_minion_rat(assigned_fudge, minion_rat_ctrl):
		return false
	if not _can_minion_rat_transport_fudge(minion_rat_ctrl, assigned_fudge):
		# If a dormant minion loses transport permission for its carried legacy
		# target during a subtype rebalance, drop it cleanly back into the world.
		_trace_typed_minion_rat(
			"carry_delivery_aborted",
			minion_rat_ctrl,
			{
				"reason": "transport_permission_lost",
				"fudge_type": _get_fudge_type_id(assigned_fudge),
			}
		)
		if _is_minion_rat_inside_feeding_area(minion_rat_ctrl):
			_release_fudge_from_carry_to_feeding_area(assigned_fudge)
		else:
			_drop_fudge_from_carry_and_settle_to_feeding_area(assigned_fudge)
		_clear_minion_rat_assignment_for_rat(minion_rat_ctrl)
		_clear_minion_rat_job(minion_rat_ctrl)
		return true

	if active_container == null or not is_instance_valid(active_container):
		return true
	if not active_container.can_accept_more():
		_trace_typed_minion_rat(
			"carry_delivery_aborted",
			minion_rat_ctrl,
			{
				"reason": "container_full",
				"fudge_type": _get_fudge_type_id(assigned_fudge),
			}
		)
		if _is_minion_rat_inside_feeding_area(minion_rat_ctrl):
			_release_fudge_from_carry_to_feeding_area(assigned_fudge)
		else:
			_drop_fudge_from_carry_and_settle_to_feeding_area(assigned_fudge)
		_clear_minion_rat_assignment_for_rat(minion_rat_ctrl)
		if not _is_minion_rat_inside_feeding_area(minion_rat_ctrl):
			var overflow_return_target := _get_minion_rat_return_to_feeding_area_target(minion_rat_ctrl)
			_set_minion_rat_return_route_with_trace(
				minion_rat_ctrl,
				overflow_return_target,
				"transport_overflow_return"
			)
			_set_minion_rat_state(minion_rat_ctrl, MINION_RAT_STATE_PURSUING)
			_advance_minion_rat_along_route(minion_rat_ctrl, delta)
		else:
			_choose_new_minion_rat_wander_route(minion_rat_ctrl)
		return true

	if _is_minion_rat_touching_active_container(minion_rat_ctrl):
		_trace_typed_minion_rat(
			"delivered_to_container",
			minion_rat_ctrl,
			{
				"fudge_type": _get_fudge_type_id(assigned_fudge),
			}
		)
		_accept_fudge_into_active_container(assigned_fudge)
		_clear_minion_rat_assignment_for_rat(minion_rat_ctrl)
		return true

	var delivery_target := _get_minion_rat_container_delivery_target_global(minion_rat_ctrl)
	_set_actor_route_waypoints(minion_rat_ctrl, [delivery_target])
	_set_minion_rat_state(minion_rat_ctrl, MINION_RAT_STATE_PURSUING)
	_advance_minion_rat_along_route(minion_rat_ctrl, delta)
	return true

func _reset_minion_rat_eating_progress(minion_rat_ctrl: Control) -> void:
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	if minion_rat_ctrl.has_method("reset_eat_elapsed_seconds"):
		minion_rat_ctrl.call("reset_eat_elapsed_seconds")

func _start_minion_rat_eating(minion_rat_ctrl: Control) -> void:
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	_reset_minion_rat_eating_progress(minion_rat_ctrl)
	if minion_rat_ctrl.has_method("clear_route_waypoints"):
		minion_rat_ctrl.call("clear_route_waypoints")
	_set_minion_rat_state(minion_rat_ctrl, MINION_RAT_STATE_EATING)

func _consume_fudge_with_minion_rat(minion_rat_ctrl: Control, fudge_ctrl: Control) -> void:
	# Dormant legacy consumption cleanup:
	# - remove the consumed legacy target from loose-object/runtime registries
	# - clear the minion-rat assignment
	# - send the minion back to its normal wandering loop
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		_clear_minion_rat_assignment_for_rat(minion_rat_ctrl)
		_choose_new_minion_rat_wander_route(minion_rat_ctrl)
		return

	_clear_wild_rat_tracking_for_fudge(fudge_ctrl)
	_clear_minion_rat_tracking_for_fudge(fudge_ctrl)
	_unregister_feeding_occupant(fudge_ctrl)
	_feeding_in_motion.erase(fudge_ctrl)
	_bounce_chain_depth_by_ctrl.erase(fudge_ctrl)

	if is_instance_valid(fudge_ctrl):
		fudge_ctrl.queue_free()

	_reset_minion_rat_eating_progress(minion_rat_ctrl)
	_choose_new_minion_rat_wander_route(minion_rat_ctrl)
	_request_minion_rat_overwatch_refresh()

func _complete_minion_rat_resource_pickup(minion_rat_ctrl: Control, resource_ctrl: Control) -> void:
	# Finalize one resource pickup attempt by a minion rat.
	#
	# Success path:
	# - call the collectible's shared try_collect() logic
	# - clear the world-level minion/resource assignment
	# - reset the minion's work timer
	# - keep sweeping the local cleanup pocket if it still has live resources
	# - otherwise hand control back to the normal priority ladder immediately
	#
	# Failure path:
	# - clear the minion/resource assignment
	# - reset timer and return to wander
	#
	# The shared collectible's try_collect() remains the authority on whether
	# collection really succeeds. That keeps wallet-cap checks and resource-row
	# accounting in one place instead of duplicating them in minion runtime code.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return

	if resource_ctrl != null and is_instance_valid(resource_ctrl):
		resource_ctrl.call("try_collect")

	if resource_ctrl != null and is_instance_valid(resource_ctrl):
		_clear_minion_rat_tracking_for_resource(resource_ctrl)
	else:
		_clear_minion_rat_resource_assignment_for_rat(minion_rat_ctrl)

	_reset_minion_rat_eating_progress(minion_rat_ctrl)
	if _try_assign_next_resource_cleanup_target_to_minion_rat(minion_rat_ctrl):
		return

	_clear_minion_rat_job(minion_rat_ctrl)
	if not _assign_best_available_target_to_minion_rat(minion_rat_ctrl):
		_choose_new_minion_rat_wander_route(minion_rat_ctrl)
	_request_minion_rat_overwatch_refresh()

func _on_minion_rat_enter_finished(minion_rat_ctrl: Control) -> void:
	# Dormant minion entry completion: legacy minions begin shared wandering
	# after entering if a debug/compatibility path ever spawns them.
	_choose_new_minion_rat_wander_route(minion_rat_ctrl)

func _on_minion_rat_exit_finished(minion_rat_ctrl: Control) -> void:
	# Rebalance exits and dormant minion-despawn flows both resolve here:
	# free the actor, then defer the next composition sync until tree-exit cleanup
	# has removed the old reference from the live registries.
	if minion_rat_ctrl != null and is_instance_valid(minion_rat_ctrl):
		minion_rat_ctrl.queue_free()
	call_deferred("_sync_minion_rat_population_to_cap")

func _choose_new_minion_rat_wander_route(minion_rat_ctrl: Control) -> void:
	_choose_new_actor_wander_route(
		minion_rat_ctrl,
		MINION_RAT_STATE_WANDERING,
		_get_minion_rat_size(minion_rat_ctrl)
	)

func _advance_minion_rat_along_route(minion_rat_ctrl: Control, delta: float) -> bool:
	return _advance_actor_along_route(
		minion_rat_ctrl,
		delta,
		_get_minion_rat_move_speed_px_per_second(minion_rat_ctrl),
		ANIMAL_ROUTE_REACHED_EPSILON
	)

func _should_minion_rat_leave_shared_wander_for_species_logic(minion_rat_ctrl: Control) -> bool:
	# Shared wandering is only appropriate for minion rats while they have
	# nothing actionable to do under the per-rat job hierarchy.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return false

	var assigned_fudge := _get_assigned_fudge_for_minion_rat(minion_rat_ctrl)
	var assigned_resource := _get_assigned_resource_for_minion_rat(minion_rat_ctrl)
	if assigned_fudge != null:
		return true
	if assigned_resource != null:
		return true
	if _find_nearest_loose_fudge_for_minion_rat_transport_assignment(minion_rat_ctrl) != null:
		return true
	if _find_nearest_resource_collectible_for_minion_rat_assignment(minion_rat_ctrl) != null:
		return true
	if _find_nearest_loose_fudge_for_minion_rat_eat_assignment(minion_rat_ctrl) != null:
		return true
	return false

func _update_single_minion_rat_behavior(minion_rat_ctrl: Control, delta: float) -> void:
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return

	if _update_actor_shared_movement_runtime(
		minion_rat_ctrl,
		delta,
		_get_minion_rat_move_speed_px_per_second(minion_rat_ctrl),
		MINION_RAT_STATE_ENTERING,
		MINION_RAT_STATE_WANDERING,
		MINION_RAT_STATE_EXITING,
		Callable(self, "_choose_new_minion_rat_wander_route"),
		Callable(self, "_on_minion_rat_enter_finished"),
		Callable(self, "_on_minion_rat_exit_finished"),
		Callable(self, "_should_minion_rat_leave_shared_wander_for_species_logic")
	):
		return

	var state: int = _get_minion_rat_state(minion_rat_ctrl)

	var assigned_fudge := _get_assigned_fudge_for_minion_rat(minion_rat_ctrl)
	var assigned_resource := _get_assigned_resource_for_minion_rat(minion_rat_ctrl)
	var minion_job: String = _get_minion_rat_job(minion_rat_ctrl)
	if _is_minion_rat_resource_cleanup_mode_active(minion_rat_ctrl):
		_advance_minion_rat_resource_cleanup_elapsed(minion_rat_ctrl, delta)

	# Minion runtime intentionally stays species-specific from here downward.
	# Shared actor movement has already handled ENTERING / WANDERING / EXITING.
	#
	# What remains here is the per-rat job-driven behavior contract:
	# - transport_fudge
	# - collect_resource
	# - eat_fudge
	# - wander when unassigned
	if assigned_fudge == null and assigned_resource == null:
		if not _is_minion_rat_inside_feeding_area(minion_rat_ctrl):
			var return_target := _get_minion_rat_return_to_feeding_area_target(minion_rat_ctrl)
			_set_minion_rat_return_route_with_trace(
				minion_rat_ctrl,
				return_target,
				"idle_outside_feeding_area"
			)
			_set_minion_rat_state(minion_rat_ctrl, MINION_RAT_STATE_PURSUING)
			_advance_minion_rat_along_route(minion_rat_ctrl, delta)
			return

		if not _assign_best_available_target_to_minion_rat(minion_rat_ctrl):
			if state != MINION_RAT_STATE_WANDERING:
				_choose_new_minion_rat_wander_route(minion_rat_ctrl)
			return

		assigned_fudge = _get_assigned_fudge_for_minion_rat(minion_rat_ctrl)
		assigned_resource = _get_assigned_resource_for_minion_rat(minion_rat_ctrl)
		minion_job = _get_minion_rat_job(minion_rat_ctrl)

	if assigned_resource != null or minion_job == MINION_JOB_COLLECT_RESOURCE:
		if not _is_resource_collectible_eligible_for_minion_rat_assignment(assigned_resource, minion_rat_ctrl):
			_clear_minion_rat_resource_assignment_for_rat(minion_rat_ctrl)
			if _try_assign_next_resource_cleanup_target_to_minion_rat(minion_rat_ctrl):
				assigned_resource = _get_assigned_resource_for_minion_rat(minion_rat_ctrl)
			else:
				_clear_minion_rat_job(minion_rat_ctrl)
				_reset_minion_rat_eating_progress(minion_rat_ctrl)
				_request_minion_rat_overwatch_refresh()
				if not _assign_best_available_target_to_minion_rat(minion_rat_ctrl):
					if _get_minion_rat_state(minion_rat_ctrl) != MINION_RAT_STATE_WANDERING:
						_choose_new_minion_rat_wander_route(minion_rat_ctrl)
				return

		_set_minion_rat_job(minion_rat_ctrl, MINION_JOB_COLLECT_RESOURCE)

		if _is_minion_rat_in_resource_pickup_range(minion_rat_ctrl, assigned_resource):
			if _get_minion_rat_state(minion_rat_ctrl) != MINION_RAT_STATE_EATING:
				_start_minion_rat_eating(minion_rat_ctrl)
				return

			# Re-check target validity / wallet room every frame while the pickup
			# timer is running so a wallet-full race or stale target clears
			# immediately instead of leaving the worker stuck.
			if not _is_resource_collectible_eligible_for_minion_rat_assignment(assigned_resource, minion_rat_ctrl):
				_clear_minion_rat_resource_assignment_for_rat(minion_rat_ctrl)
				if _try_assign_next_resource_cleanup_target_to_minion_rat(minion_rat_ctrl):
					return
				_clear_minion_rat_job(minion_rat_ctrl)
				_reset_minion_rat_eating_progress(minion_rat_ctrl)
				_request_minion_rat_overwatch_refresh()
				if not _assign_best_available_target_to_minion_rat(minion_rat_ctrl):
					if _get_minion_rat_state(minion_rat_ctrl) != MINION_RAT_STATE_WANDERING:
						_choose_new_minion_rat_wander_route(minion_rat_ctrl)
				return

			if minion_rat_ctrl.has_method("add_eat_elapsed_seconds"):
				minion_rat_ctrl.call("add_eat_elapsed_seconds", delta)

			var pickup_elapsed: float = 0.0
			if minion_rat_ctrl.has_method("get_eat_elapsed_seconds"):
				pickup_elapsed = float(minion_rat_ctrl.call("get_eat_elapsed_seconds"))

			if pickup_elapsed >= GameState.get_minion_resource_pickup_duration_seconds():
				_complete_minion_rat_resource_pickup(minion_rat_ctrl, assigned_resource)
			return

		_reset_minion_rat_eating_progress(minion_rat_ctrl)

		var resource_target_pos := _get_minion_rat_interaction_target_pos(minion_rat_ctrl, assigned_resource)
		if _should_refresh_minion_rat_pursuit_route(minion_rat_ctrl, resource_target_pos):
			var resource_route := _build_minion_rat_route_to_pos(minion_rat_ctrl, resource_target_pos)
			_set_minion_rat_pursuit_route(
				minion_rat_ctrl,
				resource_route,
				assigned_resource,
				resource_target_pos,
				"collect_resource"
			)
		_set_minion_rat_state(minion_rat_ctrl, MINION_RAT_STATE_PURSUING)
		_advance_minion_rat_along_route(minion_rat_ctrl, delta)
		return

	if assigned_fudge != null and _is_minion_rat_job_transport_fudge(minion_rat_ctrl):
		if _is_fudge_carried_by_minion_rat(assigned_fudge, minion_rat_ctrl):
			_continue_minion_rat_carried_delivery_runtime(minion_rat_ctrl, assigned_fudge, delta)
			return

		if not _is_fudge_available_for_minion_rat_assignment(assigned_fudge, minion_rat_ctrl):
			# Legacy target pickup / drag-start makes this old loose target
			# temporarily unavailable. For transport jobs we do not keep a stale
			# assignment, because that blocks overwatch from selecting a new target.
			_clear_minion_rat_assignment_for_rat(minion_rat_ctrl)
			_clear_minion_rat_job(minion_rat_ctrl)
			_reset_minion_rat_eating_progress(minion_rat_ctrl)

			if not _assign_best_available_target_to_minion_rat(minion_rat_ctrl):
				if _get_minion_rat_state(minion_rat_ctrl) != MINION_RAT_STATE_WANDERING:
					_choose_new_minion_rat_wander_route(minion_rat_ctrl)
			return

		if _is_minion_rat_in_eating_range(minion_rat_ctrl, assigned_fudge):
			_align_minion_rat_facing_for_fudge_target(minion_rat_ctrl, assigned_fudge)
			var carry_anchor_offset: Vector2 = (
				assigned_fudge.global_position - _get_fudge_carry_anchor_global(minion_rat_ctrl)
			)
			if _begin_fudge_carry(assigned_fudge, minion_rat_ctrl, carry_anchor_offset):
				if minion_rat_ctrl.has_method("clear_route_waypoints"):
					minion_rat_ctrl.call("clear_route_waypoints")
			return

		var transport_target_pos := _get_minion_rat_interaction_target_pos(minion_rat_ctrl, assigned_fudge)
		if _should_refresh_minion_rat_pursuit_route(minion_rat_ctrl, transport_target_pos):
			var transport_route := _build_minion_rat_route_to_pos(minion_rat_ctrl, transport_target_pos)
			_set_minion_rat_pursuit_route(
				minion_rat_ctrl,
				transport_route,
				assigned_fudge,
				transport_target_pos,
				"transport_fudge"
			)
		_set_minion_rat_state(minion_rat_ctrl, MINION_RAT_STATE_PURSUING)
		_advance_minion_rat_along_route(minion_rat_ctrl, delta)
		return

	# EAT job
	if assigned_fudge != null:
		_set_minion_rat_job(minion_rat_ctrl, MINION_JOB_EAT_FUDGE)
	else:
		_clear_minion_rat_job(minion_rat_ctrl)

	if assigned_fudge != null and _is_fudge_carried_by_minion_rat(assigned_fudge, minion_rat_ctrl):
		if _is_minion_rat_inside_feeding_area(minion_rat_ctrl):
			_release_fudge_from_carry_to_feeding_area(assigned_fudge)
		else:
			_continue_minion_rat_carried_delivery_runtime(minion_rat_ctrl, assigned_fudge, delta)
			return

	if assigned_fudge == null and not _is_minion_rat_inside_feeding_area(minion_rat_ctrl):
		var eat_return_target := _get_minion_rat_return_to_feeding_area_target(minion_rat_ctrl)
		_set_minion_rat_return_route_with_trace(
			minion_rat_ctrl,
			eat_return_target,
			"eat_job_outside_feeding_area"
		)
		_set_minion_rat_state(minion_rat_ctrl, MINION_RAT_STATE_PURSUING)
		_advance_minion_rat_along_route(minion_rat_ctrl, delta)
		return

	if assigned_fudge == null:
		var candidate_fudge := _find_nearest_loose_fudge_for_minion_rat_eat_assignment(minion_rat_ctrl)
		if candidate_fudge == null:
			_clear_minion_rat_job(minion_rat_ctrl)
			if state != MINION_RAT_STATE_WANDERING:
				_choose_new_minion_rat_wander_route(minion_rat_ctrl)
			return
		_assign_fudge_to_minion_rat(candidate_fudge, minion_rat_ctrl)
		_set_minion_rat_job(minion_rat_ctrl, MINION_JOB_EAT_FUDGE)
		assigned_fudge = candidate_fudge

	if state == MINION_RAT_STATE_EATING:
		if not _is_fudge_available_for_minion_rat_assignment(assigned_fudge, minion_rat_ctrl):
			# Legacy target pickup / drag-start makes this old loose target
			# temporarily unavailable. For eat jobs we also clear immediately so
			# overwatch can pick a new target instead of leaving the rat stuck.
			_clear_minion_rat_assignment_for_rat(minion_rat_ctrl)
			_clear_minion_rat_job(minion_rat_ctrl)
			_reset_minion_rat_eating_progress(minion_rat_ctrl)

			if not _assign_best_available_target_to_minion_rat(minion_rat_ctrl):
				if _get_minion_rat_state(minion_rat_ctrl) != MINION_RAT_STATE_WANDERING:
					_choose_new_minion_rat_wander_route(minion_rat_ctrl)
			return

		if not _is_minion_rat_in_eating_range(minion_rat_ctrl, assigned_fudge):
			# Target moved enough that the minion rat should resume active pursuit.
			if not _is_fudge_available_for_minion_rat_assignment(assigned_fudge, minion_rat_ctrl):
				_clear_minion_rat_assignment_for_rat(minion_rat_ctrl)
				_clear_minion_rat_job(minion_rat_ctrl)
				_reset_minion_rat_eating_progress(minion_rat_ctrl)
				if not _assign_best_available_target_to_minion_rat(minion_rat_ctrl):
					if _get_minion_rat_state(minion_rat_ctrl) != MINION_RAT_STATE_WANDERING:
						_choose_new_minion_rat_wander_route(minion_rat_ctrl)
				return
			_reset_minion_rat_eating_progress(minion_rat_ctrl)
			var rejoin_target_pos := _get_minion_rat_interaction_target_pos(minion_rat_ctrl, assigned_fudge)
			var rejoin_route := _build_minion_rat_route_to_pos(minion_rat_ctrl, rejoin_target_pos)
			_set_minion_rat_pursuit_route(
				minion_rat_ctrl,
				rejoin_route,
				assigned_fudge,
				rejoin_target_pos,
				"eat_rejoin"
			)
			_set_minion_rat_state(minion_rat_ctrl, MINION_RAT_STATE_PURSUING)
			_advance_minion_rat_along_route(minion_rat_ctrl, delta)
			return

		if minion_rat_ctrl.has_method("add_eat_elapsed_seconds"):
			minion_rat_ctrl.call("add_eat_elapsed_seconds", delta)

		var eat_elapsed: float = 0.0
		if minion_rat_ctrl.has_method("get_eat_elapsed_seconds"):
			eat_elapsed = float(minion_rat_ctrl.call("get_eat_elapsed_seconds"))

		if eat_elapsed >= _get_minion_rat_eat_time_seconds(minion_rat_ctrl):
			_consume_fudge_with_minion_rat(minion_rat_ctrl, assigned_fudge)
		return

	if _is_fudge_available_for_minion_rat_assignment(assigned_fudge, minion_rat_ctrl):
		if _is_minion_rat_in_eating_range(minion_rat_ctrl, assigned_fudge):
			_align_minion_rat_facing_for_fudge_target(minion_rat_ctrl, assigned_fudge)
			if _get_minion_rat_state(minion_rat_ctrl) != MINION_RAT_STATE_EATING:
				_start_minion_rat_eating(minion_rat_ctrl)
			return

		var eat_target_pos := _get_minion_rat_interaction_target_pos(minion_rat_ctrl, assigned_fudge)
		if _should_refresh_minion_rat_pursuit_route(minion_rat_ctrl, eat_target_pos):
			var route := _build_minion_rat_route_to_pos(minion_rat_ctrl, eat_target_pos)
			_set_minion_rat_pursuit_route(
				minion_rat_ctrl,
				route,
				assigned_fudge,
				eat_target_pos,
				"eat_fudge"
			)
		_set_minion_rat_state(minion_rat_ctrl, MINION_RAT_STATE_PURSUING)
		_advance_minion_rat_along_route(minion_rat_ctrl, delta)
		return
	else:
		# The assigned legacy eat target stopped being claimable/pursuable while
		# this rat was still in pursuit. Clear the stale assignment immediately
		# so the rat can choose a new target instead of idling on a dead claim.
		_clear_minion_rat_assignment_for_rat(minion_rat_ctrl)
		_reset_minion_rat_eating_progress(minion_rat_ctrl)
		_clear_minion_rat_job(minion_rat_ctrl)
		if not _assign_best_available_target_to_minion_rat(minion_rat_ctrl):
			if _get_minion_rat_state(minion_rat_ctrl) != MINION_RAT_STATE_WANDERING:
				_choose_new_minion_rat_wander_route(minion_rat_ctrl)
		return

func _update_minion_rat_behavior_runtime(delta: float) -> void:
	# Runtime execution pass for minion rats.
	#
	# Conceptual split:
	# - overwatch chooses and owns assignments / job intent
	# - behavior runtime executes the currently chosen job on the ground
	#
	# This separation is intentional. It lets later changes adjust priority,
	# assignment policy, or cross-animal arbitration without tangling that logic
	# together with locomotion, pickup timing, carrying, and eating behavior.
	if delta <= 0.0:
		return
	var live_snapshot: Array[Control] = _minion_rats.duplicate()
	for minion_rat_ctrl in live_snapshot:
		_update_single_minion_rat_behavior(minion_rat_ctrl, delta)

func _on_resource_auto_sell_toggled(pressed: bool, resource_key: String) -> void:
	# Generic auto-sell toggle handler for a resource row.
	# When a row is being programmatically synced, ignore the signal so we do not
	# accidentally write state back into GameState during UI refresh.
	if _syncing_resource_auto:
		return
	var cur := GameState.get_resource_auto_mode(resource_key)
	if pressed:
		GameState.set_resource_auto_mode(resource_key, GameState.AutoMode.SELL)
	elif GameState.is_auto_sell_restore_pending(resource_key):
		GameState.cancel_auto_sell_restore(resource_key)
	elif cur == GameState.AutoMode.SELL:
		GameState.set_resource_auto_mode(resource_key, GameState.AutoMode.NONE)

func _update_readout() -> void:
	if not DEBUG_READOUT_ENABLED:
		return
	if readout == null or not is_instance_valid(readout):
		return
	var lines: Array[String] = []

	lines.append("Active_Collectibles = %d" % _active_collectibles)
	lines.append(_overlap_line)

	if _upgrade_service != null:
		lines.append("Upgrade_First = %s" % GameState.get_first_unlocked_upgrade_id())
		lines.append("Upgrade_Radius = %d" % _upgrade_service.get_current_visibility_radius())
		lines.append("Upgrade_Visible_Count = %d" % _upgrade_service.get_visible_node_ids().size())
		lines.append("Upgrade_Ready = %s" % ", ".join(_upgrade_service.get_prereq_ready_node_ids()))
		lines.append("Upgrade_Unlockable = %s" % ", ".join(_upgrade_service.get_unlockable_node_ids()))
		lines.append("Upgrade_Flags = %s" % ", ".join(GameState.get_enabled_upgrade_flags()))

	readout.text = "\n".join(lines)

func _get_runtime_seconds() -> float:
	# Returns monotonic runtime in seconds while the app is running.
	# This is suitable for gameplay timers because it is based on real elapsed time,
	# not frame count, and it does not advance while the app is closed.
	return float(Time.get_ticks_msec()) / 1000.0

func _reparent_keep_global(ctrl: Control, new_parent: Node) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	var gp := ctrl.global_position
	var old_parent := ctrl.get_parent()
	if old_parent == new_parent:
		ctrl.global_position = gp
		return
	if old_parent != null:
		old_parent.remove_child(ctrl)
	new_parent.add_child(ctrl)
	ctrl.global_position = gp
	
# Dormant legacy container predicate. The active container no longer exists, so
# live code should not route anything through this path; it remains only to keep
# old minion carry helpers harmless until the legacy transport branch is deleted.
func _is_fudge_in_container(fudge_ctrl: Control) -> bool:
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return false
	return _contained_fudges.has(fudge_ctrl)

func _is_fudge_carried(fudge_ctrl: Control) -> bool:
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return false
	if fudge_ctrl.has_method("is_carried"):
		return bool(fudge_ctrl.call("is_carried"))
	return false

func _prune_invalid_carried_fudges() -> void:
	for i in range(_carried_fudges.size() - 1, -1, -1):
		var fudge_ref: Variant = _carried_fudges[i]
		if fudge_ref == null or not is_instance_valid(fudge_ref):
			_carried_fudges.remove_at(i)
			continue
		var fudge_ctrl := fudge_ref as Control
		if fudge_ctrl == null:
			_carried_fudges.remove_at(i)
			continue
		if not _is_fudge_carried(fudge_ctrl):
			_carried_fudges.remove_at(i)

func _begin_fudge_carry(fudge_ctrl: Control, carrier_ctrl: Control, carry_anchor_offset: Vector2) -> bool:
	# Dormant legacy carry path for old minion fudge transport.
	#
	# Responsibilities:
	# - stop landed passive-object participation
	# - stop unattended/assignment tracking that only makes sense for loose legacy targets
	# - move visuals into CarryLayer
	# - store carried state on the legacy target scene
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return false
	if carrier_ctrl == null or not is_instance_valid(carrier_ctrl):
		return false
	if _is_fudge_in_container(fudge_ctrl):
		return false
	if _is_fudge_carried(fudge_ctrl):
		return false
	if _feeding_in_motion.has(fudge_ctrl) and bool(_feeding_in_motion[fudge_ctrl]) == true:
		return false

	_clear_wild_rat_tracking_for_fudge(fudge_ctrl)
	_unregister_feeding_occupant(fudge_ctrl)
	_bounce_chain_depth_by_ctrl.erase(fudge_ctrl)

	if fudge_ctrl.has_method("mark_as_carried"):
		fudge_ctrl.call("mark_as_carried", carrier_ctrl, carry_anchor_offset)

	var target_parent: Control = carry_layer
	if target_parent == null or not is_instance_valid(target_parent):
		target_parent = animal_layer
	if target_parent != null and is_instance_valid(target_parent):
		_reparent_keep_global(fudge_ctrl, target_parent)

	fudge_ctrl.z_index = carrier_ctrl.z_index + 1

	if not _carried_fudges.has(fudge_ctrl):
		_carried_fudges.append(fudge_ctrl)

	_update_single_carried_fudge_position(fudge_ctrl)
	_refresh_minion_rat_job_display(carrier_ctrl)
	return true

func _release_fudge_from_carry_to_feeding_area(fudge_ctrl: Control) -> bool:
	# Dormant legacy release path for old minion fudge transport.
	#
	# This helper is specifically for the "back to loose world object" path:
	# - collect -> eat switch while still inside the old loose-object area
	# - collect-mode overflow handling while still inside that area
	# - defensive recovery if carry ownership is lost unexpectedly
	# - always re-enter through the normal settle flow so large legacy targets cannot be
	#   re-registered at an unreachable carried offset
	#
	# Container delivery is intentionally not active in the refactor baseline.
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return false
	if not _is_fudge_carried(fudge_ctrl):
		return false

	if fudge_ctrl.has_method("release_from_carrier"):
		fudge_ctrl.call("release_from_carrier")

	var idx := _carried_fudges.find(fudge_ctrl)
	if idx != -1:
		_carried_fudges.remove_at(idx)

	fudge_ctrl.z_index = 0
	_reparent_keep_global(fudge_ctrl, spawn_layer)
	call_deferred("_settle_fudge_into_feeding_area", fudge_ctrl)
	return true

func _update_single_carried_fudge_position(fudge_ctrl: Control) -> void:
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return
	if not _is_fudge_carried(fudge_ctrl):
		return
	if not fudge_ctrl.has_method("get_carrier"):
		return
	if not fudge_ctrl.has_method("get_carry_anchor_offset"):
		return

	var carrier_ctrl := fudge_ctrl.call("get_carrier") as Control
	if carrier_ctrl == null or not is_instance_valid(carrier_ctrl):
		return

	var carry_anchor_offset: Vector2 = fudge_ctrl.call("get_carry_anchor_offset")
	var dynamic_offset_info := _get_dynamic_rat_fudge_carry_anchor_offset(fudge_ctrl, carrier_ctrl)
	if bool(dynamic_offset_info.get("available", false)):
		carry_anchor_offset = Vector2(dynamic_offset_info.get("offset", carry_anchor_offset))
	fudge_ctrl.global_position = _get_fudge_carry_anchor_global(carrier_ctrl) + carry_anchor_offset

func _update_carried_fudge_follow_runtime() -> void:
	_prune_invalid_carried_fudges()

	for i in range(_carried_fudges.size() - 1, -1, -1):
		var fudge_ref: Variant = _carried_fudges[i]
		if fudge_ref == null or not is_instance_valid(fudge_ref):
			_carried_fudges.remove_at(i)
			continue
		var fudge_ctrl := fudge_ref as Control
		if fudge_ctrl == null:
			_carried_fudges.remove_at(i)
			continue
		if not _is_fudge_carried(fudge_ctrl):
			_carried_fudges.remove_at(i)
			continue

		var carrier_ctrl: Control = null
		if fudge_ctrl.has_method("get_carrier"):
			carrier_ctrl = fudge_ctrl.call("get_carrier") as Control

		if carrier_ctrl == null or not is_instance_valid(carrier_ctrl):
			# Carrier vanished unexpectedly. Drop cleanly back into feeding-area ownership.
			_release_fudge_from_carry_to_feeding_area(fudge_ctrl)
			continue

		_update_single_carried_fudge_position(fudge_ctrl)

func _tween_move_passive_feeding_object_to(
		ctrl: Control,
		target_global_pos: Vector2,
		duration_sec: float,
		ensure_spawn_layer_on_finish: bool,
		placement_reason_on_finish: String = "tween_landed"
	) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	if _is_fudge_in_container(ctrl):
		return
	if _is_fudge_carried(ctrl):
		return

	# Prevent re-entrant motion for the same object.
	if _feeding_in_motion.has(ctrl) and bool(_feeding_in_motion[ctrl]) == true:
		return
	_feeding_in_motion[ctrl] = true
	_set_bone_slave_resource_collectible_in_motion(ctrl, true)

	# Temporarily disable interaction.
	var old_filter := ctrl.mouse_filter
	ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# While moving, it should not count as a landed occupant.
	_unregister_feeding_occupant(ctrl)
	_reserve_landing_rect_for(ctrl, target_global_pos)

	# Tween move.
	var tw := create_tween()
	tw.tween_property(ctrl, "global_position", target_global_pos, duration_sec)\
		.set_trans(Tween.TRANS_SINE)\
		.set_ease(Tween.EASE_OUT)
	await tw.finished

	# Restore interaction.
	ctrl.mouse_filter = old_filter

	# Treat the end of motion as "landed": ensure it lives in SpawnLayer and re-register it.
	if ensure_spawn_layer_on_finish and spawn_layer != null and is_instance_valid(spawn_layer):
		_reparent_keep_global(ctrl, spawn_layer)
	_register_feeding_occupant(ctrl)
	_release_reservation_for(ctrl)

	# Clear motion guard.
	_feeding_in_motion.erase(ctrl)

	# End of discrete move while landed => placement event.
	# This covers:
	# - drift-back tween completion
	# - bounce tween completion
	_on_feeding_object_placed(ctrl, placement_reason_on_finish)

func _reset_bounce_chain_depth(ctrl: Control) -> void:
	if ctrl == null:
		return
	_bounce_chain_depth_by_ctrl[ctrl] = 0

func _get_bounce_chain_depth(ctrl: Control) -> int:
	if ctrl == null:
		return 0
	if not _bounce_chain_depth_by_ctrl.has(ctrl):
		return 0
	return int(_bounce_chain_depth_by_ctrl[ctrl])

func _increment_bounce_chain_depth(ctrl: Control) -> int:
	var next_depth := _get_bounce_chain_depth(ctrl) + 1
	_bounce_chain_depth_by_ctrl[ctrl] = next_depth
	return next_depth
	
# --- Occupant tracking ---
func _register_feeding_occupant(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	if _is_fudge_in_container(ctrl):
		return
	if _is_fudge_carried(ctrl):
		return
	if _feeding_occupants.has(ctrl):
		return
	_feeding_occupants.append(ctrl)
	# Clean up if it gets freed some other way.
	ctrl.tree_exiting.connect(func():
		# Reparenting temporarily removes a node from the tree; that should NOT count as "gone".
		# Only unregister if this node is actually being deleted.
		if ctrl != null and is_instance_valid(ctrl) and ctrl.is_queued_for_deletion():
			_bounce_chain_depth_by_ctrl.erase(ctrl)
			_unregister_feeding_occupant(ctrl)
	)
	_check_feeding_overlaps()

func _unregister_feeding_occupant(ctrl: Control) -> void:
	if ctrl == null:
		return
	var idx := _feeding_occupants.find(ctrl)
	if idx != -1:
		_feeding_occupants.remove_at(idx)
	_release_reservation_for(ctrl)
	_check_feeding_overlaps()

func _feeding_occupants_line() -> String:
	# Prune invalid refs as we go so the readout matches reality.
	for i in range(_feeding_occupants.size() - 1, -1, -1):
		var o := _feeding_occupants[i]
		if o == null or not is_instance_valid(o):
			_feeding_occupants.remove_at(i)

	if _feeding_occupants.is_empty():
		return "Feeding_Occupants = (none)"

	var parts: Array[String] = []
	for i in range(_feeding_occupants.size()):
		var o := _feeding_occupants[i]
		# Include both node name and class so you can distinguish future occupants.
		parts.append("%d:%s/%s" % [i, o.name, o.get_class()])
	return "Feeding_Occupants = " + ", ".join(parts)

func _check_feeding_overlaps(trigger_ctrl: Control = null) -> Array[Control]:
	# Computes *landed* overlaps only (SpawnLayer occupants).
	# This function only does work when called (event-driven),
	# and only updates state if the overlap pair set has changed.
	#
	# If trigger_ctrl is provided, this also returns the list of OTHER landed occupants
	# that overlap trigger_ctrl (based on UI-space global rect intersection).
	if trigger_ctrl != null and _is_fudge_in_container(trigger_ctrl):
		return []
	if trigger_ctrl != null and _is_fudge_carried(trigger_ctrl):
		return []

	var pairs := _compute_landed_overlap_pairs()
	if pairs == _last_overlap_pairs:
		# Still compute trigger overlaps on demand even if the global pair set didn't change.
		return _compute_trigger_landed_overlaps(trigger_ctrl)
	_last_overlap_pairs = pairs.duplicate()
	_overlap_line = "Feeding_Overlap = " + (_pairs_to_string(pairs) if not pairs.is_empty() else "none")
	return _compute_trigger_landed_overlaps(trigger_ctrl)

func _compute_trigger_landed_overlaps(trigger_ctrl: Control) -> Array[Control]:
	# Returns occupants that overlap trigger_ctrl, considering only "landed" occupants (SpawnLayer).
	# If trigger_ctrl is null or not landed, returns empty.
	var overlaps: Array[Control] = []
	if trigger_ctrl == null or not is_instance_valid(trigger_ctrl):
		return overlaps
	if _is_fudge_in_container(trigger_ctrl):
		return overlaps
	if _is_fudge_carried(trigger_ctrl):
		return overlaps
	if trigger_ctrl.get_parent() != spawn_layer:
		return overlaps

	var trigger_rect := trigger_ctrl.get_global_rect()
	for o in _feeding_occupants:
		if o == null or not is_instance_valid(o):
			continue
		if _is_fudge_in_container(o):
			continue
		if _is_fudge_carried(o):
			continue
		if o == trigger_ctrl:
			continue
		if o.get_parent() != spawn_layer:
			continue
		if trigger_rect.intersects(o.get_global_rect()):
			overlaps.append(o)
	return overlaps

func _all_landed_blockers_except(except_ctrl: Control) -> Array[Control]:
	# Returns every landed (SpawnLayer) occupant except `except_ctrl`.
	# Used for bounce target validation so we don't pick a "valid" spot that overlaps some
	# other nearby occupant that wasn't part of the initial overlap set.
	var blockers: Array[Control] = []
	for o in _feeding_occupants:
		if o == null or not is_instance_valid(o):
			continue
		if _is_fudge_in_container(o):
			continue
		if _is_fudge_carried(o):
			continue
		if o == except_ctrl:
			continue
		if o.get_parent() != spawn_layer:
			continue
		blockers.append(o)
	return blockers

func _on_feeding_object_placed(ctrl: Control, _reason: String = "") -> void:
	# Placement event entry-point for passive objects.
	# Called when a passive object:
	# - spawns into SpawnLayer
	# - re-enters SpawnLayer (end of tween-back / end of bounce)
	# - completes a discrete move/placement while landed
	#
	# Policy:
	# - If ctrl is active, never bounce.
	# - If ctrl is in motion, ignore (prevents re-entrant bounce while mid-tween).
	# - If overlaps exist, attempt bounce search (40/80/200/400; 12 tries each; 0px clearance buffer).
	# - If no valid target found, allow the overlap.
	if ctrl == null or not is_instance_valid(ctrl):
		return
	if _is_fudge_in_container(ctrl):
		return
	if _is_fudge_carried(ctrl):
		return
	if _is_feeding_active(ctrl):
		return
	if _feeding_in_motion.has(ctrl) and bool(_feeding_in_motion[ctrl]) == true:
		return
	if ctrl.get_parent() != spawn_layer:
		return

	# Bounce-chain policy:
	# - New placement chains reset depth.
	# - Bounce landings continue the current chain.
	# - After 3 consecutive bounces, accept overlap and stop bouncing.
	match _reason:
		"crumb_spawn", "drag_release_inside", "drag_release", "tween_landed", "carry_release_inside":
			_reset_bounce_chain_depth(ctrl)
		"bounce_landed":
			pass
		_:
			_reset_bounce_chain_depth(ctrl)

	# Update overlap state and see if THIS ctrl overlaps anything right now.
	var overlaps := _check_feeding_overlaps(ctrl)
	if overlaps.is_empty():
		_set_bone_slave_resource_collectible_in_motion(ctrl, false)
		_request_minion_rat_overwatch_refresh()
		_request_bone_slave_assignment_refresh()
		return

	# IMPORTANT: target search must avoid ALL landed occupants, not just the ones
	# currently overlapping ctrl, otherwise we can bounce into a different occupant.
	var all_blockers := _all_landed_blockers_except(ctrl)

	var target_v: Variant = _find_bounce_target_global_pos(ctrl, all_blockers)
	if target_v == null:
		_set_bone_slave_resource_collectible_in_motion(ctrl, false)
		_request_minion_rat_overwatch_refresh()
		_request_bone_slave_assignment_refresh()
		return
	if _get_bounce_chain_depth(ctrl) >= 3:
		_set_bone_slave_resource_collectible_in_motion(ctrl, false)
		_request_minion_rat_overwatch_refresh()
		_request_bone_slave_assignment_refresh()
		return

	_increment_bounce_chain_depth(ctrl)

	# Bounce move: do not perform any special timer reset; just land normally.
	await _tween_move_passive_feeding_object_to(
		ctrl,
		target_v,
		GameState.get_resource_drop_drift_seconds(),
		true,
		"bounce_landed"
	)
	_request_minion_rat_overwatch_refresh()
	_request_bone_slave_assignment_refresh()

func _expanded_rect(r: Rect2, pad: float) -> Rect2:
	# Expands rect outwards by pad pixels on all sides.
	return Rect2(r.position - Vector2(pad, pad), r.size + Vector2(pad * 2.0, pad * 2.0))

func _candidate_ok_against_blockers(
		candidate_global_pos: Vector2,
		candidate_size: Vector2,
		blockers: Array[Control],
		buffer_px: float = PASSIVE_AVOIDANCE_CLEARANCE_BUFFER_PX
	) -> bool:
	# Uniform passive-object avoidance gate. Default clearance is 0px for all
	# current and future passive avoidance tweening: objects may touch edges, but
	# their rects may not overlap unless no valid landing can be found.
	var candidate := Rect2(candidate_global_pos, candidate_size)
	for b in blockers:
		if b == null or not is_instance_valid(b):
			continue
		# Only treat landed blockers as blockers; ignore anything not in SpawnLayer.
		if b.get_parent() != spawn_layer:
			continue
		var br := b.get_global_rect()
		if candidate.intersects(_expanded_rect(br, buffer_px)):
			return false
	for reserved_rect in _landing_reservations.values():
		if reserved_rect is Rect2 and candidate.intersects(_expanded_rect(reserved_rect, buffer_px)):
			return false
	return true

func _find_bounce_target_global_pos(
		ctrl: Control,
		blockers: Array[Control],
		origin_override: Variant = null
	) -> Variant:
	# Returns a Vector2 global_position if found, else null (meaning "allow overlap").
	#
	# Search spec:
	# - radii: 40 / 80 / 200 / 400 px
	# - 12 attempts per radius; choose the valid result nearest the original target
	# - must be fully contained in the current passive-object bounds
	# - uses the uniform 0px passive clearance buffer (touching allowed, overlap rejected)
	if ctrl == null or not is_instance_valid(ctrl):
		return null

	# Use the actual on-screen rect size (more reliable than ctrl.size if scaling/anchors change).
	var base_rect := ctrl.get_global_rect()
	var candidate_size := base_rect.size
	var origin := ctrl.global_position
	if origin_override != null:
		origin = origin_override

	var radii := [40.0, 80.0, 200.0, 400.0]
	var attempts_per_radius := 12

	for r in radii:
		var best_valid_candidate: Variant = null
		var best_valid_distance: float = INF
		for _i in range(attempts_per_radius):
			# Random point within a circle (uniform-ish enough for our needs).
			var ang := _rng.randf_range(0.0, TAU)
			var dist := _rng.randf_range(0.0, r)
			var raw := origin + Vector2(cos(ang), sin(ang)) * dist

			# Clamp to a fully valid (fully contained) feeding-area position.
			var clamped := raw
			if feeding_guides != null and is_instance_valid(feeding_guides) and feeding_guides.has_method("nearest_valid_pos_for_control"):
				clamped = feeding_guides.call("nearest_valid_pos_for_control", ctrl, raw)

			if _candidate_ok_against_blockers(clamped, candidate_size, blockers):
				var candidate_distance: float = clamped.distance_to(origin)
				if candidate_distance < best_valid_distance:
					best_valid_distance = candidate_distance
					best_valid_candidate = clamped
		if best_valid_candidate != null:
			return best_valid_candidate

	return null

func _compute_landed_overlap_pairs() -> Array[Vector2i]:
	# Only consider "landed" occupants (those currently in SpawnLayer).
	# This automatically excludes anything temporarily reparented to DragLayer during drag.
	#
	# Implementation detail:
	# We compute global Rect2 bounds via Control.get_global_rect() and use Rect2.intersects().
	# This matches the UI-space geometry that the player actually sees (no physics nodes needed).
	var landed_indices: Array[int] = []
	var rects: Array[Rect2] = []

	for i in range(_feeding_occupants.size() - 1, -1, -1):
		var o := _feeding_occupants[i]
		if o == null or not is_instance_valid(o):
			_feeding_occupants.remove_at(i)

	for i in range(_feeding_occupants.size()):
		var o := _feeding_occupants[i]
		if o == null or not is_instance_valid(o):
			continue
		if _is_fudge_in_container(o):
			continue
		if o.get_parent() != spawn_layer:
			continue
		landed_indices.append(i)
		rects.append(o.get_global_rect())

	var pairs: Array[Vector2i] = []
	for a in range(landed_indices.size()):
		for b in range(a + 1, landed_indices.size()):
			if rects[a].intersects(rects[b]):
				pairs.append(Vector2i(landed_indices[a], landed_indices[b]))

	# Stable ordering so the readout doesn’t flicker.
	pairs.sort_custom(func(p: Vector2i, q: Vector2i) -> bool:
		return (p.x < q.x) or (p.x == q.x and p.y < q.y)
	)
	return pairs

func _pairs_to_string(pairs: Array[Vector2i]) -> String:
	var parts: Array[String] = []
	for p in pairs:
		parts.append("%d-%d" % [p.x, p.y])
	return ", ".join(parts)

func _get_feeding_occupant_rects_global(except_ctrl: Control = null) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for c in _feeding_occupants:
		if c == null or not is_instance_valid(c):
			continue
		if except_ctrl != null and c == except_ctrl:
			continue
		rects.append(c.get_global_rect())
	# Include active reservations (so targets are "claimed" during tweens)
	for k in _landing_reservations.keys():
		rects.append(_landing_reservations[k])
	return rects

# --- Landing reservations ---
func _reserve_landing_rect_for(ctrl: Control, landing_top_left_global: Vector2) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	var rid := ctrl.get_instance_id()
	_landing_reservations[rid] = Rect2(landing_top_left_global, _get_collectible_control_size(ctrl))

func _release_reservation_for(ctrl: Control) -> void:
	if ctrl == null:
		return
	var rid := ctrl.get_instance_id()
	if _landing_reservations.has(rid):
		_landing_reservations.erase(rid)

func _nearest_valid_top_left_for_size_global(candidate_size: Vector2, desired_top_left: Vector2) -> Vector2:
	# Legacy generic "fit this top-left rect fully inside the old loose-object
	# bounds" helper. Resource Area drops now use their own explicit bounds.
	# This is like nearest_valid_pos_for_control, but works for synthetic group
	# bounds that are wider than a single collectible.
	if feeding_guides == null or not is_instance_valid(feeding_guides):
		return desired_top_left
	if not feeding_guides.has_method("get_feeding_rects_global"):
		return desired_top_left

	var best_target: Vector2 = desired_top_left
	var best_dist: float = INF
	var rects: Array = feeding_guides.call("get_feeding_rects_global")

	for rect_any in rects:
		if not (rect_any is Rect2):
			continue
		var rect: Rect2 = rect_any
		var allowed_width: float = rect.size.x - candidate_size.x
		var allowed_height: float = rect.size.y - candidate_size.y
		if allowed_width < 0.0 or allowed_height < 0.0:
			continue

		var candidate := Vector2(
			clampf(desired_top_left.x, rect.position.x, rect.position.x + allowed_width),
			clampf(desired_top_left.y, rect.position.y, rect.position.y + allowed_height)
		)
		var dist: float = candidate.distance_to(desired_top_left)
		if dist < best_dist:
			best_dist = dist
			best_target = candidate

	return best_target

func _nearest_valid_group_row_top_left_above_actor_x(group_size: Vector2, desired_top_left: Vector2) -> Vector2:
	# Legacy grouped-drop placement:
	# - keep the row centered above the actor on the x axis if possible
	# - solve using the nearest y position that fully fits in the old bounds
	# - only fall back to a more general nearest-valid solve if that x cannot fit
	if feeding_guides == null or not is_instance_valid(feeding_guides):
		return desired_top_left
	if not feeding_guides.has_method("get_feeding_rects_global"):
		return desired_top_left

	var best_target: Vector2 = desired_top_left
	var best_y_delta: float = INF
	var rects: Array = feeding_guides.call("get_feeding_rects_global")

	for rect_any in rects:
		if not (rect_any is Rect2):
			continue
		var rect: Rect2 = rect_any
		var allowed_width: float = rect.size.x - group_size.x
		var allowed_height: float = rect.size.y - group_size.y
		if allowed_width < 0.0 or allowed_height < 0.0:
			continue

		var min_x: float = rect.position.x
		var max_x: float = rect.position.x + allowed_width
		if desired_top_left.x < min_x or desired_top_left.x > max_x:
			continue

		var candidate_y: float = clampf(
			desired_top_left.y,
			rect.position.y,
			rect.position.y + allowed_height
		)
		var y_delta: float = absf(candidate_y - desired_top_left.y)
		if y_delta < best_y_delta:
			best_y_delta = y_delta
			best_target = Vector2(desired_top_left.x, candidate_y)

	if best_y_delta < INF:
		return best_target

	return _nearest_valid_top_left_for_size_global(group_size, desired_top_left)

func _find_bounce_target_global_pos_for_size(
	candidate_size: Vector2,
	blockers: Array[Control],
	origin_override: Vector2
) -> Variant:
	# Same general nearby-placement search as the existing passive-object bounce
	# target finder, but for synthetic group bounds instead of a single control.
	var origin: Vector2 = origin_override
	var radii := [40.0, 80.0, 200.0, 400.0]
	var attempts_per_radius := 12

	for r in radii:
		var best_valid_candidate: Variant = null
		var best_valid_distance: float = INF
		for _i in range(attempts_per_radius):
			var ang: float = _rng.randf_range(0.0, TAU)
			var dist: float = _rng.randf_range(0.0, r)
			var raw: Vector2 = origin + Vector2(cos(ang), sin(ang)) * dist
			var clamped: Vector2 = _nearest_valid_top_left_for_size_global(candidate_size, raw)
			if _candidate_ok_against_blockers(clamped, candidate_size, blockers):
				var candidate_distance: float = clamped.distance_to(origin)
				if candidate_distance < best_valid_distance:
					best_valid_distance = candidate_distance
					best_valid_candidate = clamped
		if best_valid_candidate != null:
			return best_valid_candidate

	return null

func _tween_move_passive_feeding_group_to(
	controls: Array[Control],
	target_positions: Array[Vector2],
	duration_sec: float,
	ensure_spawn_layer_on_finish: bool
) -> void:
	# Tweens a passive collectible group as one unit:
	# - all members travel together
	# - all members finish together
	# - we do NOT run per-item placement bounce on finish, because the final
	#   row landing was already chosen as a group
	if controls.is_empty():
		return
	if controls.size() != target_positions.size():
		return

	var old_filters: Dictionary = {}
	for i in range(controls.size()):
		var ctrl: Control = controls[i]
		if ctrl == null or not is_instance_valid(ctrl):
			continue
		if _feeding_in_motion.has(ctrl) and bool(_feeding_in_motion[ctrl]) == true:
			continue

		_feeding_in_motion[ctrl] = true
		_set_bone_slave_resource_collectible_in_motion(ctrl, true)
		old_filters[ctrl] = ctrl.mouse_filter
		ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_unregister_feeding_occupant(ctrl)
		_reserve_landing_rect_for(ctrl, target_positions[i])

	var tw := create_tween()
	for i in range(controls.size()):
		var ctrl: Control = controls[i]
		if ctrl == null or not is_instance_valid(ctrl):
			continue
		tw.parallel().tween_property(ctrl, "global_position", target_positions[i], duration_sec)\
			.set_trans(Tween.TRANS_SINE)\
			.set_ease(Tween.EASE_OUT)

	tw.finished.connect(func():
		for ctrl in controls:
			if ctrl == null or not is_instance_valid(ctrl):
				continue
			if old_filters.has(ctrl):
				ctrl.mouse_filter = old_filters[ctrl] as Control.MouseFilter
			if ensure_spawn_layer_on_finish and spawn_layer != null and is_instance_valid(spawn_layer):
				_reparent_keep_global(ctrl, spawn_layer)
			_register_feeding_occupant(ctrl)
			_release_reservation_for(ctrl)
			_feeding_in_motion.erase(ctrl)
			_set_bone_slave_resource_collectible_in_motion(ctrl, false)
		_check_feeding_overlaps()
		# Grouped collectibles were in motion when first spawned, so the earlier
		# spawn-time refresh sees them as ineligible. Refresh again now that they
		# have actually landed and can be claimed.
		_request_minion_rat_overwatch_refresh()
		_request_bone_slave_assignment_refresh()
	)

func _on_creature_prey_fed(prey_type_id: String, feed_origin_global: Vector2, growth_steps_completed: int) -> void:
	# Roll the whole feeding payout first so all resource types share one burst
	# center and one proposal list for overlap-aware initial landing spots.
	var drop_entries: Array[Dictionary] = []
	var max_collectible_size := Vector2.ZERO

	for resource_key in GameState.get_prey_resource_drop_keys(prey_type_id):
		var min_drop: int = GameState.get_prey_resource_drop_min(prey_type_id, resource_key)
		var max_drop: int = GameState.get_prey_resource_drop_max(prey_type_id, resource_key)
		if max_drop <= 0:
			continue
		var count: int = _rng.randi_range(min_drop, max_drop)
		if count <= 0:
			continue
		var collectible_size: Vector2 = _get_collectible_size_for_resource_variant(
			resource_key,
			GameState.RESOURCE_VARIANT_BASE
		)
		max_collectible_size = Vector2(
			maxf(max_collectible_size.x, collectible_size.x),
			maxf(max_collectible_size.y, collectible_size.y)
		)
		drop_entries.append({
			"resource_key": resource_key,
			"count": count,
		})

	if drop_entries.is_empty():
		return

	var landing_rect := _get_creature_resource_landing_rect(growth_steps_completed)
	var batch_center := _pick_creature_resource_batch_center(landing_rect, max_collectible_size)
	var proposed_landing_rects: Array[Rect2] = _get_feeding_occupant_rects_global()
	for entry in drop_entries:
		_spawn_creature_resource_collectibles(
			String(entry.get("resource_key", "")),
			int(entry.get("count", 0)),
			feed_origin_global,
			landing_rect,
			batch_center,
			proposed_landing_rects
		)

func _spawn_creature_resource_collectibles(
	resource_key: String,
	count: int,
	feed_origin_global: Vector2,
	landing_rect: Rect2,
	batch_center: Vector2,
	proposed_landing_rects: Array[Rect2]
) -> void:
	# Creature-fed prey eject loose resources from the creature center into the
	# resource area, reusing the shared collectible pickup and passive placement.
	if count <= 0:
		return
	if _resource_drop_director == null:
		push_error("Main: resource drop director is not initialized.")
		return
	if _get_collectible_scene_for_resource_variant(resource_key, GameState.RESOURCE_VARIANT_BASE) == null:
		push_error("Main: no collectible scene is registered for creature resource '%s'." % resource_key)
		return

	for _i in range(count):
		var collectible_ctrl: Control = _resource_drop_director.instantiate_collectible(resource_key, GameState.RESOURCE_VARIANT_BASE)
		if collectible_ctrl == null:
			continue

		spawn_layer.add_child(collectible_ctrl)
		_active_collectibles += 1
		collectible_ctrl.tree_exited.connect(_on_collectible_tree_exited)
		_register_bone_slave_resource_collectible(collectible_ctrl)

		var collectible_size := _get_collectible_control_size(collectible_ctrl)
		collectible_ctrl.global_position = feed_origin_global - collectible_size * 0.5
		var target_pos := _pick_creature_resource_batch_landing_top_left(
			landing_rect,
			collectible_size,
			batch_center,
			proposed_landing_rects
		)
		proposed_landing_rects.append(Rect2(target_pos, collectible_size))
		_tween_move_passive_feeding_object_to(
			collectible_ctrl,
			target_pos,
			GameState.get_resource_drop_drift_seconds(),
			true,
			"creature_resource_drop"
		)

	_request_minion_rat_overwatch_refresh()

func _get_creature_resource_landing_rect(growth_steps_completed: int) -> Rect2:
	var resource_rect := _get_resource_area_rect()
	if growth_steps_completed <= 5:
		return Rect2(
			resource_rect.position + Vector2(resource_rect.size.x * 0.5, 0.0),
			Vector2(resource_rect.size.x * 0.5, resource_rect.size.y)
		)
	if growth_steps_completed <= 7:
		return Rect2(
			resource_rect.position + Vector2(resource_rect.size.x / 3.0, 0.0),
			Vector2(resource_rect.size.x * (2.0 / 3.0), resource_rect.size.y)
		)
	return resource_rect

func _get_resource_area_rect() -> Rect2:
	if prey_director != null and is_instance_valid(prey_director) and prey_director.has_method("get_resource_area_rect"):
		var resource_rect: Variant = prey_director.call("get_resource_area_rect")
		if resource_rect is Rect2:
			return resource_rect
	var canvas_rect: Rect2 = spawn_layer.get_global_rect()
	return Rect2(
		canvas_rect.position + Vector2(canvas_rect.size.x * 0.30, canvas_rect.size.y * 0.52),
		Vector2(canvas_rect.size.x * 0.40, canvas_rect.size.y * 0.16)
	)

func _pick_creature_resource_batch_center(landing_rect: Rect2, max_collectible_size: Vector2) -> Vector2:
	# Picks one shared legal center for a creature-fed resource burst so each
	# collectible starts clustered before the normal passive bounce resolves overlap.
	var min_center := landing_rect.position + max_collectible_size * 0.5
	var max_center := landing_rect.position + landing_rect.size - max_collectible_size * 0.5
	return Vector2(
		_rng.randf_range(min_center.x, maxf(min_center.x, max_center.x)),
		_rng.randf_range(min_center.y, maxf(min_center.y, max_center.y))
	)

func _pick_random_top_left_inside_resource_batch_radius(
	landing_rect: Rect2,
	collectible_size: Vector2,
	batch_center: Vector2,
	radius: float
) -> Vector2:
	# Samples and clamps one initial target inside the supplied batch radius.
	# Overlap policy stays separate so callers can compare multiple proposals.
	var offset := Vector2.ZERO
	if radius > 0.0:
		var angle: float = _rng.randf_range(0.0, TAU)
		var distance: float = _rng.randf_range(0.0, radius)
		offset = Vector2(cos(angle), sin(angle)) * distance
	var desired_center := batch_center + offset
	var min_center := landing_rect.position + collectible_size * 0.5
	var max_center := landing_rect.position + landing_rect.size - collectible_size * 0.5
	var clamped_center := Vector2(
		clampf(desired_center.x, min_center.x, maxf(min_center.x, max_center.x)),
		clampf(desired_center.y, min_center.y, maxf(min_center.y, max_center.y))
	)
	return clamped_center - collectible_size * 0.5

func _pick_creature_resource_batch_landing_top_left(
	landing_rect: Rect2,
	collectible_size: Vector2,
	batch_center: Vector2,
	proposed_landing_rects: Array[Rect2]
) -> Vector2:
	# Tries the base radius first, then the expanded radius. If all proposals
	# overlap, return the least-overlapping candidate for normal bounce cleanup.
	var attempts_per_radius := 24
	var radii := [
		GameState.get_resource_drop_batch_radius_px(),
		GameState.get_resource_drop_batch_expanded_radius_px(),
	]
	var best_candidate := batch_center - collectible_size * 0.5
	var best_overlap_count := INF
	var best_distance_to_center := INF

	for radius in radii:
		for _i in range(attempts_per_radius):
			var candidate := _pick_random_top_left_inside_resource_batch_radius(
				landing_rect,
				collectible_size,
				batch_center,
				float(radius)
			)
			var overlap_count := _count_rect_overlaps(candidate, collectible_size, proposed_landing_rects)
			if overlap_count <= 0:
				return candidate
			var distance_to_center := (candidate + collectible_size * 0.5).distance_to(batch_center)
			var is_better_candidate := float(overlap_count) < best_overlap_count
			if not is_better_candidate and float(overlap_count) == best_overlap_count:
				is_better_candidate = distance_to_center < best_distance_to_center
			if is_better_candidate:
				best_candidate = candidate
				best_overlap_count = float(overlap_count)
				best_distance_to_center = distance_to_center

	return best_candidate

func _candidate_ok_against_rects(
	candidate_global_pos: Vector2,
	candidate_size: Vector2,
	blocker_rects: Array[Rect2],
	buffer_px: float = PASSIVE_AVOIDANCE_CLEARANCE_BUFFER_PX
) -> bool:
	# Mirrors the shared passive rect-intersection policy for placement proposals.
	return _count_rect_overlaps(candidate_global_pos, candidate_size, blocker_rects, buffer_px) <= 0

func _count_rect_overlaps(
	candidate_global_pos: Vector2,
	candidate_size: Vector2,
	blocker_rects: Array[Rect2],
	buffer_px: float = PASSIVE_AVOIDANCE_CLEARANCE_BUFFER_PX
) -> int:
	# Counts proposed placement collisions without moving or reserving anything.
	var candidate := Rect2(candidate_global_pos, candidate_size)
	var overlaps := 0
	for blocker_rect in blocker_rects:
		if candidate.intersects(_expanded_rect(blocker_rect, buffer_px)):
			overlaps += 1
	return overlaps

func _get_collectible_size_for_resource_variant(resource_key: String, resource_variant_id: String) -> Vector2:
	if _resource_drop_director == null:
		return Vector2(18.0, 18.0)
	return _resource_drop_director.get_collectible_size(resource_key, resource_variant_id)

func _get_collectible_control_size(collectible_ctrl: Control) -> Vector2:
	var collectible_size := Vector2(18.0, 18.0)
	if collectible_ctrl.size != Vector2.ZERO:
		collectible_size = collectible_ctrl.size
	elif collectible_ctrl.custom_minimum_size != Vector2.ZERO:
		collectible_size = collectible_ctrl.custom_minimum_size
	return collectible_size

func _on_collectible_tree_exited() -> void:
	_active_collectibles = maxi(0, _active_collectibles - 1)
	_check_feeding_overlaps()
	_request_minion_rat_overwatch_refresh()
	_request_bone_slave_assignment_refresh()
