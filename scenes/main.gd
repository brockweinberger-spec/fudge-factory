extends Control

static var DEBUG_READOUT_ENABLED: bool = OS.is_debug_build()

const UpgradeDefsData = preload("res://scripts/upgrades/upgrade_defs.gd")
const UpgradeRegistryData = preload("res://scripts/upgrades/upgrade_registry.gd")
const UpgradeServiceData = preload("res://scripts/upgrades/upgrade_service.gd")
const UIStandardHoverBounceData = preload("res://scripts/ui/ui_standard_hover_bounce.gd")
const UIStandardIncreasePulseData = preload("res://scripts/ui/ui_standard_increase_pulse.gd")
const UIStandardJiggleData = preload("res://scripts/ui/ui_standard_jiggle.gd")

# Scene we will instance for each door (Door.tscn)
@export var door_scene: PackedScene
@export var fudge_scene: PackedScene
@export var super_fudge_scene: PackedScene
@export var mega_fudge_scene: PackedScene
@export var cheese_crumb_scene: PackedScene
@export var shiny_object_scene: PackedScene
@export var super_shiny_object_scene: PackedScene
@export var mega_shiny_object_scene: PackedScene
@export var nut_scene: PackedScene
@export var super_nut_scene: PackedScene
@export var mega_nut_scene: PackedScene
@export var bone_scene: PackedScene
@export var super_bone_scene: PackedScene
@export var mega_bone_scene: PackedScene
@export var cat_nip_scene: PackedScene
@export var super_cat_nip_scene: PackedScene
@export var mega_cat_nip_scene: PackedScene
@export var stink_gland_scene: PackedScene
@export var super_stink_gland_scene: PackedScene
@export var mega_stink_gland_scene: PackedScene
@export var resource_row_scene: PackedScene
@export var wild_rat_scene: PackedScene
@export var minion_rat_scene: PackedScene
@export var trash_panda_scene: PackedScene
@export var squirrel_scene: PackedScene
@export var mutt_scene: PackedScene
@export var cat_scene: PackedScene
@export var skunk_scene: PackedScene

# Emitted when the set of overlaps between *landed* Feeding Area occupants changes.
# - pairs: indices into _feeding_occupants (Vector2i(a, b) where a < b)
# - occupants: the current occupants array so listeners can map indices -> instances
# NOTE: indices are only stable for a given moment (they can shift if occupants are removed).
signal feeding_overlap_changed(pairs: Array[Vector2i], occupants: Array[Control])

@onready var readout: Label = get_node_or_null("%Readout") as Label
@onready var test_button: Button = get_node_or_null("%TestButton") as Button
@onready var upgrades_button: Button = get_node_or_null("%UpgradesButton") as Button
@onready var chum_button: Button = get_node_or_null("%ChumButton") as Button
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
@onready var door_row: HBoxContainer = %DoorRow
@onready var spawn_layer: Control = %SpawnLayer
@onready var animal_layer: Control = %AnimalLayer
@onready var carry_layer: Control = %CarryLayer
@onready var drag_layer: Control = %DragLayer
@onready var feeding_guides = %FeedingGuides
@onready var active_container: ContainerController = %ActiveContainer as ContainerController

@onready var phone_placeholder: Control = get_node("UILayout/SafeMargin/LayoutCanvas/GroupA/PhonePlaceholder")
@onready var meters_stack: Control = get_node("UILayout/SafeMargin/LayoutCanvas/GroupA/MetersStack")
@onready var resources_placeholder: Control = get_node("UILayout/SafeMargin/LayoutCanvas/GroupC/ResourcesPlaceholder")
@onready var resources_chart: Control = %ResourcesChart
@onready var resources_list: VBoxContainer = resources_chart.get_node("ResourcesMargin/ResourcesVBox/List") as VBoxContainer
@onready var cash_panel: Control = get_node("UILayout/SafeMargin/LayoutCanvas/GroupC/CashUpgradesStack/CashPlaceholder")
@onready var cash_label: Label = get_node("UILayout/SafeMargin/LayoutCanvas/GroupC/CashUpgradesStack/CashPlaceholder/Label")
@onready var pathogen_bar_root: Control = get_node("UILayout/SafeMargin/LayoutCanvas/GroupA/MetersStack/PathogenPlaceholder")
@onready var pathogen_bar_frame: ColorRect = get_node("UILayout/SafeMargin/LayoutCanvas/GroupA/MetersStack/PathogenPlaceholder/PathogenBarFrame")
@onready var pathogen_bar_fill: ColorRect = get_node("UILayout/SafeMargin/LayoutCanvas/GroupA/MetersStack/PathogenPlaceholder/PathogenBarFill")
@onready var pathogen_label: Label = get_node("UILayout/SafeMargin/LayoutCanvas/GroupA/MetersStack/PathogenPlaceholder/Label")
# Satiety bar node references -- mirrors the pathogen bar structure.
# The root Control receives clicks so the player can claim tier rewards.
@onready var satiety_bar_root: Control = get_node("UILayout/SafeMargin/LayoutCanvas/GroupA/MetersStack/SatietyPlaceholder")
@onready var satiety_bar_frame: ColorRect = get_node("UILayout/SafeMargin/LayoutCanvas/GroupA/MetersStack/SatietyPlaceholder/SatietyBarFrame")
@onready var satiety_bar_fill: ColorRect = get_node("UILayout/SafeMargin/LayoutCanvas/GroupA/MetersStack/SatietyPlaceholder/SatietyBarFill")
@onready var satiety_label: Label = get_node("UILayout/SafeMargin/LayoutCanvas/GroupA/MetersStack/SatietyPlaceholder/Label")

# Keep references so we can locate a door by its id for spawning.
var _doors: Array[Control] = []
var _last_effective_knocks_per_fudge: int = -1
var _displayed_pathogen_fraction: float = 0.0
var _pathogen_fill_tween: Tween = null
var _pathogen_tooltip_popup: Control = null
# Satiety bar animation state -- same pattern as the pathogen bar.
var _displayed_satiety_fraction: float = 0.0
var _satiety_fill_tween: Tween = null
# Floating tooltip popup shown while the satiety bar is hovered. Created on
# mouse enter, repositioned on mouse motion, destroyed on mouse exit. Kept
# null while hidden so visibility checks are simple `!= null` tests.
var _satiety_tooltip_popup: Control = null
var _chum_tooltip_popup: Control = null
var _resource_tooltip_popup: Control = null
var _resource_tooltip_resource_key: String = ""
var _resource_tooltip_target_kind: String = ""

# Jiggle breadcrumb state. Each _has_jiggled_* flag is a one-shot latch that
# flips the first time its UI element transitions from hidden to visible so
# the reveal-jiggle only fires once per session. _last_pathogen_band_index
# remembers the band the pathogen meter was in after the previous change so
# we can detect a fresh threshold crossing on the next pathogen_changed.
var _has_jiggled_pathogen_reveal: bool = false
var _has_jiggled_satiety_reveal: bool = false
var _has_jiggled_upgrades_reveal: bool = false
var _has_jiggled_chum_reveal: bool = false
var _has_jiggled_first_sell_button: bool = false
var _first_sell_jiggle_button: Control = null
var _first_sell_jiggle_resource_key: String = ""
var _last_pathogen_band_index: int = -1

const CRUMB_GAP_X: float = 6.0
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
const TRAD_ANIMAL_STATE_IDLE: int = 0
const TRAD_ANIMAL_STATE_ENTERING: int = 1
const TRAD_ANIMAL_STATE_WANDERING: int = 2
const TRAD_ANIMAL_STATE_PURSUING: int = 3
const TRAD_ANIMAL_STATE_EATING: int = 4
const TRAD_ANIMAL_STATE_EXITING: int = 5
const TRAD_ANIMAL_VARIANT_STANDARD: String = "standard"
const TRAD_ANIMAL_VARIANT_SUPER: String = "super"
const TRAD_ANIMAL_VARIANT_MEGA: String = "mega"
const WILD_RAT_STATE_IDLE: int = 0
const WILD_RAT_STATE_ENTERING: int = 1
const WILD_RAT_STATE_WANDERING: int = 2
const WILD_RAT_STATE_PURSUING: int = 3
const WILD_RAT_STATE_EATING: int = 4
const WILD_RAT_STATE_EXITING: int = 5
const TRAD_HOME_SIDE_LEFT: String = "left"
const TRAD_HOME_SIDE_RIGHT: String = "right"
const CONTAINER_FEED_SIDE_LEFT: String = "left"
const CONTAINER_FEED_SIDE_RIGHT: String = "right"
const ANIMAL_EDGE_OUTSIDE_PX: float = 24.0
const ANIMAL_ROUTE_REACHED_EPSILON: float = 1.0
const WILD_RAT_PURSUIT_REPATH_DISTANCE_PX: float = 1.0
const PATHOGEN_BAR_FRAME_COLOR: Color = Color(0.12, 0.10, 0.09, 0.85)
const PATHOGEN_BAR_FILL_COLOR: Color = Color(0.48, 0.20, 0.72, 1.0)
const PATHOGEN_BAR_TEXT_COLOR: Color = Color(1, 1, 1, 1)
const PATHOGEN_BAR_SIDE_PADDING: float = 2.0
const PATHOGEN_BAR_VERTICAL_PADDING: float = 2.0
const METERS_STACK_PHONE_VISIBLE_LEFT: float = 380.0
const METERS_STACK_LEFT_GUTTER: float = 0.0
const METERS_STACK_RIGHT_EDGE: float = 668.0
const BIG_METER_BAR_WIDTH_THRESHOLD: float = 334.0
# Satiety bar visual constants -- mirrors the pathogen bar shell.
# Fill color is green while a tier is filling, and switches to gold when
# the bar is either full-and-claimable or all tiers are complete.
const SATIETY_BAR_FRAME_COLOR: Color = Color(0.12, 0.10, 0.09, 0.85)
const SATIETY_BAR_FILL_COLOR: Color = Color(0.22, 0.65, 0.35, 1.0)
const SATIETY_BAR_FILL_FULL_COLOR: Color = Color(0.85, 0.75, 0.20, 1.0)
const SATIETY_BAR_TEXT_COLOR: Color = Color(1, 1, 1, 1)
const SATIETY_BAR_SIDE_PADDING: float = 2.0
const SATIETY_BAR_VERTICAL_PADDING: float = 2.0
const MODAL_OVERLAY_Z_INDEX: int = RenderingServer.CANVAS_ITEM_Z_MAX - 1
const RESOURCE_TOOLTIP_TARGET_LABEL := "label"
const RESOURCE_TOOLTIP_TARGET_SELL := "sell"
const RESOURCE_TOOLTIP_TARGET_FEED := "feed"
const RESOURCE_TOOLTIP_TARGET_AUTO_SELL := "auto_sell"
const RESOURCE_TOOLTIP_TARGET_AUTO_FEED := "auto_feed"
const RESOURCE_TOOLTIP_MIN_WIDTH: float = 144.0
const BAR_TOOLTIP_FIXED_WIDTH: float = 360.0
const BAR_TOOLTIP_BODY_WIDTH: float = BAR_TOOLTIP_FIXED_WIDTH - 20.0
# Disabled reminder-dismiss cooldown duration. Kept so the old click/hover
# cooldown paths can be re-enabled later without rediscovering the intended
# timing, but current tracking reminders do not use it.
const TRACKED_UPGRADE_JIGGLE_COOLDOWN_SECONDS: float = 90.0
const TRACKED_UPGRADE_BUTTON_JIGGLE_STOPPER: String = "tracked_upgrade_button"
const MINION_RAT_POPULATION_SYNC_INTERVAL_SECONDS: float = 1.0

# Wandering-only pause behavior:
# - 75% chance to pause when first entering wander mode
# - 25% chance to pause when selecting a subsequent wander target
# - pause duration range is 150-650 ms
const ANIMAL_WANDER_PAUSE_CHANCE_ON_ENTER: float = 0.85
const ANIMAL_WANDER_PAUSE_CHANCE_ON_RETARGET: float = 0.35
const ANIMAL_WANDER_PAUSE_MIN_SECONDS: float = 0.35
const ANIMAL_WANDER_PAUSE_MAX_SECONDS: float = 0.85

var _rng := RandomNumberGenerator.new()
var _active_collectibles: int = 0
var _contained_fudges: Array[Control] = []
var _carried_fudges: Array[Control] = []

# Auto-knocker real-time accumulator.
# Reset to zero whenever the target door is NOT currently in a "can receive
# knocks" state (producing, waiting for production start, or feeding-area
# fudge cap hit). This is what gives the user-spec cadence of
# "door-ready -> wait one full interval -> knock -> ... -> production ->
# (timer dormant) -> production done -> wait one full interval -> knock"
# rather than banking time during production and instant-firing on reopen.
var _auto_knocker_elapsed: float = 0.0
var _minion_rat_population_sync_elapsed_seconds: float = 0.0

# Wild-rat runtime registries.
# Main owns the world-level relationships so wild-rat behavior can stay
# orchestrated in one place instead of being scattered across fudge/rat scenes.
# - _wild_rats: all currently live wild-rat instances
# - _fudge_to_wild_rat / _wild_rat_to_fudge: one-to-one assignment ownership
# - _unattended_fudge_elapsed_seconds: sparse real-time timers for fudges that
#   are currently accumulating unattended time toward wild-rat spawning
var _wild_rats: Array[Control] = []
var _fudge_to_wild_rat: Dictionary = {}
var _wild_rat_to_fudge: Dictionary = {}
var _unattended_fudge_elapsed_seconds: Dictionary = {}
var _wild_rat_last_pursuit_target_pos: Dictionary = {}
# Remembers which side of the current assigned fudge a wild rat is committed to
# approaching, so the solver does not thrash between left/right every frame.
var _wild_rat_fudge_face_left: Dictionary = {}

# Minion-rat runtime registries.
# Main owns the world-level minion lifecycle and one-to-one fudge ownership here
# on purpose, just like it does for wild rats.
#
# Important boundary:
# - shared animal movement is genericized below (entry / wander / exit / routed movement)
# - fudge interaction remains species-parallel on purpose
#   (wild rats vs minion rats), because future animals are expected to interact
#   with fudge differently rather than reusing this exact claim/carry pipeline
# - loose resource-pickup ownership is also world-owned here so assignment,
#   cleanup, and future multi-animal arbitration stay centralized rather than
#   being split across individual collectible scenes
# - subtype identity is world-owned so population rebalance, movement size,
#   transport permissions, and debug display can all branch from one registry
var _minion_rats: Array[Control] = []
var _fudge_to_minion_rat: Dictionary = {}
var _minion_rat_to_fudge: Dictionary = {}
var _resource_to_minion_rat: Dictionary = {}
var _minion_rat_to_resource: Dictionary = {}
var _minion_rat_job: Dictionary = {}
var _minion_rat_last_pursuit_target_pos: Dictionary = {}
# Same stabilization as wild rats, but for minion fudge jobs.
var _minion_rat_fudge_face_left: Dictionary = {}
var _minion_rat_subtype_id: Dictionary = {}
var _minion_rat_overwatch_refresh_requested: bool = true
# Resource-cleanup mode keeps a minion committed to a local pickup pocket for a
# short real-time sweep so nearby drops are cleaned before job priority resets.
var _minion_rat_resource_cleanup_center: Dictionary = {}
var _minion_rat_resource_cleanup_elapsed_seconds: Dictionary = {}

# Trad-animal runtime registries.
# Main owns the world-level passive-population bookkeeping here:
# - _trad_animals: all currently live trad-animal instances
# - _trad_animals_by_home_side: grouped live references by authored/current home side
#   IMPORTANT:
#   - legal HOME sides are left and right only
#   - center is NOT a legal home side
#   - animals may still wander into the center region temporarily, but that does
#     not make center their home side
#   - we keep a "center" bucket available defensively for now so future code can
#     inspect/clean unexpected values without hard-failing, but gameplay logic
#     should not author or rely on center as a home side
# - _fudge_to_trad_animal: per-fudge ownership (each fudge assigned to at most one trad animal)
# - _trad_animal_to_fudges: per-animal reservation queue (one trad animal may reserve many fudges)
# - _trad_animal_remaining_consumption_capacity: per-animal remaining "fudges left"
# - _trad_animal_species_id: per-animal authored species id string
# - _trad_animal_home_side: per-animal current home side (left/right only in intended gameplay)
# - _trad_animal_assigned_feed_side: per-animal currently assigned container feed side
# - _trad_animal_container_feed_slot: per-animal current reserved container-edge slot payload
# - _trad_animal_center_waypoints_remaining: per-animal remaining temporary center
#   wander targets before the animal returns to normal home-side wandering
# - _trad_animal_spawn_timer_active: single shared passive spawn-timer ownership flag
var _trad_animals: Array[Control] = []
var _trad_animals_by_home_side: Dictionary = {
	"left": [],
	"right": [],
	"center": [],
}
var _fudge_to_trad_animal: Dictionary = {}
var _trad_animal_to_fudges: Dictionary = {}
var _trad_animal_remaining_consumption_capacity: Dictionary = {}
var _trad_animal_species_id: Dictionary = {}
var _trad_animal_variant_id: Dictionary = {}
var _trad_animal_consumed_fudge_count: Dictionary = {}
var _trad_animal_home_side: Dictionary = {}
var _trad_animal_assigned_feed_side: Dictionary = {}
var _trad_animal_container_feed_slot: Dictionary = {}
var _trad_animal_center_waypoints_remaining: Dictionary = {}
var _trad_animal_spawn_timer_active: bool = false
var _trad_animal_spawn_timer_generation: int = 0
var _chum_v2_cooldown_remaining_seconds: float = 0.0
var _chum_v2_marked_trad_animal: Control = null
var _chum_v2_pending_forced_species_id: String = ""

# Feeding-area occupancy + landing reservations
#
# Motion guard:
# Some feeding objects can be tween-moved (for example drift-back or bounce).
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
# _feeding_occupants is the single source of truth for "things that exist in the Feeding Area"
# for spatial logic (overlaps, landing validation, etc.). 
#
# IMPORTANT GOTCHA (Godot Control reparent):
# Dragging moves a Control between SpawnLayer <-> DragLayer via remove_child/add_child.
# This is a *tree exit + re-enter* moment, so any cleanup connected to tree_exiting can
# accidentally unregister occupants during drag. Our drag flow should explicitly manage
# occupant membership: remove while dragging, re-add once landed back in SpawnLayer.
#
# Overlap policy:
# - We only consider *landed* occupants (parent == SpawnLayer).
# - Overlap checks are currently event-driven (spawn/despawn/drop).
# - When animals move constantly, we may add a broadphase (spatial hash/grid)
#   rather than doing a full O(n^2) pair check every frame.
#   but will do so only after analysing the runtime cost of full O(n^2) pair check
#   and finding it too great to bear on low-end systems. 
var _feeding_occupants: Array[Control] = []
# Rect2 reservations in GLOBAL coords held while an object is drifting to a landing spot.
# Keyed by instance_id so we can release cleanly.
var _landing_reservations: Dictionary = {} # int -> Rect2

var _last_overlap_pairs: Array[Vector2i] = []
var _overlap_line: String = "Feeding_Overlap = none"

var _collectible_scenes_by_resource: Dictionary = {}
var _resource_rows: Dictionary = {}
var _syncing_resource_auto: bool = false

# Shared resource-row hold-repeat runtime state.
# main.gd owns the live hold controller so ResourceRow can stay dumb and only
# emit lifecycle signals upward.
#
# Model:
# - ResourceRow emits hold start / stop for a specific resource + action button
# - main.gd tracks one active hold session at a time
# - _update_resource_hold_repeat_runtime(delta) advances the cadence and issues
#   1-unit sell/feed transactions through GameState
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
	_register_collectible_scenes()
	_sync_container_held_count()
	_ensure_standard_increase_pulse(cash_label)
	_ensure_standard_increase_pulse(satiety_label)
	_setup_top_left_meter_layout()
	
	# Dev-only test button:
	# - In debug builds, keep it visible for future dev utilities.
	# - In release builds, hide it and skip wiring entirely.
	# - Using get_node_or_null("%TestButton") above keeps this safe if the node is removed later.
	if test_button != null and is_instance_valid(test_button):
		if DEBUG_READOUT_ENABLED:
			test_button.visible = true
			if not test_button.pressed.is_connected(_on_test_button_pressed):
				test_button.pressed.connect(_on_test_button_pressed)
		else:
			test_button.visible = false
	
	# How many doors to start with
	var initial_door_count := 1

	# Make sure GameState has space for these doors
	GameState.ensure_door_count(initial_door_count)
	_last_effective_knocks_per_fudge = GameState.get_knocks_per_fudge()

	# Create and wire up each door
	for i in range(initial_door_count):
		var door := door_scene.instantiate() as Control
		_register_door(door, i)

	# Resources UI wiring 
	GameState.resource_unlocked.connect(_on_resource_unlocked)
	GameState.resource_amount_changed.connect(_on_resource_amount_changed)
	GameState.resource_auto_mode_changed.connect(_on_resource_auto_mode_changed)
	GameState.resource_wallet_capacity_changed.connect(_on_resource_wallet_capacity_changed)
	GameState.money_changed.connect(_on_money_changed)
	GameState.tracked_upgrade_changed.connect(_on_tracked_upgrade_changed)
	GameState.pathogen_changed.connect(_on_pathogen_changed)
	# Satiety wiring: satiety_changed fires on every point gained, while
	# satiety_tier_state_changed fires only at tier boundaries (target reached,
	# reward claimed, or all tiers complete). The bar's visual setup is done
	# below alongside the pathogen bar setup.
	GameState.satiety_changed.connect(_on_satiety_changed)
	GameState.satiety_tier_state_changed.connect(_on_satiety_tier_state_changed)
	GameState.minion_rat_cap_changed.connect(_on_minion_rat_cap_changed)
	GameState.minion_rat_population_config_changed.connect(_on_minion_rat_population_config_changed)
	GameState.trad_animal_cap_changed.connect(_on_trad_animal_cap_changed)
	GameState.chum_type_unlocked.connect(_on_chum_type_unlocked)
	GameState.active_chum_type_changed.connect(_on_active_chum_type_changed)

	_refresh_all_registered_resource_rows()
	_refresh_currency_and_satiety_ui()
	# Meter bar setup: pathogen and satiety follow the same setup-then-sync
	# pattern. _setup_* wires nodes/colors/signals once, _sync_* paints the
	# initial state from current GameState values.
	_setup_pathogen_bar()
	_sync_pathogen_label()
	_setup_satiety_bar()
	_sync_satiety_bar()
	_refresh_chum_button()
	_sync_unlock_gated_ui_visibility()

	_wire_modal_overlay_ui()
	call_deferred("_deferred_initial_minion_rat_population_sync")
	call_deferred("_deferred_initial_trad_animal_population_check")
	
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
	# Keeps the meter stack paired with the phone placeholder: when the phone is
	# hidden, the bars expand into that fixed slot without changing their right edge.
	if phone_placeholder == null or not is_instance_valid(phone_placeholder):
		return
	if not phone_placeholder.visibility_changed.is_connected(_sync_top_left_meter_layout):
		phone_placeholder.visibility_changed.connect(_sync_top_left_meter_layout)
	_sync_top_left_meter_layout()

func _sync_top_left_meter_layout() -> void:
	if phone_placeholder == null or not is_instance_valid(phone_placeholder):
		return
	if meters_stack == null or not is_instance_valid(meters_stack):
		return

	var left_edge := METERS_STACK_PHONE_VISIBLE_LEFT
	if not phone_placeholder.visible:
		left_edge = METERS_STACK_LEFT_GUTTER

	meters_stack.offset_left = left_edge
	meters_stack.offset_right = METERS_STACK_RIGHT_EDGE
	_layout_pathogen_bar()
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
	var has_pathogen := GameState.has_ever_gained_pathogen()
	var has_satiety := GameState.has_ever_gained_satiety()

	_set_ui_unlock_visible(cash_panel, has_cash)
	_set_ui_unlock_visible(upgrades_button, has_cash)
	_set_ui_unlock_visible(resources_placeholder, GameState.has_any_unlocked_resource())
	_set_ui_unlock_visible(pathogen_bar_root, has_pathogen)
	_set_ui_unlock_visible(satiety_bar_root, has_satiety)
	if GameState.has_any_unlocked_non_none_chum_type():
		_reveal_chum_button()
	else:
		_hide_chum_tooltip()
		_set_ui_unlock_visible(chum_button, false)

	# First-reveal breadcrumb jiggles. Each flag is latched on first fire so
	# the reveal animation only plays the first time its element becomes
	# visible in this session. Stoppers: pathogen uses mouse-over, satiety
	# uses mouse-over, upgrades uses click (see their respective handlers).
	if has_cash and not _has_jiggled_upgrades_reveal:
		_has_jiggled_upgrades_reveal = true
		_start_ui_jiggle(upgrades_button, "upgrades_click")
	if has_pathogen and not _has_jiggled_pathogen_reveal:
		_has_jiggled_pathogen_reveal = true
		_start_ui_jiggle(pathogen_bar_root, "pathogen_mouseover")
	if has_satiety and not _has_jiggled_satiety_reveal:
		_has_jiggled_satiety_reveal = true
		_start_ui_jiggle(satiety_bar_root, "satiety_reveal_mouseover")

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

	if chum_button != null and is_instance_valid(chum_button):
		if not chum_button.pressed.is_connected(_on_chum_button_pressed):
			chum_button.pressed.connect(_on_chum_button_pressed)
		if not chum_button.gui_input.is_connected(_on_chum_button_gui_input):
			chum_button.gui_input.connect(_on_chum_button_gui_input)
		if not chum_button.mouse_entered.is_connected(_on_chum_button_mouse_entered):
			chum_button.mouse_entered.connect(_on_chum_button_mouse_entered)
		if not chum_button.mouse_exited.is_connected(_on_chum_button_mouse_exited):
			chum_button.mouse_exited.connect(_on_chum_button_mouse_exited)
		_ensure_standard_hover_bounce(chum_button, GameState.HOVER_BOUNCE_TILT_PROFILE_DEFAULT)
		_ensure_standard_jiggle(chum_button, GameState.HOVER_BOUNCE_TILT_PROFILE_DEFAULT)
		_refresh_chum_button()
	else:
		push_warning("Chum button is missing; chum UI button was not wired.")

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
	# Pathogen and satiety use the gentler big-control animation profile only
	# when their actual laid-out width crosses the big meter threshold.
	if target_control != null and is_instance_valid(target_control):
		if target_control.size.x > BIG_METER_BAR_WIDTH_THRESHOLD:
			return GameState.HOVER_BOUNCE_TILT_PROFILE_BIG
	return GameState.HOVER_BOUNCE_TILT_PROFILE_DEFAULT

func _sync_meter_bar_animation_profiles() -> void:
	_sync_meter_bar_animation_profile(pathogen_bar_root)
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
	# Some gameplay/world visuals (for example carried fudge or contained fudge)
	# can end up with elevated z_index values and otherwise render above the
	# menus. Force modal overlays to a much higher draw priority so their dim
	# layer/panel always render above gameplay and container visuals.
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
	_hide_pathogen_tooltip()
	_hide_satiety_tooltip()
	_hide_chum_tooltip()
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
	_hide_pathogen_tooltip()
	_hide_satiety_tooltip()
	_hide_chum_tooltip()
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

func _refresh_chum_button() -> void:
	if chum_button == null or not is_instance_valid(chum_button):
		return

	chum_button.text = "CHUM: %s" % GameState.get_active_chum_button_display_name().to_upper()

func _reveal_chum_button() -> void:
	# Centralizes the Chum unlock reveal so debug triggers and the future upgrade
	# node both get the same one-shot breadcrumb jiggle behavior.
	if chum_button == null or not is_instance_valid(chum_button):
		return

	var was_visible := chum_button.visible
	chum_button.visible = true

	if not was_visible and not _has_jiggled_chum_reveal:
		_has_jiggled_chum_reveal = true
		_start_ui_jiggle(chum_button, "chum_click")

func _on_chum_button_pressed() -> void:
	# Clicking clears the Chum reveal breadcrumb and advances to the next
	# unlocked chum table in GameState's authored cycle order.
	_stop_ui_jiggle(chum_button, "chum_click")
	GameState.cycle_active_chum_type()
	_refresh_chum_button()

func _on_chum_button_gui_input(event: InputEvent) -> void:
	# Mouse motion keeps the Chum spawn-table tooltip pinned beside the cursor.
	if event is InputEventMouseMotion:
		_update_chum_tooltip_position()

func _on_chum_button_mouse_entered() -> void:
	_show_chum_tooltip()

func _on_chum_button_mouse_exited() -> void:
	_hide_chum_tooltip()

func _on_chum_type_unlocked(_chum_type_id: String) -> void:
	_refresh_chum_button()
	_sync_unlock_gated_ui_visibility()

func _on_active_chum_type_changed(_new_chum_type_id: String, _old_chum_type_id: String) -> void:
	_refresh_chum_button()
	_refresh_chum_tooltip_if_visible()
	_refresh_chum_v2_runtime_state()
	_try_apply_chum_v2_effect()

func _deferred_initial_minion_rat_population_sync() -> void:
	# Startup sync must wait until after _ready() has finished and Control
	# layout/guide geometry has had a frame to settle, otherwise animals can
	# spawn against stale top-left/default positions.
	await get_tree().process_frame
	_sync_minion_rat_population_to_cap()

func _deferred_initial_trad_animal_population_check() -> void:
	# Mirrors the minion-rat startup delay so passive trad-animal timer decisions
	# happen only after layout/guide geometry has had a frame to settle.
	await get_tree().process_frame
	_ensure_trad_animal_spawn_timer_running_if_needed()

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

func _on_trad_animal_cap_changed(_new_cap: int, _old_cap: int) -> void:
	# Runtime cap changes may open new trad-animal slots through upgrades. The
	# spawn-timer guard is inert if the current population is still at/above cap.
	_ensure_trad_animal_spawn_timer_running_if_needed()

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
	# 1) transport loose fudge if the active container still has reservable room
	# 2) otherwise collect the nearest eligible loose resource with wallet room
	# 3) otherwise eat the nearest eligible loose fudge
	# 4) otherwise wander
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

	var transport_candidate := _find_nearest_loose_fudge_for_minion_rat_transport_assignment(minion_rat_ctrl)
	if transport_candidate != null:
		_assign_fudge_to_minion_rat(transport_candidate, minion_rat_ctrl)
		_set_minion_rat_job(minion_rat_ctrl, MINION_JOB_TRANSPORT_FUDGE)
		_trace_typed_minion_rat(
			"assignment_selected",
			minion_rat_ctrl,
			{
				"reason": "transport",
				"target": transport_candidate,
				"target_fudge_type": _get_fudge_type_id(transport_candidate),
			}
		)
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

	var eat_candidate := _find_nearest_loose_fudge_for_minion_rat_eat_assignment(minion_rat_ctrl)
	if eat_candidate != null:
		_assign_fudge_to_minion_rat(eat_candidate, minion_rat_ctrl)
		_set_minion_rat_job(minion_rat_ctrl, MINION_JOB_EAT_FUDGE)
		_trace_typed_minion_rat(
			"assignment_selected",
			minion_rat_ctrl,
			{
				"reason": "eat",
				"target": eat_candidate,
				"target_fudge_type": _get_fudge_type_id(eat_candidate),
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

	var assigned_fudge := _get_assigned_fudge_for_minion_rat(minion_rat_ctrl)
	if assigned_fudge != null and not is_instance_valid(assigned_fudge):
		_clear_minion_rat_assignment_for_rat(minion_rat_ctrl)
		assigned_fudge = null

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

	# Safety pass: if the minion already has a live assignment, keep it.
	if assigned_fudge != null or assigned_resource != null:
		return

	# Only allow fresh claims once the minion is actually back inside the
	# feeding area; otherwise the runtime return-to-area logic should finish first.
	if not _is_minion_rat_inside_feeding_area(minion_rat_ctrl):
		_clear_minion_rat_job(minion_rat_ctrl)
		return

	_assign_best_available_target_to_minion_rat(minion_rat_ctrl)

func _should_passively_spawn_trad_animal() -> bool:
	_prune_invalid_trad_animal_runtime_state()
	return _trad_animals.size() < GameState.get_trad_animal_cap()

func _ensure_trad_animal_spawn_timer_running_if_needed() -> void:
	# Owns the single shared passive trad-animal spawn timer.
	# If a timer is already running, this function must pass inertly.
	if _trad_animal_spawn_timer_active:
		return
	if not _should_passively_spawn_trad_animal():
		return

	var delay_seconds: float = _rng.randf_range(
		GameState.get_trad_animal_spawn_min_seconds(),
		GameState.get_trad_animal_spawn_max_seconds()
	)
	_trad_animal_spawn_timer_generation += 1
	var timer_generation: int = _trad_animal_spawn_timer_generation
	_trad_animal_spawn_timer_active = true
	_run_trad_animal_spawn_timer(delay_seconds, timer_generation)

func _run_trad_animal_spawn_timer(delay_seconds: float, timer_generation: int) -> void:
	if delay_seconds > 0.0:
		await get_tree().create_timer(delay_seconds).timeout

	# If a newer spawn timer generation was armed while this one was waiting,
	# this older wake-up must do nothing.
	if timer_generation != _trad_animal_spawn_timer_generation:
		return

	_trad_animal_spawn_timer_active = false

	if not is_inside_tree():
		return
	if not _should_passively_spawn_trad_animal():
		return

	if _spawn_one_passive_trad_animal():
		# If a real spawn happened and the cap is still not met, immediately arm the
		# next single shared timer so passive population continues at the authored rate.
		_ensure_trad_animal_spawn_timer_running_if_needed()

func _trad_animal_count_line() -> String:
	_prune_invalid_trad_animal_runtime_state()
	return "Trad_Animals = %d" % _trad_animals.size()

func _get_trad_animal_spawn_specs() -> Array[Dictionary]:
	var specs: Array[Dictionary] = [
		{
			"species_id": "trash_panda",
			"scene": trash_panda_scene,
			"weight": GameState.get_trash_panda_spawn_weight(),
		},
		{
			"species_id": "squirrel",
			"scene": squirrel_scene,
			"weight": GameState.get_squirrel_spawn_weight(),
		},
		{
			"species_id": "mutt",
			"scene": mutt_scene,
			"weight": GameState.get_mutt_spawn_weight(),
		},
		{
			"species_id": "cat",
			"scene": cat_scene,
			"weight": GameState.get_cat_spawn_weight(),
		},
		{
			"species_id": "skunk",
			"scene": skunk_scene,
			"weight": GameState.get_skunk_spawn_weight(),
		},
	]
	return specs

func _get_trad_animal_spawn_spec_for_species(species_id: String) -> Dictionary:
	var clean_species: String = GameState.normalize_trad_animal_species_id(species_id)
	if clean_species == "":
		return {}

	for spec in _get_trad_animal_spawn_specs():
		if String(spec.get("species_id", "")) != clean_species:
			continue
		var scene: PackedScene = spec.get("scene", null) as PackedScene
		if scene == null:
			return {}
		return spec

	return {}

func _choose_weighted_trad_animal_spawn_spec() -> Dictionary:
	# Chooses WHICH trad species should spawn for an already-authorized passive
	# trad spawn event.
	#
	# This function does NOT decide whether a spawn event happens at all.
	# It only converts the authored GameState weights into one species choice.
	# Species with a missing scene or a non-positive weight are skipped.
	var valid_specs: Array[Dictionary] = []
	var total_weight: int = 0

	for spec in _get_trad_animal_spawn_specs():
		var scene: PackedScene = spec.get("scene", null) as PackedScene
		var weight: int = int(spec.get("weight", 0))
		if scene == null:
			continue
		if weight <= 0:
			continue
		valid_specs.append(spec)
		total_weight += weight

	if total_weight <= 0:
		return {}

	var roll: int = _rng.randi_range(1, total_weight)
	var running_total: int = 0
	for spec in valid_specs:
		running_total += int(spec.get("weight", 0))
		if roll <= running_total:
			return spec

	return {}

func _spawn_one_passive_trad_animal() -> bool:
	# The home-side model is generic:
	# - choose a legal home side (left/right only)
	# - spawn from that feeding edge
	# - keep that side as the animal's authored home side for later wandering/exit rules
	var forced_species_id: String = _get_valid_chum_v2_pending_forced_species_id()
	var spawn_spec: Dictionary = {}
	if forced_species_id != "":
		# Chum V2 can force only the species for the next natural spawn. Variant
		# selection below still uses the normal super/mega roll for that species.
		spawn_spec = _get_trad_animal_spawn_spec_for_species(forced_species_id)
		if spawn_spec.is_empty():
			_clear_chum_v2_pending_forced_species()
			forced_species_id = ""

	if spawn_spec.is_empty():
		spawn_spec = _choose_weighted_trad_animal_spawn_spec()
	if spawn_spec.is_empty():
		return false

	var home_side: String = _get_random_trad_animal_home_side()
	var scene_to_spawn: PackedScene = spawn_spec.get("scene", null) as PackedScene
	if scene_to_spawn == null:
		return false

	var species_id: String = String(spawn_spec.get("species_id", "")).strip_edges()
	if species_id == "":
		return false

	var variant_id: String = GameState.roll_trad_animal_variant_for_species(species_id)
	var initial_capacity: int = _get_initial_trad_animal_fudge_capacity_for_species_id(species_id, variant_id)
	var trad_animal_ctrl := scene_to_spawn.instantiate() as Control
	if trad_animal_ctrl == null:
		return false

	animal_layer.add_child(trad_animal_ctrl)
	_set_trad_animal_species_id(trad_animal_ctrl, species_id)
	_set_trad_animal_variant_id(trad_animal_ctrl, variant_id)
	_register_trad_animal(trad_animal_ctrl)
	_set_trad_animal_home_side(trad_animal_ctrl, home_side)
	_set_trad_animal_remaining_consumption_capacity(
		trad_animal_ctrl,
		initial_capacity
	)
	if forced_species_id != "":
		# The forced animal becomes the V2 priority target once normal feeding
		# assignment sees it as eligible inside the Feeding Area.
		_clear_chum_v2_pending_forced_species()
		_set_chum_v2_marked_trad_animal(trad_animal_ctrl)
	_begin_trad_animal_home_side_entry(trad_animal_ctrl, home_side)
	return true

func _get_random_trad_animal_home_side() -> String:
	# Legal trad-animal home sides are left/right only.
	# Center may later be visited temporarily via wander rules, but it is not a home side.
	#
	# Home-side selection rule:
	# - default behavior is random left/right
	# - exception: if one side currently has at least 50% more trad animals than
	#   the other side (using the rounded-down threshold), force the NEXT spawn to
	#   the side with fewer trad animals
	# - after that forced balancing spawn, selection naturally returns to random
	#   unless the imbalance condition still exists again
	var left_count: int = 0
	var right_count: int = 0

	if _trad_animals_by_home_side.has(TRAD_HOME_SIDE_LEFT):
		left_count = (_trad_animals_by_home_side[TRAD_HOME_SIDE_LEFT] as Array).size()
	if _trad_animals_by_home_side.has(TRAD_HOME_SIDE_RIGHT):
		right_count = (_trad_animals_by_home_side[TRAD_HOME_SIDE_RIGHT] as Array).size()

	if left_count > right_count:
		# Balancing only engages once the larger side has at least 2 animals.
		# Then we force the next spawn to the smaller side only if the smaller side
		# is less than or equal to half of the larger side, rounded down.
		var allowed_smaller_side: int = int(floor(float(left_count) * 0.5))
		if left_count >= 2 and right_count <= allowed_smaller_side:
			return TRAD_HOME_SIDE_RIGHT
	elif right_count > left_count:
		var allowed_smaller_side: int = int(floor(float(right_count) * 0.5))
		if right_count >= 2 and left_count <= allowed_smaller_side:
			return TRAD_HOME_SIDE_LEFT

	return TRAD_HOME_SIDE_LEFT if _rng.randi_range(0, 1) == 0 else TRAD_HOME_SIDE_RIGHT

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

func _on_test_button_pressed() -> void:
	# Dev-only test button:
	# Current behavior:
	# - first click unlocks all chum types and reveals the hidden chum button
	# - later clicks grant a large sample of every resource
	#
	# Previous behavior intentionally kept here, commented out for later reuse:
	# - raises every resource wallet cap to a large dev-testing ceiling
	# - advances pathogen to the next authored threshold minimum, or to cap when
	#   already in the final threshold band
	# - advances minion-rat population config through FA-cap/subtype unlock steps
	# _dev_set_all_resource_wallet_caps(10000)
	# _dev_advance_minion_rat_test_population()
	# GameState.add_pathogen_points(GameState.get_debug_pathogen_grant_to_next_threshold_amount())
	if not GameState.are_all_chum_types_unlocked():
		GameState.unlock_all_chum_types()
		GameState.set_active_chum_type_id(GameState.CHUM_TYPE_NONE)
		_refresh_chum_button()
		_reveal_chum_button()
		return

	_dev_grant_all_resources(100)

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
	_handle_knocks_per_fudge_change()
	_update_door_production(delta)
	_update_door_decay_wait(delta)
	_update_tracked_upgrade_jiggle_runtime(delta)
	_update_tracked_upgrade_button_visual()
	_tick_auto_knocker(delta)
	_tick_minion_rat_population_sync(delta)
	_update_unattended_wild_rat_fudge_runtime(delta)
	_update_resource_hold_repeat_runtime(delta)
	_update_resource_tooltip_hover()
	_run_minion_rat_overwatch_refresh_if_requested()
	_update_wild_rat_behavior_runtime(delta)
	_update_minion_rat_behavior_runtime(delta)
	_tick_chum_v2_runtime(delta)
	_sync_trad_animal_container_fudge_assignments()
	_update_trad_animal_behavior_runtime(delta)
	_prune_invalid_wild_rat_runtime_state()
	_prune_invalid_minion_rat_runtime_state()
	_prune_invalid_trad_animal_runtime_state()
	_update_carried_fudge_follow_runtime()
	if DEBUG_READOUT_ENABLED:
		_update_readout()

func _tick_chum_v2_runtime(delta: float) -> void:
	# Advances the shared Chum V2 cooldown and starts one pending priority effect
	# when the active chum has its matching V2 toggle enabled.
	if delta > 0.0:
		_chum_v2_cooldown_remaining_seconds = maxf(0.0, _chum_v2_cooldown_remaining_seconds - delta)

	_refresh_chum_v2_runtime_state()
	_try_apply_chum_v2_effect()

func _refresh_chum_v2_runtime_state() -> void:
	var active_species_id: String = GameState.get_active_chum_v2_species_id()

	if _chum_v2_pending_forced_species_id != "":
		if active_species_id == "" or _chum_v2_pending_forced_species_id != active_species_id:
			_clear_chum_v2_pending_forced_species()

	if _chum_v2_marked_trad_animal != null:
		if active_species_id == "":
			_clear_chum_v2_marked_trad_animal()
		elif not _is_chum_v2_mark_candidate(_chum_v2_marked_trad_animal, active_species_id, false):
			_clear_chum_v2_marked_trad_animal()

func _try_apply_chum_v2_effect() -> void:
	if _chum_v2_cooldown_remaining_seconds > 0.0:
		return

	var active_species_id: String = GameState.get_active_chum_v2_species_id()
	if active_species_id == "":
		return
	if _chum_v2_marked_trad_animal != null or _chum_v2_pending_forced_species_id != "":
		return

	var target_trad_animal := _find_best_chum_v2_mark_candidate(active_species_id)
	if target_trad_animal != null:
		_set_chum_v2_marked_trad_animal(target_trad_animal)
		_start_chum_v2_cooldown()
		return

	if not _get_trad_animal_spawn_spec_for_species(active_species_id).is_empty():
		_chum_v2_pending_forced_species_id = active_species_id
		_start_chum_v2_cooldown()

func _start_chum_v2_cooldown() -> void:
	_chum_v2_cooldown_remaining_seconds = GameState.get_chum_v2_cooldown_seconds()

func _set_chum_v2_marked_trad_animal(trad_animal_ctrl: Control) -> void:
	_chum_v2_marked_trad_animal = trad_animal_ctrl

func _clear_chum_v2_marked_trad_animal() -> void:
	_chum_v2_marked_trad_animal = null

func _clear_chum_v2_pending_forced_species() -> void:
	_chum_v2_pending_forced_species_id = ""

func _get_valid_chum_v2_pending_forced_species_id() -> String:
	_refresh_chum_v2_runtime_state()
	if _chum_v2_pending_forced_species_id == "":
		return ""
	return _chum_v2_pending_forced_species_id

func _get_chum_v2_marked_trad_animal_for_assignment() -> Control:
	var active_species_id: String = GameState.get_active_chum_v2_species_id()
	if active_species_id == "":
		return null
	if _chum_v2_marked_trad_animal == null:
		return null
	if not _is_chum_v2_mark_candidate(_chum_v2_marked_trad_animal, active_species_id, false):
		_clear_chum_v2_marked_trad_animal()
		return null
	if not _is_trad_animal_inside_feeding_area(_chum_v2_marked_trad_animal):
		return null
	return _chum_v2_marked_trad_animal

func _find_best_chum_v2_mark_candidate(species_id: String) -> Control:
	# Chooses the highest present variant for the armed species. Ties preserve
	# live trad-animal order so the existing population bookkeeping remains the
	# stable fallback.
	var variant_order: Array[String] = [
		TRAD_ANIMAL_VARIANT_MEGA,
		TRAD_ANIMAL_VARIANT_SUPER,
		TRAD_ANIMAL_VARIANT_STANDARD,
	]
	for variant_id in variant_order:
		for trad_animal_ctrl in _trad_animals:
			if not _is_chum_v2_mark_candidate(trad_animal_ctrl, species_id, true):
				continue
			if _get_trad_animal_variant_id(trad_animal_ctrl) == variant_id:
				return trad_animal_ctrl
	return null

func _is_chum_v2_mark_candidate(
	trad_animal_ctrl: Control,
	species_id: String,
	require_inside_feeding_area: bool
) -> bool:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return false
	if not _trad_animals.has(trad_animal_ctrl):
		return false
	if _get_trad_animal_species_id(trad_animal_ctrl) != GameState.normalize_trad_animal_species_id(species_id):
		return false
	if not _is_trad_animal_eligible_for_container_assignment(trad_animal_ctrl):
		return false
	if _get_trad_animal_consumed_fudge_count(trad_animal_ctrl) != 0:
		return false
	if require_inside_feeding_area and not _is_trad_animal_inside_feeding_area(trad_animal_ctrl):
		return false
	return true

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
	
# Feeding object activity interface (future animals, moving agents, etc.)
# - If a node implements `is_feeding_active() -> bool`, we respect it.
# - If it does NOT implement the method, we treat it as passive/static by default.
#
# This keeps objects like fudge/crumbs passive without requiring any changes,
# and lets future active agents opt-in explicitly.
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

func _sync_resource_auto_buttons(resource_key: String, auto_sell_button: Button, auto_feed_button: Button) -> void:
	# Syncs the two auto-mode toggle buttons for a given resource row.
	# This is generic row logic; later, other resource rows can reuse it.
	var mode := GameState.get_resource_auto_mode(resource_key)
	var auto_sell_pending := GameState.is_auto_sell_restore_pending(resource_key)

	auto_sell_button.button_pressed = (mode == GameState.AutoMode.SELL or auto_sell_pending)
	auto_feed_button.button_pressed = (mode == GameState.AutoMode.FEED)

	_set_cycle_button_visual(auto_sell_button, auto_sell_button.button_pressed and not auto_sell_pending)
	_set_cycle_button_visual(auto_feed_button, auto_feed_button.button_pressed)
	
func _build_resource_chart_rows() -> void:
	# Rebuilds the visible chart rows from the resource-key list owned by
	# GameState. main.gd only instantiates row scenes for those resource keys. stable.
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
		GameState.RES_CHEESE_CRUMBS:
			return "CheeseCrumbsRow"
		GameState.RES_BONES:
			return "BonesRow"
		GameState.RES_SHINY_OBJECTS:
			return "ShinyObjectsRow"
		GameState.RES_NUTS:
			return "NutsRow"
		GameState.RES_CAT_NIP:
			return "CatNipRow"
		GameState.RES_STINK_GLANDS:
			return "StinkGlandsRow"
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
			"feed_button": row.feed_button,
			"auto_sell_button": row.auto_sell_button,
			"auto_feed_button": row.auto_feed_button,
		}

func _get_resource_row_data(resource_key: String) -> Dictionary:
	# Returns the registered UI node bundle for a resource row.
	# If the resource has no registered row yet, returns an empty dictionary.
	return _resource_rows.get(resource_key, {})

func _register_collectible_scenes() -> void:
	# Registers which world collectible scenes belong to each resource key +
	# resource-variant pairing.
	_collectible_scenes_by_resource.clear()
	_collectible_scenes_by_resource[GameState.RES_CHEESE_CRUMBS] = {
		GameState.RESOURCE_VARIANT_BASE: cheese_crumb_scene,
	}
	_collectible_scenes_by_resource[GameState.RES_BONES] = {
		GameState.RESOURCE_VARIANT_BASE: bone_scene,
		GameState.RESOURCE_VARIANT_SUPER: super_bone_scene,
		GameState.RESOURCE_VARIANT_MEGA: mega_bone_scene,
	}
	_collectible_scenes_by_resource[GameState.RES_SHINY_OBJECTS] = {
		GameState.RESOURCE_VARIANT_BASE: shiny_object_scene,
		GameState.RESOURCE_VARIANT_SUPER: super_shiny_object_scene,
		GameState.RESOURCE_VARIANT_MEGA: mega_shiny_object_scene,
	}
	_collectible_scenes_by_resource[GameState.RES_NUTS] = {
		GameState.RESOURCE_VARIANT_BASE: nut_scene,
		GameState.RESOURCE_VARIANT_SUPER: super_nut_scene,
		GameState.RESOURCE_VARIANT_MEGA: mega_nut_scene,
	}
	_collectible_scenes_by_resource[GameState.RES_CAT_NIP] = {
		GameState.RESOURCE_VARIANT_BASE: cat_nip_scene,
		GameState.RESOURCE_VARIANT_SUPER: super_cat_nip_scene,
		GameState.RESOURCE_VARIANT_MEGA: mega_cat_nip_scene,
	}
	_collectible_scenes_by_resource[GameState.RES_STINK_GLANDS] = {
		GameState.RESOURCE_VARIANT_BASE: stink_gland_scene,
		GameState.RESOURCE_VARIANT_SUPER: super_stink_gland_scene,
		GameState.RESOURCE_VARIANT_MEGA: mega_stink_gland_scene,
	}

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
		if not row.feed_pressed.is_connected(_on_resource_feed_pressed):
			row.feed_pressed.connect(_on_resource_feed_pressed)
		if not row.sell_hold_started.is_connected(_on_resource_sell_hold_started):
			row.sell_hold_started.connect(_on_resource_sell_hold_started)
		if not row.sell_hold_stopped.is_connected(_on_resource_sell_hold_stopped):
			row.sell_hold_stopped.connect(_on_resource_sell_hold_stopped)
		if not row.feed_hold_started.is_connected(_on_resource_feed_hold_started):
			row.feed_hold_started.connect(_on_resource_feed_hold_started)
		if not row.feed_hold_stopped.is_connected(_on_resource_feed_hold_stopped):
			row.feed_hold_stopped.connect(_on_resource_feed_hold_stopped)
		if not row.auto_sell_toggled.is_connected(_on_resource_auto_sell_toggled):
			row.auto_sell_toggled.connect(_on_resource_auto_sell_toggled)
		if not row.auto_feed_toggled.is_connected(_on_resource_auto_feed_toggled):
			row.auto_feed_toggled.connect(_on_resource_auto_feed_toggled)

func _get_collectible_scene_for_resource(resource_key: String) -> PackedScene:
	return _get_collectible_scene_for_resource_variant(resource_key, GameState.RESOURCE_VARIANT_BASE)

func _get_collectible_scene_for_resource_variant(resource_key: String, resource_variant_id: String) -> PackedScene:
	# Resolves the collectible scene for one resource + variant pairing.
	var resource_scenes: Variant = _collectible_scenes_by_resource.get(resource_key, {})
	if not (resource_scenes is Dictionary):
		return null

	var variant_scenes: Dictionary = resource_scenes
	var clean_variant: String = GameState.normalize_resource_variant_id(resource_variant_id)
	var scene_to_spawn := variant_scenes.get(clean_variant, null) as PackedScene
	if scene_to_spawn != null:
		return scene_to_spawn
	return variant_scenes.get(GameState.RESOURCE_VARIANT_BASE, null) as PackedScene

func _configure_resource_collectible_instance(
	collectible_ctrl: Control,
	resource_key: String,
	resource_variant_id: String
) -> void:
	# Keep variant collectibles on the existing resource wallets while letting
	# super/mega scenes override visuals and collect_amount.
	if collectible_ctrl == null or not is_instance_valid(collectible_ctrl):
		return
	if collectible_ctrl.get("resource_key") != null:
		collectible_ctrl.set("resource_key", resource_key)
	if collectible_ctrl.get("collect_amount") != null:
		collectible_ctrl.set("collect_amount", GameState.get_resource_variant_collect_amount(resource_variant_id))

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
		row_data["feed_button"],
		row_data["auto_sell_button"],
		row_data["auto_feed_button"]
	)

func _refresh_resource_row(
	resource_key: String,
	row: Control,
	amount_label: Label,
	sell_button: Button,
	feed_button: Button,
	auto_sell_button: Button,
	auto_feed_button: Button
) -> void:
	# Full refresh for a resource row.
	# This is the generic row-binding pattern we can later reuse for other
	# resources while still keeping rows manually laid out for now.
	var unlocked := GameState.is_resource_unlocked(resource_key)
	row.visible = unlocked
	if not unlocked:
		sell_button.disabled = true
		feed_button.disabled = true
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
	feed_button.disabled = not GameState.can_feed_resource(resource_key)
	# --- Satiety gate (UI layer) ---
	# There are three independent things at play here, and they each do a
	# different job. Read this once and the rest is obvious:
	#
	#   1. button.disabled (set here)
	#        Greys out the visual control so the player cannot click it.
	#        This is a UX courtesy, NOT the source of truth for whether
	#        feeding is allowed.
	#
	#   2. _sync_resource_auto_buttons (called below)
	#        Mirrors the persistent AutoMode (NONE/FEED/SELL) onto the toggle
	#        buttons' button_pressed visual. It does NOT change disabled.
	#        disabled and button_pressed are orthogonal: a disabled toggle
	#        still shows its pressed state, just greyed out.
	#
	#   3. GameState.can_feed_resource (the actual gate)
	#        Returns false when satiety is inactive, blocking every feed
	#        path (manual click, hold-repeat, auto-feed-on-gain). This is
	#        the authoritative gate -- even if the disabled flag here were
	#        wrong, no satiety could be gained.
	#
	# So this block is the cosmetic mirror of the GameState gate: when
	# satiety is inactive we grey out feed + auto-feed (sell is unaffected
	# because selling is independent of satiety). When satiety is active we
	# release auto-feed back to enabled; feed_button is left to its
	# amount-based disabled state set just above.
	var satiety_ok: bool = GameState.is_satiety_active()
	if not satiety_ok:
		feed_button.disabled = true
		auto_feed_button.disabled = true
	else:
		auto_feed_button.disabled = false
	_syncing_resource_auto = true
	_sync_resource_auto_buttons(resource_key, auto_sell_button, auto_feed_button)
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
	_update_tracked_upgrade_jiggle_runtime(0.0)
	# Positive resource changes normally pulse the row text block.
	# When auto-sell or auto-feed is active, the resource still truly enters the
	# wallet first, but it is immediately consumed again in GameState. In that
	# case we suppress only the row's "amount increased" celebration so the UI
	# does not visually celebrate a resource that was auto-processed away.
	#
	# Cash and satiety pulses are intentionally NOT suppressed; those continue to
	# reflect the real sell/feed result of the auto-processing.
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
	# currently valid minion targets, even when the wallet amount itself did not
	# change. Refresh the row and request overwatch explicitly on this path so
	# upgrades/modifiers do not have to rely on some unrelated later amount event.
	_refresh_registered_resource_row(resource_key)
	_request_minion_rat_overwatch_refresh()

func _refresh_currency_and_satiety_ui() -> void:
	# Refreshes the cash label with current money and the wallet size.
	# Satiety text is now owned by _sync_satiety_bar().
	if cash_label != null and is_instance_valid(cash_label):
		var current_money_text := GameState.format_money_from_cents(GameState.get_money_cents())
		var wallet_size_text := GameState.format_money_from_cents(GameState.get_cash_wallet_capacity_cents())
		cash_label.text = "%s / %s" % [current_money_text, wallet_size_text]

func _setup_pathogen_bar() -> void:
	if pathogen_bar_root == null or not is_instance_valid(pathogen_bar_root):
		return

	pathogen_bar_root.clip_contents = true
	pathogen_bar_root.mouse_filter = Control.MOUSE_FILTER_STOP

	if pathogen_bar_frame != null and is_instance_valid(pathogen_bar_frame):
		pathogen_bar_frame.offset_left = 0.0
		pathogen_bar_frame.offset_top = 0.0
		pathogen_bar_frame.offset_right = 0.0
		pathogen_bar_frame.offset_bottom = 0.0
		pathogen_bar_frame.color = PATHOGEN_BAR_FRAME_COLOR
		pathogen_bar_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if pathogen_bar_fill != null and is_instance_valid(pathogen_bar_fill):
		pathogen_bar_fill.color = PATHOGEN_BAR_FILL_COLOR
		pathogen_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if pathogen_label != null and is_instance_valid(pathogen_label):
		pathogen_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pathogen_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pathogen_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pathogen_label.add_theme_color_override("font_color", PATHOGEN_BAR_TEXT_COLOR)

	_layout_pathogen_bar()
	_apply_pathogen_fill_fraction()

	if not pathogen_bar_root.resized.is_connected(_on_pathogen_bar_resized):
		pathogen_bar_root.resized.connect(_on_pathogen_bar_resized)
	if not pathogen_bar_root.gui_input.is_connected(_on_pathogen_bar_gui_input):
		pathogen_bar_root.gui_input.connect(_on_pathogen_bar_gui_input)
	if not pathogen_bar_root.mouse_entered.is_connected(_on_pathogen_bar_mouse_entered):
		pathogen_bar_root.mouse_entered.connect(_on_pathogen_bar_mouse_entered)
	if not pathogen_bar_root.mouse_exited.is_connected(_on_pathogen_bar_mouse_exited):
		pathogen_bar_root.mouse_exited.connect(_on_pathogen_bar_mouse_exited)

	pathogen_bar_root.mouse_default_cursor_shape = Control.CURSOR_ARROW

	# Attach the breadcrumb jiggle helper so start/stop calls from the
	# reveal and threshold-crossing paths can drive it without re-creating
	# the helper every trigger. Seed the band tracker from whatever the
	# current pathogen value is so a threshold that was already crossed
	# before _ready finishes (e.g. from loaded state) does not re-fire.
	_ensure_standard_jiggle(pathogen_bar_root, _get_meter_bar_tilt_profile(pathogen_bar_root))
	_last_pathogen_band_index = GameState._get_pathogen_band_index_for_points(GameState.get_pathogen_points())

func _sync_pathogen_label() -> void:
	# Pathogen UI mirrors the door knock-bar style:
	# - same frame/fill/text shell
	# - but this meter fills LEFT-TO-RIGHT toward the pathogen cap
	if pathogen_bar_root == null or not is_instance_valid(pathogen_bar_root):
		return
	if pathogen_label == null or not is_instance_valid(pathogen_label):
		return

	pathogen_label.text = "PATHOGEN\n%s" % GameState.get_pathogen_progress_text()

	var target_points: int = GameState.get_pathogen_target_points()
	var current_points: int = GameState.get_pathogen_points()
	var target_fraction: float = 0.0
	if target_points > 0:
		target_fraction = clampf(float(current_points) / float(target_points), 0.0, 1.0)

	_tween_pathogen_bar_fraction(target_fraction, 0.18)

func _on_money_changed(_new_amount_cents: int, _delta_cents: int) -> void:
	_refresh_currency_and_satiety_ui()
	_refresh_all_registered_resource_rows()
	_sync_unlock_gated_ui_visibility()
	_update_tracked_upgrade_jiggle_runtime(0.0)
	if _delta_cents > 0:
		_play_standard_increase_pulse(cash_label)

func _on_pathogen_changed(new_amount: int, _delta: int) -> void:
	_sync_pathogen_label()
	_refresh_pathogen_tooltip_if_visible()
	_sync_unlock_gated_ui_visibility()

	# Threshold-crossing jiggle: if the pathogen amount just moved us into a
	# higher authored band than we were in before, fire the breadcrumb. Uses
	# the same "pathogen_mouseover" stopper as the reveal trigger so the two
	# coalesce when they fire at the same time (e.g. first pathogen gain).
	var new_band_index: int = GameState._get_pathogen_band_index_for_points(new_amount)
	if new_band_index > _last_pathogen_band_index and new_band_index >= 0:
		_start_ui_jiggle(pathogen_bar_root, "pathogen_mouseover")
	_last_pathogen_band_index = new_band_index

func _layout_pathogen_bar() -> void:
	if pathogen_bar_root == null or not is_instance_valid(pathogen_bar_root):
		return

	if pathogen_bar_frame != null and is_instance_valid(pathogen_bar_frame):
		pathogen_bar_frame.offset_left = 0.0
		pathogen_bar_frame.offset_top = 0.0
		pathogen_bar_frame.offset_right = 0.0
		pathogen_bar_frame.offset_bottom = 0.0

	if pathogen_label != null and is_instance_valid(pathogen_label):
		pathogen_label.offset_left = 0.0
		pathogen_label.offset_top = 0.0
		pathogen_label.offset_right = 0.0
		pathogen_label.offset_bottom = 0.0

	_apply_pathogen_fill_fraction()

func _apply_pathogen_fill_fraction() -> void:
	if pathogen_bar_root == null or not is_instance_valid(pathogen_bar_root):
		return
	if pathogen_bar_fill == null or not is_instance_valid(pathogen_bar_fill):
		return

	var fill_width: float = maxf(pathogen_bar_root.size.x - (PATHOGEN_BAR_SIDE_PADDING * 2.0), 0.0)
	var applied_width: float = fill_width * _displayed_pathogen_fraction

	pathogen_bar_fill.offset_left = PATHOGEN_BAR_SIDE_PADDING
	pathogen_bar_fill.offset_top = PATHOGEN_BAR_VERTICAL_PADDING
	pathogen_bar_fill.offset_right = PATHOGEN_BAR_SIDE_PADDING + applied_width
	pathogen_bar_fill.offset_bottom = -PATHOGEN_BAR_VERTICAL_PADDING

func _set_displayed_pathogen_fraction_for_tween(value: float) -> void:
	_displayed_pathogen_fraction = clampf(value, 0.0, 1.0)
	_apply_pathogen_fill_fraction()

func _tween_pathogen_bar_fraction(target_fraction: float, duration_seconds: float) -> void:
	var clamped_target: float = clampf(target_fraction, 0.0, 1.0)
	var safe_duration: float = maxf(0.0, duration_seconds)

	if _pathogen_fill_tween != null and is_instance_valid(_pathogen_fill_tween):
		_pathogen_fill_tween.kill()
		_pathogen_fill_tween = null

	if is_zero_approx(safe_duration):
		_displayed_pathogen_fraction = clamped_target
		_apply_pathogen_fill_fraction()
		return

	_pathogen_fill_tween = create_tween()
	_pathogen_fill_tween.set_trans(Tween.TRANS_SINE)
	_pathogen_fill_tween.set_ease(Tween.EASE_OUT)
	_pathogen_fill_tween.tween_method(
		_set_displayed_pathogen_fraction_for_tween,
		_displayed_pathogen_fraction,
		clamped_target,
		safe_duration
	)
	_pathogen_fill_tween.finished.connect(_on_pathogen_fill_tween_finished)

func _on_pathogen_fill_tween_finished() -> void:
	_pathogen_fill_tween = null

func _on_pathogen_bar_resized() -> void:
	_layout_pathogen_bar()
	_sync_meter_bar_animation_profile(pathogen_bar_root)

func _on_pathogen_bar_gui_input(event: InputEvent) -> void:
	# Mouse motion keeps the pathogen tooltip pinned beside the cursor while the
	# player hovers the bar. Other input does not affect this tooltip.
	if event is InputEventMouseMotion:
		_update_pathogen_tooltip_position()

func _on_pathogen_bar_mouse_entered() -> void:
	# Show the current pathogen-band tooltip on hover if the authored band copy
	# resolves to a non-empty string for the current pathogen amount.
	_show_pathogen_tooltip()
	# Mouse-over is the stopper for every pathogen breadcrumb trigger.
	_stop_ui_jiggle(pathogen_bar_root, "pathogen_mouseover")

func _on_pathogen_bar_mouse_exited() -> void:
	_hide_pathogen_tooltip()

# -----------------------------------------------------------------------------
# Satiety bar (mirrors the pathogen bar pattern)
# -----------------------------------------------------------------------------
# The satiety bar fills left-to-right toward the current tier target. When the
# tier is full it turns gold and becomes clickable (Step 5). These functions
# own all of the visual state: colors, fill width, tween animation, and the
# label text that shows "SATIETY\nX / Y" (or CLICK FOR REWARD / COMPLETE).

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
	# Uses the same TRANS_SINE + EASE_OUT curve as the pathogen bar.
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
	# Refreshes the satiety bar visuals and every resource row so feed and
	# auto-feed buttons update their disabled state for the new satiety_active.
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
	# width keeps long satiety/pathogen text wrapping downward instead of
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

func _show_pathogen_tooltip() -> void:
	# Builds and parents the pathogen tooltip for the current authored band.
	# Empty band text means there is nothing useful to show yet.
	var band_text: String = GameState.get_pathogen_tooltip_text()
	if band_text.strip_edges() == "":
		return
	if _pathogen_tooltip_popup != null and is_instance_valid(_pathogen_tooltip_popup):
		_pathogen_tooltip_popup.queue_free()
	_pathogen_tooltip_popup = _build_pathogen_tooltip_popup(band_text)
	_get_tooltip_host().add_child(_pathogen_tooltip_popup)
	_update_pathogen_tooltip_position()

func _hide_pathogen_tooltip() -> void:
	if _pathogen_tooltip_popup != null and is_instance_valid(_pathogen_tooltip_popup):
		_pathogen_tooltip_popup.queue_free()
	_pathogen_tooltip_popup = null

func _refresh_pathogen_tooltip_if_visible() -> void:
	# Rebuilds the tooltip when the pathogen amount changes so threshold-band
	# copy updates immediately while the player is still hovering the bar.
	if _pathogen_tooltip_popup == null or not is_instance_valid(_pathogen_tooltip_popup):
		return
	_hide_pathogen_tooltip()
	_show_pathogen_tooltip()

func _update_pathogen_tooltip_position() -> void:
	# Pathogen shares the same cursor-follow placement helper as other tooltips.
	_update_tooltip_popup_position(_pathogen_tooltip_popup)

func _build_pathogen_tooltip_popup(band_text: String) -> Control:
	# Pathogen tooltips are fixed-width and text-wrapping by design so longer
	# authored copy grows downward instead of widening the tooltip surface.
	var root := _make_floating_tooltip_root(BAR_TOOLTIP_FIXED_WIDTH)
	var margin := _make_standard_tooltip_margin_panel(root)
	margin.add_child(_make_fixed_width_tooltip_body_label(band_text))
	return root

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

func _show_chum_tooltip() -> void:
	# Builds the current spawn-table tooltip from live effective spawn weights
	# so it doubles as a debug view for whatever table is actually active.
	if chum_button == null or not is_instance_valid(chum_button) or not chum_button.visible:
		return
	var body_text: String = _build_chum_spawn_table_tooltip_text()
	if body_text.strip_edges() == "":
		return
	if _chum_tooltip_popup != null and is_instance_valid(_chum_tooltip_popup):
		_chum_tooltip_popup.queue_free()
	_chum_tooltip_popup = _build_titled_fixed_width_tooltip_popup("Spawn Table", body_text)
	_get_tooltip_host().add_child(_chum_tooltip_popup)
	_update_chum_tooltip_position()

func _hide_chum_tooltip() -> void:
	if _chum_tooltip_popup != null and is_instance_valid(_chum_tooltip_popup):
		_chum_tooltip_popup.queue_free()
	_chum_tooltip_popup = null

func _refresh_chum_tooltip_if_visible() -> void:
	if _chum_tooltip_popup == null or not is_instance_valid(_chum_tooltip_popup):
		return
	_hide_chum_tooltip()
	_show_chum_tooltip()

func _update_chum_tooltip_position() -> void:
	_update_tooltip_popup_position(_chum_tooltip_popup)

func _build_chum_spawn_table_tooltip_text() -> String:
	# Reads the same live GameState spawn-weight getters that passive spawning
	# uses, then normalizes them to percentages for the debug tooltip.
	var rows: Array[Dictionary] = [
		{ "species_id": "trash_panda", "label": "Trash Pandas" },
		{ "species_id": "squirrel", "label": "Squirrels" },
		{ "species_id": "mutt", "label": "Mutts" },
		{ "species_id": "cat", "label": "Cats" },
		{ "species_id": "skunk", "label": "Skunks" },
	]

	var total_weight: int = 0
	for row_any in rows:
		var row: Dictionary = row_any
		total_weight += GameState.get_trad_animal_spawn_weight_for_species(String(row.get("species_id", "")))

	var lines: Array[String] = []
	for row_any in rows:
		var row: Dictionary = row_any
		var species_id := String(row.get("species_id", ""))
		var label := String(row.get("label", species_id))
		var weight: int = GameState.get_trad_animal_spawn_weight_for_species(species_id)
		var percent: float = 0.0
		if total_weight > 0:
			percent = (float(weight) / float(total_weight)) * 100.0
		lines.append("%s: %s" % [label, _format_spawn_table_percent(percent)])

	return "\n".join(lines)

func _format_spawn_table_percent(percent: float) -> String:
	var rounded_percent: int = int(floor(percent + 0.5))
	if is_equal_approx(percent, float(rounded_percent)):
		return "%d%s" % [rounded_percent, "%"]
	return "%.1f%s" % [percent, "%"]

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
		var feed_button := row_data.get("feed_button", null) as Control
		var auto_sell_button := row_data.get("auto_sell_button", null) as Control
		var auto_feed_button := row_data.get("auto_feed_button", null) as Control

		if _is_mouse_over_control(label_group):
			return { "resource_key": resource_key, "target_kind": RESOURCE_TOOLTIP_TARGET_LABEL }
		if _is_mouse_over_control(sell_button):
			return { "resource_key": resource_key, "target_kind": RESOURCE_TOOLTIP_TARGET_SELL }
		if _is_mouse_over_control(feed_button):
			return { "resource_key": resource_key, "target_kind": RESOURCE_TOOLTIP_TARGET_FEED }
		if _is_mouse_over_control(auto_sell_button):
			return { "resource_key": resource_key, "target_kind": RESOURCE_TOOLTIP_TARGET_AUTO_SELL }
		if _is_mouse_over_control(auto_feed_button):
			return { "resource_key": resource_key, "target_kind": RESOURCE_TOOLTIP_TARGET_AUTO_FEED }

	return {}

func _is_mouse_over_control(target: Control) -> bool:
	# Lightweight screen-space hover check used by the resource tooltip system.
	if target == null or not is_instance_valid(target):
		return false
	if not target.visible:
		return false
	return target.get_global_rect().has_point(get_viewport().get_mouse_position())

func _show_resource_tooltip(resource_key: String, target_kind: String) -> void:
	# Builds the current resource tooltip on demand so runtime sell/feed values
	# and the optimal recommendation are always sourced fresh from GameState.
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
	# Produces the tooltip body for the hovered resource hotspot. The optimal
	# recommendation is computed in GameState so UI code stays presentation-only.
	if not GameState.resource_exists(resource_key):
		return ""

	var sell_line := "SELL VALUE: %s" % GameState.format_money_from_cents(GameState.get_resource_sell_value_cents(resource_key))
	var feed_line := "FEED VALUE: %s" % str(GameState.get_resource_feed_value(resource_key))
	var optimal_action := GameState.get_resource_optimal_action(resource_key)
	var lines: Array[String] = []

	match target_kind:
		RESOURCE_TOOLTIP_TARGET_LABEL:
			lines.append(_wrap_tooltip_line_with_bold_if_needed(sell_line, optimal_action == GameState.RESOURCE_OPTIMAL_ACTION_SELL))
			lines.append(_wrap_tooltip_line_with_bold_if_needed(feed_line, optimal_action == GameState.RESOURCE_OPTIMAL_ACTION_FEED))
		RESOURCE_TOOLTIP_TARGET_SELL:
			lines.append(sell_line)
			if optimal_action == GameState.RESOURCE_OPTIMAL_ACTION_SELL:
				lines.append("[b]OPTIMAL[/b]")
		RESOURCE_TOOLTIP_TARGET_FEED:
			lines.append(feed_line)
			if optimal_action == GameState.RESOURCE_OPTIMAL_ACTION_FEED:
				lines.append("[b]OPTIMAL[/b]")
		RESOURCE_TOOLTIP_TARGET_AUTO_SELL:
			lines.append("AUTO-SELL")
		RESOURCE_TOOLTIP_TARGET_AUTO_FEED:
			lines.append("AUTO-FEED")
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
# math itself; it simply requests a sell/feed operation for a given resource key.
func _on_resource_sell_pressed(resource_key: String) -> void:
	# Requests a 1-unit sell transaction for the provided resource.
	# This lets multiple rows/buttons reuse the same handler later.
	if _should_suppress_resource_pressed_action("sell", resource_key):
		return
	var sold := GameState.sell_one_resource(resource_key)
	if sold:
		_try_stop_first_sell_jiggle(resource_key)

func _on_resource_feed_pressed(resource_key: String) -> void:
	# Requests a 1-unit feed transaction for the provided resource.
	# This lets multiple rows/buttons reuse the same handler later.
	if _should_suppress_resource_pressed_action("feed", resource_key):
		return
	GameState.feed_one_resource(resource_key)

func _on_resource_sell_hold_started(resource_key: String) -> void:
	_start_resource_hold("sell", resource_key)

func _on_resource_sell_hold_stopped(resource_key: String) -> void:
	_stop_resource_hold("sell", resource_key)

func _on_resource_feed_hold_started(resource_key: String) -> void:
	_start_resource_hold("feed", resource_key)

func _on_resource_feed_hold_stopped(resource_key: String) -> void:
	_stop_resource_hold("feed", resource_key)

func _start_resource_hold(action_kind: String, resource_key: String) -> void:
	# Starts a shared hold-repeat session for either sell or feed.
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
	# Shared hold-repeat runtime for resource sell/feed buttons.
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
	if action_kind == "feed":
		return GameState.feed_one_resource(resource_key)
	return false
	
func _refresh_active_container_from_state() -> void:
	# Re-sync the live active container from GameState after the active
	# container index changes.
	#
	# responsibilities:
	# - re-read the active container definition
	# - update live size/color/capacity visuals
	# - re-sync the held-count label
	# - reflow any currently contained fudge into the new footprint
	#
	# Overflow handling:
	# If the new container is smaller than the current contained-fudge value,
	# spill the rejected value back out into the feeding area as loose chunks.
	#
	# Overwatch refresh:
	# Changing the active container is itself an assignment-relevant event,
	# because the container's capacity/footprint can immediately change whether
	# transport jobs are eligible even before overflow release and reflow finish.
	if active_container == null or not is_instance_valid(active_container):
		return

	_request_minion_rat_overwatch_refresh()
	active_container.refresh_from_state()
	var overflow_value: int = _pop_container_overflow_fudge_value_for_active_capacity()
	_sync_container_held_count()
	call_deferred("_deferred_finish_active_container_refresh", overflow_value)

func _deferred_finish_active_container_refresh(overflow_value: int) -> void:
	# After the active container changes size, let the UI layout system settle
	# before we sort contained fudges into slots. If we sort too early, we can
	# use an in-between container rect and place fudges incorrectly.
	await get_tree().process_frame
	await get_tree().process_frame

	_reflow_all_contained_fudges_clean_layout()
	_release_overflow_fudges_from_container(overflow_value)
	_request_minion_rat_overwatch_refresh()

func _register_wild_rat(wild_rat_ctrl: Control) -> void:
	# Registers a live wild-rat instance with Main's central world registries.
	# We also register it as a feeding occupant so overlap/blocker logic can
	# treat animals as active feeding-area objects.cts.
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return
	if _wild_rats.has(wild_rat_ctrl):
		return

	_wild_rats.append(wild_rat_ctrl)
	_register_feeding_occupant(wild_rat_ctrl)

	wild_rat_ctrl.tree_exiting.connect(func():
		# Reparenting is not used for wild rats right now, but keep the same
		# queued-for-deletion guard as the fudge occupant cleanup path.
		if wild_rat_ctrl != null and is_instance_valid(wild_rat_ctrl) and wild_rat_ctrl.is_queued_for_deletion():
			_unregister_wild_rat(wild_rat_ctrl)
	)

func _unregister_wild_rat(wild_rat_ctrl: Control) -> void:
	# Removes a wild rat from the live registry and clears any assignment it held.
	if wild_rat_ctrl == null:
		return

	_clear_wild_rat_assignment_for_rat(wild_rat_ctrl)
	_wild_rat_last_pursuit_target_pos.erase(wild_rat_ctrl)

	var idx := _wild_rats.find(wild_rat_ctrl)
	if idx != -1:
		_wild_rats.remove_at(idx)

	_unregister_feeding_occupant(wild_rat_ctrl)
	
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

func _normalize_trad_animal_variant_id(variant_id: String) -> String:
	return GameState.normalize_trad_animal_variant_id(variant_id)

func _get_trad_animal_display_title_for_variant(species_id: String, variant_id: String) -> String:
	var clean_species: String = GameState.normalize_trad_animal_species_id(species_id)
	var base_title: String = ""
	match clean_species:
		"trash_panda":
			base_title = "TRASH PANDA"
		"squirrel":
			base_title = "SQUIRREL"
		"mutt":
			base_title = "MUTT"
		"cat":
			base_title = "CAT"
		"skunk":
			base_title = "SKUNK"
		_:
			base_title = "TRAD ANIMAL"

	match _normalize_trad_animal_variant_id(variant_id):
		TRAD_ANIMAL_VARIANT_SUPER:
			return "SUPER %s" % base_title
		TRAD_ANIMAL_VARIANT_MEGA:
			return "MEGA %s" % base_title
		_:
			return base_title

func _get_trad_animal_name_token_for_species(species_id: String) -> String:
	match GameState.normalize_trad_animal_species_id(species_id):
		"trash_panda":
			return "TrashPanda"
		"squirrel":
			return "Squirrel"
		"mutt":
			return "Mutt"
		"cat":
			return "Cat"
		"skunk":
			return "Skunk"
		_:
			return "TradAnimal"

func _apply_trad_animal_variant_presentation(trad_animal_ctrl: Control) -> void:
	# Keeps one reused trad-animal scene visually/routingly aligned with the
	# spawned species + variant identity without needing variant-specific scenes.
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return

	var species_id: String = _get_trad_animal_species_id(trad_animal_ctrl)
	if species_id == "":
		return
	var variant_id: String = _get_trad_animal_variant_id(trad_animal_ctrl)
	var trad_size: Vector2 = GameState.get_trad_animal_size_for_variant(species_id, variant_id)
	if trad_size != Vector2.ZERO:
		trad_animal_ctrl.custom_minimum_size = trad_size
		trad_animal_ctrl.size = trad_size

	var name_prefix: String = _get_trad_animal_name_token_for_species(species_id)
	match variant_id:
		TRAD_ANIMAL_VARIANT_SUPER:
			trad_animal_ctrl.name = "Super%s_%d" % [name_prefix, trad_animal_ctrl.get_instance_id()]
		TRAD_ANIMAL_VARIANT_MEGA:
			trad_animal_ctrl.name = "Mega%s_%d" % [name_prefix, trad_animal_ctrl.get_instance_id()]
		_:
			trad_animal_ctrl.name = "%s_%d" % [name_prefix, trad_animal_ctrl.get_instance_id()]

	if trad_animal_ctrl.has_method("set_display_title"):
		trad_animal_ctrl.call("set_display_title", _get_trad_animal_display_title_for_variant(species_id, variant_id))

func _register_trad_animal(trad_animal_ctrl: Control) -> void:
	# Registers a live trad animal with Main's central world registry.
	# We also register it as a feeding occupant so overlap/blocker logic can
	# treat animals consistently across species.
	#
	# initial species-specific consumption capacity is authored/set by the spawn
	# path, not hardcoded here.
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return
	if _trad_animals.has(trad_animal_ctrl):
		return

	_trad_animals.append(trad_animal_ctrl)
	if not _trad_animal_variant_id.has(trad_animal_ctrl):
		_set_trad_animal_variant_id(trad_animal_ctrl, TRAD_ANIMAL_VARIANT_STANDARD)
	_register_feeding_occupant(trad_animal_ctrl)
	_trad_animal_consumed_fudge_count[trad_animal_ctrl] = 0
	_set_trad_animal_center_waypoints_remaining(trad_animal_ctrl, 0)
	_set_trad_animal_assigned_feed_side(trad_animal_ctrl, "")
	_set_trad_animal_container_feed_slot(trad_animal_ctrl, {})

	trad_animal_ctrl.tree_exiting.connect(func():
		if trad_animal_ctrl != null and is_instance_valid(trad_animal_ctrl) and trad_animal_ctrl.is_queued_for_deletion():
			_unregister_trad_animal(trad_animal_ctrl)
	)

func _unregister_trad_animal(trad_animal_ctrl: Control) -> void:
	# Removes a trad animal from the live registry and clears any bookkeeping it held.
	if trad_animal_ctrl == null:
		return

	_clear_trad_animal_assignment_for_rat(trad_animal_ctrl)
	_set_trad_animal_home_side(trad_animal_ctrl, "")
	_release_trad_animal_container_feed_slot(trad_animal_ctrl)
	_trad_animal_remaining_consumption_capacity.erase(trad_animal_ctrl)
	_trad_animal_species_id.erase(trad_animal_ctrl)
	_trad_animal_variant_id.erase(trad_animal_ctrl)
	_trad_animal_consumed_fudge_count.erase(trad_animal_ctrl)
	_trad_animal_center_waypoints_remaining.erase(trad_animal_ctrl)
	if _chum_v2_marked_trad_animal == trad_animal_ctrl:
		_clear_chum_v2_marked_trad_animal()

	var idx := _trad_animals.find(trad_animal_ctrl)
	if idx != -1:
		_trad_animals.remove_at(idx)

	_unregister_feeding_occupant(trad_animal_ctrl)
	_sync_trad_animal_container_fudge_assignments()

func _set_trad_animal_remaining_consumption_capacity(trad_animal_ctrl: Control, remaining: int) -> void:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return
	_trad_animal_remaining_consumption_capacity[trad_animal_ctrl] = maxi(0, remaining)

func _get_trad_animal_remaining_consumption_capacity(trad_animal_ctrl: Control) -> int:
	if trad_animal_ctrl == null:
		return 0
	return int(_trad_animal_remaining_consumption_capacity.get(trad_animal_ctrl, 0))

func _set_trad_animal_species_id(trad_animal_ctrl: Control, species_id: String) -> void:
	# Species id is the central runtime identity seam for trad animals.
	# Later per-species helpers (size, speed, eat time, rewards, capacity) branch
	# from this rather than inferring species from scene structure everywhere.
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return
	_trad_animal_species_id[trad_animal_ctrl] = GameState.normalize_trad_animal_species_id(species_id)
	_apply_trad_animal_variant_presentation(trad_animal_ctrl)

func _set_trad_animal_variant_id(trad_animal_ctrl: Control, variant_id: String) -> void:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return
	_trad_animal_variant_id[trad_animal_ctrl] = _normalize_trad_animal_variant_id(variant_id)
	_apply_trad_animal_variant_presentation(trad_animal_ctrl)

func _get_trad_animal_species_id(trad_animal_ctrl: Control) -> String:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return ""

	var stored: String = GameState.normalize_trad_animal_species_id(String(_trad_animal_species_id.get(trad_animal_ctrl, "")))
	if stored != "":
		return stored

	# Fallback for robustness if a live trad animal exists before this registry
	# was populated. The registry path above is the primary path.
	var lowered_name: String = String(trad_animal_ctrl.name).to_lower()
	if lowered_name.find("trashpanda") != -1 or lowered_name.find("trash_panda") != -1:
		return "trash_panda"
	if lowered_name.find("squirrel") != -1:
		return "squirrel"
	if lowered_name.find("mutt") != -1:
		return "mutt"
	if lowered_name.find("cat") != -1:
		return "cat"
	if lowered_name.find("skunk") != -1:
		return "skunk"
	return ""

func _get_trad_animal_variant_id(trad_animal_ctrl: Control) -> String:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return ""

	var stored: String = String(_trad_animal_variant_id.get(trad_animal_ctrl, "")).strip_edges().to_lower()
	if stored != "":
		return _normalize_trad_animal_variant_id(stored)

	var lowered_name: String = String(trad_animal_ctrl.name).to_lower()
	if lowered_name.find("mega") != -1:
		return TRAD_ANIMAL_VARIANT_MEGA
	if lowered_name.find("super") != -1:
		return TRAD_ANIMAL_VARIANT_SUPER
	return TRAD_ANIMAL_VARIANT_STANDARD

func _get_initial_trad_animal_fudge_capacity_for_species_id(
	species_id: String,
	variant_id: String = TRAD_ANIMAL_VARIANT_STANDARD
) -> int:
	return GameState.get_trad_animal_fudge_capacity_for_variant(species_id, variant_id)

func _get_initial_trad_animal_fudge_capacity_for_trad_animal(trad_animal_ctrl: Control) -> int:
	return _get_initial_trad_animal_fudge_capacity_for_species_id(
		_get_trad_animal_species_id(trad_animal_ctrl),
		_get_trad_animal_variant_id(trad_animal_ctrl)
	)

func _get_trad_animal_eat_time_seconds(trad_animal_ctrl: Control) -> float:
	return GameState.get_trad_animal_eat_time_seconds_for_variant(
		_get_trad_animal_species_id(trad_animal_ctrl),
		_get_trad_animal_variant_id(trad_animal_ctrl)
	)

func _get_trad_animal_bite_value_in_fudges(trad_animal_ctrl: Control) -> int:
	# Bite size is variant-driven so super/mega trad animals eat more per chew
	# without needing a faster timer cadence.
	return GameState.get_trad_animal_bite_value_in_fudges_for_variant(
		_get_trad_animal_species_id(trad_animal_ctrl),
		_get_trad_animal_variant_id(trad_animal_ctrl)
	)

func _get_trad_animal_consumed_fudge_count(trad_animal_ctrl: Control) -> int:
	if trad_animal_ctrl == null:
		return 0
	return int(_trad_animal_consumed_fudge_count.get(trad_animal_ctrl, 0))

func _add_trad_animal_consumed_fudge_count(trad_animal_ctrl: Control, delta: int) -> void:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return
	if delta == 0:
		return
	var old_amount: int = _get_trad_animal_consumed_fudge_count(trad_animal_ctrl)
	_trad_animal_consumed_fudge_count[trad_animal_ctrl] = maxi(0, old_amount + delta)

func _set_trad_animal_center_waypoints_remaining(trad_animal_ctrl: Control, remaining: int) -> void:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return
	_trad_animal_center_waypoints_remaining[trad_animal_ctrl] = maxi(0, remaining)

func _get_trad_animal_center_waypoints_remaining(trad_animal_ctrl: Control) -> int:
	if trad_animal_ctrl == null:
		return 0
	return int(_trad_animal_center_waypoints_remaining.get(trad_animal_ctrl, 0))

func _set_trad_animal_home_side(trad_animal_ctrl: Control, home_side: String) -> void:
	if trad_animal_ctrl == null:
		return

	var previous_side: String = String(_trad_animal_home_side.get(trad_animal_ctrl, ""))
	if previous_side != "" and _trad_animals_by_home_side.has(previous_side):
		var prev_bucket: Array = _trad_animals_by_home_side[previous_side]
		prev_bucket.erase(trad_animal_ctrl)

	var clean_side: String = String(home_side).strip_edges()
	if clean_side == "":
		_trad_animal_home_side.erase(trad_animal_ctrl)
		return

	# Intended design:
	# - trad-animal home side should be left or right only
	# - center is not a legal home side
	# We are not hard-rejecting unexpected values here yet because this helper is
	# still being used as flexible bookkeeping during the feature build-out.
	_trad_animal_home_side[trad_animal_ctrl] = clean_side
	if not _trad_animals_by_home_side.has(clean_side):
		_trad_animals_by_home_side[clean_side] = []
	var bucket: Array = _trad_animals_by_home_side[clean_side]
	if not bucket.has(trad_animal_ctrl):
		bucket.append(trad_animal_ctrl)

func _get_trad_animal_home_side(trad_animal_ctrl: Control) -> String:
	if trad_animal_ctrl == null:
		return ""
	return String(_trad_animal_home_side.get(trad_animal_ctrl, ""))

func _set_trad_animal_assigned_feed_side(trad_animal_ctrl: Control, feed_side: String) -> void:
	if trad_animal_ctrl == null:
		return
	var clean_side: String = String(feed_side).strip_edges()
	if clean_side == "":
		_trad_animal_assigned_feed_side.erase(trad_animal_ctrl)
		return
	_trad_animal_assigned_feed_side[trad_animal_ctrl] = clean_side

func _get_trad_animal_assigned_feed_side(trad_animal_ctrl: Control) -> String:
	if trad_animal_ctrl == null:
		return ""
	return String(_trad_animal_assigned_feed_side.get(trad_animal_ctrl, ""))

func _set_trad_animal_container_feed_slot(trad_animal_ctrl: Control, slot_info: Variant) -> void:
	if trad_animal_ctrl == null:
		return
	if slot_info is Dictionary and Dictionary(slot_info).is_empty():
		_trad_animal_container_feed_slot.erase(trad_animal_ctrl)
		return
	_trad_animal_container_feed_slot[trad_animal_ctrl] = slot_info

func _get_trad_animal_container_feed_slot(trad_animal_ctrl: Control) -> Variant:
	if trad_animal_ctrl == null:
		return {}
	return _trad_animal_container_feed_slot.get(trad_animal_ctrl, {})

func _reserve_trad_animal_container_feed_slot(trad_animal_ctrl: Control, slot_info: Dictionary) -> void:
	# Marks a trad animal as currently reserving/using a container-edge feed slot.
	# The slot payload is generic on purpose so future species can stash any extra
	# per-slot metadata they need without changing the reservation API.
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return
	var clean_slot: Dictionary = slot_info.duplicate(true)
	var side: String = String(clean_slot.get("side", "")).strip_edges()
	_set_trad_animal_assigned_feed_side(trad_animal_ctrl, side)
	_set_trad_animal_container_feed_slot(trad_animal_ctrl, clean_slot)

func _release_trad_animal_container_feed_slot(trad_animal_ctrl: Control) -> void:
	if trad_animal_ctrl == null:
		return
	_set_trad_animal_assigned_feed_side(trad_animal_ctrl, "")
	_set_trad_animal_container_feed_slot(trad_animal_ctrl, {})

func _get_reserved_trad_animal_feed_slot_rects_on_side(side: String, exclude_trad_animal: Control = null) -> Array[Rect2]:
	var reserved_rects: Array[Rect2] = []
	var clean_side: String = String(side).strip_edges()
	for trad_animal_ctrl in _trad_animal_container_feed_slot.keys():
		if trad_animal_ctrl == exclude_trad_animal:
			continue
		if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
			continue

		var slot_info: Variant = _get_trad_animal_container_feed_slot(trad_animal_ctrl)
		if not (slot_info is Dictionary):
			continue
		var slot_dict: Dictionary = slot_info
		if String(slot_dict.get("side", "")).strip_edges() != clean_side:
			continue
		if not slot_dict.has("rect"):
			continue
		if slot_dict["rect"] is Rect2:
			reserved_rects.append(slot_dict["rect"])
	return reserved_rects

func _get_active_container_rect_global() -> Rect2:
	if active_container == null or not is_instance_valid(active_container):
		return Rect2()
	return active_container.get_global_rect()

func _get_container_feed_candidate_sides_for_actor(_actor_rect: Rect2, preferred_side: String = "") -> Array[String]:
	# Trad animals may only feed from ONE legal side of the active container:
	# the side matching their home side.
	#
	# So this helper should normally be called with a preferred/home side and, in
	# that case, it returns only that one side. We do not fall back to any other
	# side for trad animals.
	var clean_preferred: String = String(preferred_side).strip_edges()
	if clean_preferred == CONTAINER_FEED_SIDE_LEFT or clean_preferred == CONTAINER_FEED_SIDE_RIGHT:
		return [clean_preferred]
	return []

func _get_container_feed_candidate_positions_for_side(
	container_rect: Rect2,
	actor_size: Vector2,
	side: String,
	candidate_count: int = 7
) -> Array[Vector2]:
	# Produces candidate top-left positions that align the requested actor edge
	# flush with the LEFT or RIGHT side of the container.
	#
	# Trad animals do not feed from the top or bottom.
	var out: Array[Vector2] = []
	if container_rect.size == Vector2.ZERO:
		return out

	var clean_side: String = String(side).strip_edges()
	var count: int = maxi(1, candidate_count)

	match clean_side:
		CONTAINER_FEED_SIDE_LEFT, CONTAINER_FEED_SIDE_RIGHT:
			var x: float = container_rect.position.x - actor_size.x if clean_side == CONTAINER_FEED_SIDE_LEFT else container_rect.position.x + container_rect.size.x
			var start_y: float = container_rect.position.y
			var end_y: float = container_rect.position.y + container_rect.size.y - actor_size.y
			if end_y < start_y:
				end_y = start_y
			if count == 1 or is_equal_approx(start_y, end_y):
				out.append(Vector2(x, start_y))
			else:
				for i in range(count):
					var t: float = float(i) / float(count - 1)
					out.append(Vector2(x, lerpf(start_y, end_y, t)))
		_:
			pass

	return out

func _get_container_feed_slot_overlap_area(candidate_rect: Rect2, side: String, exclude_trad_animal: Control = null) -> float:
	# Scores a candidate against already-reserved trad-animal slots on the same side.
	# Lower is better; 0 means no overlap at all with current reservations on that side.
	var total_overlap_area: float = 0.0
	var reserved_rects: Array[Rect2] = _get_reserved_trad_animal_feed_slot_rects_on_side(side, exclude_trad_animal)
	for reserved_rect in reserved_rects:
		var overlap_rect: Rect2 = candidate_rect.intersection(reserved_rect)
		if overlap_rect.size.x > 0.0 and overlap_rect.size.y > 0.0:
			total_overlap_area += overlap_rect.size.x * overlap_rect.size.y
	return total_overlap_area

func _get_assigned_fudges_for_trad_animal(trad_animal_ctrl: Control) -> Array[Control]:
	if trad_animal_ctrl == null:
		return []

	var out: Array[Control] = []
	var raw_queue: Variant = _trad_animal_to_fudges.get(trad_animal_ctrl, [])
	if not (raw_queue is Array):
		return out

	for item in raw_queue:
		var fudge_ctrl := item as Control
		if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
			continue
		if _fudge_to_trad_animal.get(fudge_ctrl, null) != trad_animal_ctrl:
			continue
		out.append(fudge_ctrl)
	return out

func _get_assigned_fudge_for_trad_animal(trad_animal_ctrl: Control) -> Control:
	var queue: Array[Control] = _get_assigned_fudges_for_trad_animal(trad_animal_ctrl)
	if queue.is_empty():
		return null
	return queue[0]

func _get_trad_animal_reserved_fudge_count(trad_animal_ctrl: Control) -> int:
	return _get_assigned_fudges_for_trad_animal(trad_animal_ctrl).size()

func _can_trad_animal_reserve_more_fudges(trad_animal_ctrl: Control) -> bool:
	# Container chunks can now represent many regular-fudge units, so a trad
	# animal only keeps one live contained target at a time and reacquires after
	# each bite if more food remains.
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return false
	if _get_trad_animal_remaining_consumption_capacity(trad_animal_ctrl) <= 0:
		return false
	return _get_trad_animal_reserved_fudge_count(trad_animal_ctrl) == 0

func _sync_trad_animal_active_target_from_queue(trad_animal_ctrl: Control) -> void:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return

	var active_fudge := _get_assigned_fudge_for_trad_animal(trad_animal_ctrl)
	if active_fudge != null:
		if trad_animal_ctrl.has_method("assign_target"):
			trad_animal_ctrl.call("assign_target", active_fudge)
	else:
		if trad_animal_ctrl.has_method("clear_assigned_target"):
			trad_animal_ctrl.call("clear_assigned_target")

func _is_trad_animal_currently_center_excursing(trad_animal_ctrl: Control) -> bool:
	# Center is NOT a legal home side.
	# This flag only means the trad animal is temporarily spending some wander
	# waypoints in the center band before returning to normal home-side wandering.
	#
	# Assignment policy uses this to deprioritize center-excursing trad animals:
	# they should only be chosen for container work if no eligible non-center
	# trad animals are available first.
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return false
	return _get_trad_animal_center_waypoints_remaining(trad_animal_ctrl) > 0

func _is_trad_animal_currently_feeding(trad_animal_ctrl: Control) -> bool:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return false
	return _get_actor_state(trad_animal_ctrl, TRAD_ANIMAL_STATE_IDLE) == TRAD_ANIMAL_STATE_EATING

func _is_trad_animal_partially_fed(trad_animal_ctrl: Control) -> bool:
	# Partially fed trad animals keep their progress after the container runs dry,
	# so assignment gives them a dedicated retry tier before fresh non-center
	# candidates regardless of which feeding-area rect they wandered into.
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return false
	var consumed_fudges: int = _get_trad_animal_consumed_fudge_count(trad_animal_ctrl)
	if consumed_fudges <= 0:
		return false
	var full_capacity: int = _get_initial_trad_animal_fudge_capacity_for_trad_animal(trad_animal_ctrl)
	if full_capacity <= 0:
		return false
	return consumed_fudges < full_capacity

func _is_trad_animal_eligible_for_container_assignment(trad_animal_ctrl: Control) -> bool:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return false
	if not _trad_animals.has(trad_animal_ctrl):
		return false
	if not _can_trad_animal_reserve_more_fudges(trad_animal_ctrl):
		return false

	var home_side: String = _get_trad_animal_home_side(trad_animal_ctrl)
	if home_side != TRAD_HOME_SIDE_LEFT and home_side != TRAD_HOME_SIDE_RIGHT:
		return false

	var state: int = _get_actor_state(trad_animal_ctrl, TRAD_ANIMAL_STATE_IDLE)
	if state == TRAD_ANIMAL_STATE_EXITING:
		return false

	return true

func _get_unassigned_contained_fudges_for_trad_animals() -> Array[Control]:
	var out: Array[Control] = []
	_prune_invalid_contained_fudges()
	# The contained-fudge array is ordered bottom -> top, so assignment walks it
	# in reverse to target the current topmost available chunk first.
	for i in range(_contained_fudges.size() - 1, -1, -1):
		var fudge_ctrl := _contained_fudges[i] as Control
		if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
			continue
		if not _is_fudge_in_container(fudge_ctrl):
			continue
		if _has_trad_animal_assignment_for_fudge(fudge_ctrl):
			continue
		out.append(fudge_ctrl)
	return out

func _get_trad_animals_in_assignment_priority_order() -> Array[Control]:
	# Container-fudge assignment priority:
	# 1) currently feeding animals get first dibs on newly added contained fudge
	# 2) then partially fed trad animals, regardless of their current feeding-area rect
	# 3) then the Chum V2 marked fresh animal, if it is ready inside the Feeding Area
	# 4) then any other eligible non-center-excursing trad animals
	# 5) only if none of the above exist, center-excursing animals become eligible
	var feeding_animals: Array[Control] = []
	var partially_fed_animals: Array[Control] = []
	var chum_v2_animals: Array[Control] = []
	var non_center_animals: Array[Control] = []
	var center_excursion_animals: Array[Control] = []
	var chum_v2_marked_animal := _get_chum_v2_marked_trad_animal_for_assignment()

	for trad_animal_ctrl in _trad_animals:
		if not _is_trad_animal_eligible_for_container_assignment(trad_animal_ctrl):
			continue

		if _is_trad_animal_currently_feeding(trad_animal_ctrl):
			feeding_animals.append(trad_animal_ctrl)
			continue

		if _is_trad_animal_partially_fed(trad_animal_ctrl):
			partially_fed_animals.append(trad_animal_ctrl)
			continue

		if trad_animal_ctrl == chum_v2_marked_animal:
			chum_v2_animals.append(trad_animal_ctrl)
			continue

		if trad_animal_ctrl == _chum_v2_marked_trad_animal:
			# Keep an unready mark from falling through into ordinary fresh-animal
			# priority. It will join the V2 tier once it enters the Feeding Area.
			continue

		if _is_trad_animal_currently_center_excursing(trad_animal_ctrl):
			center_excursion_animals.append(trad_animal_ctrl)
			continue

		non_center_animals.append(trad_animal_ctrl)

	var ordered: Array[Control] = []
	for trad_animal_ctrl in feeding_animals:
		ordered.append(trad_animal_ctrl)
	for trad_animal_ctrl in partially_fed_animals:
		ordered.append(trad_animal_ctrl)
	for trad_animal_ctrl in chum_v2_animals:
		ordered.append(trad_animal_ctrl)
	for trad_animal_ctrl in non_center_animals:
		ordered.append(trad_animal_ctrl)

	if ordered.is_empty():
		for trad_animal_ctrl in center_excursion_animals:
			ordered.append(trad_animal_ctrl)

	return ordered

func _sync_trad_animal_container_fudge_assignments() -> void:
	# Generic step-7 assignment pass.
	# Scope:
	# - only contained fudge matters
	# - no spawn-on-demand
	# - assign only to existing eligible trad animals
	# - a trad animal keeps one live contained target at a time
	# - each individual fudge belongs to at most one trad animal
	# - currently feeding trad animals get first dibs on newly added contained fudge
	# - partially fed trad animals retry before fresh non-center candidates
	_prune_invalid_trad_animal_runtime_state()
	_prune_invalid_contained_fudges()

	var ordered_animals: Array[Control] = _get_trad_animals_in_assignment_priority_order()
	if ordered_animals.is_empty():
		return

	var unassigned_fudges: Array[Control] = _get_unassigned_contained_fudges_for_trad_animals()
	if unassigned_fudges.is_empty():
		return

	for trad_animal_ctrl in ordered_animals:
		while _can_trad_animal_reserve_more_fudges(trad_animal_ctrl) and not unassigned_fudges.is_empty():
			var fudge_ctrl: Control = unassigned_fudges.pop_front()
			_assign_fudge_to_trad_animal(fudge_ctrl, trad_animal_ctrl)

func _choose_container_feed_slot_for_actor(
	actor_ctrl: Control,
	actor_size: Vector2,
	preferred_side: String = "",
	candidate_sides: Array[String] = []
) -> Dictionary:
	# Generic container-edge feeding-slot selection seam.
	# Responsibilities:
	# - use the actor's one legal container feed side only
	# - choose a point along that side
	# - prefer the candidate with least overlap against already-feeding trad animals
	#   on that same side
	# - align using the actor edge that belongs on that side
	#
	# For trad animals, this means:
	# - left-home animals feed from the left side only
	# - right-home animals feed from the right side only
	# - no fallback to any other side
	var container_rect: Rect2 = _get_active_container_rect_global()
	if container_rect.size == Vector2.ZERO:
		return {}

	var actor_rect: Rect2 = Rect2(
		actor_ctrl.global_position if actor_ctrl != null and is_instance_valid(actor_ctrl) else Vector2.ZERO,
		actor_size
	)

	var sides_to_try: Array[String] = []
	if candidate_sides.is_empty():
		sides_to_try = _get_container_feed_candidate_sides_for_actor(actor_rect, preferred_side)
	else:
		sides_to_try = candidate_sides.duplicate()

	if sides_to_try.is_empty():
		return {}

	var best_slot: Dictionary = {}
	var best_overlap_area: float = INF
	var best_distance_to_current: float = INF

	for side in sides_to_try:
		var candidate_positions: Array[Vector2] = _get_container_feed_candidate_positions_for_side(container_rect, actor_size, side)
		for target_pos in candidate_positions:
			var candidate_rect := Rect2(target_pos, actor_size)
			var overlap_area: float = _get_container_feed_slot_overlap_area(candidate_rect, side, actor_ctrl)
			var distance_to_current: float = actor_rect.position.distance_to(target_pos)

			if overlap_area < best_overlap_area or (
				is_equal_approx(overlap_area, best_overlap_area) and distance_to_current < best_distance_to_current
			):
				best_overlap_area = overlap_area
				best_distance_to_current = distance_to_current
				best_slot = {
					"side": side,
					"target_pos": target_pos,
					"rect": candidate_rect,
					"overlap_area": overlap_area,
				}

	return best_slot

func _is_trad_animal_inside_feeding_area(trad_animal_ctrl: Control) -> bool:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return false
	if feeding_guides == null or not is_instance_valid(feeding_guides):
		return false
	if feeding_guides.has_method("is_control_fully_inside_feeding_area"):
		return bool(feeding_guides.call("is_control_fully_inside_feeding_area", trad_animal_ctrl))
	return false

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

func _get_trad_animal_feed_staging_target_global(trad_animal_ctrl: Control, slot_info: Dictionary) -> Vector2:
	# Returns the inside-feeding-area staging point used immediately before the
	# animal performs its special direct movement out to the container edge.
	#
	# Requirements:
	# - staging stays fully inside the feeding area
	# - staging uses the SAME y band as the final outside slot as closely as possible
	# - staging uses the x position closest to the container from that home side
	#   (right-most legal x on the left side, left-most legal x on the right side)
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return Vector2.ZERO

	var actor_size: Vector2 = _get_trad_animal_size(trad_animal_ctrl)
	var fallback_pos: Vector2 = trad_animal_ctrl.global_position
	var slot_target: Vector2 = Vector2(slot_info.get("target_pos", fallback_pos))
	var side: String = String(slot_info.get("side", "")).strip_edges()

	if feeding_guides != null and is_instance_valid(feeding_guides):
		if feeding_guides.has_method("get_edge_feeding_rects_global"):
			var side_rects: Array = feeding_guides.call("get_edge_feeding_rects_global", side)
			var best_target: Vector2 = fallback_pos
			var best_score: float = INF

			for rect_any in side_rects:
				if not (rect_any is Rect2):
					continue

				var rect: Rect2 = rect_any
				var allowed_width: float = rect.size.x - actor_size.x
				var allowed_height: float = rect.size.y - actor_size.y
				if allowed_width < 0.0 or allowed_height < 0.0:
					continue

				var candidate_x: float = rect.position.x
				if side == CONTAINER_FEED_SIDE_LEFT:
					candidate_x = rect.position.x + allowed_width
				elif side == CONTAINER_FEED_SIDE_RIGHT:
					candidate_x = rect.position.x

				var candidate_y: float = clampf(
					slot_target.y,
					rect.position.y,
					rect.position.y + allowed_height
				)
				var candidate: Vector2 = Vector2(candidate_x, candidate_y)

				# Prioritize y alignment with the final feed slot. Use travel distance
				# only as a light tie-break so we keep the approach visually clean.
				var score: float = absf(candidate_y - slot_target.y) * 10000.0
				score += trad_animal_ctrl.global_position.distance_to(candidate)
				if score < best_score:
					best_score = score
					best_target = candidate

			if best_score < INF:
				return best_target

		if feeding_guides.has_method("nearest_valid_pos_for_size_global"):
			return feeding_guides.call(
				"nearest_valid_pos_for_size_global",
				slot_target,
				actor_size
			)

	return fallback_pos

func _is_trad_animal_touching_container_feed_slot(trad_animal_ctrl: Control, slot_info: Dictionary) -> bool:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return false
	if slot_info.is_empty():
		return false
	if not slot_info.has("target_pos"):
		return false
	if not (slot_info["target_pos"] is Vector2):
		return false

	var slot_target: Vector2 = slot_info["target_pos"]
	return trad_animal_ctrl.global_position.distance_to(slot_target) <= ANIMAL_ROUTE_REACHED_EPSILON

func _ensure_trad_animal_reserved_feed_slot_for_current_target(trad_animal_ctrl: Control) -> Dictionary:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return {}

	var assigned_fudge := _get_assigned_fudge_for_trad_animal(trad_animal_ctrl)
	if assigned_fudge == null or not is_instance_valid(assigned_fudge):
		return {}
	if not _is_fudge_in_container(assigned_fudge):
		return {}

	var home_side: String = _get_trad_animal_home_side(trad_animal_ctrl)
	if home_side != CONTAINER_FEED_SIDE_LEFT and home_side != CONTAINER_FEED_SIDE_RIGHT:
		return {}

	var existing_slot: Variant = _get_trad_animal_container_feed_slot(trad_animal_ctrl)
	if existing_slot is Dictionary:
		var existing_slot_dict: Dictionary = existing_slot
		if String(existing_slot_dict.get("side", "")).strip_edges() == home_side and existing_slot_dict.has("target_pos"):
			return existing_slot_dict

	var chosen_slot: Dictionary = _choose_container_feed_slot_for_actor(
		trad_animal_ctrl,
		_get_trad_animal_size(trad_animal_ctrl),
		home_side
	)
	if chosen_slot.is_empty():
		return {}

	_reserve_trad_animal_container_feed_slot(trad_animal_ctrl, chosen_slot)
	return chosen_slot

func _reset_trad_animal_eating_progress(trad_animal_ctrl: Control) -> void:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return
	if trad_animal_ctrl.has_method("reset_eat_elapsed_seconds"):
		trad_animal_ctrl.call("reset_eat_elapsed_seconds")

func _start_trad_animal_eating(trad_animal_ctrl: Control) -> void:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return
	_reset_trad_animal_eating_progress(trad_animal_ctrl)
	_set_actor_route_waypoints(trad_animal_ctrl, [])
	_set_actor_state(trad_animal_ctrl, TRAD_ANIMAL_STATE_EATING)

func _grant_trad_animal_completed_feed_rewards(trad_animal_ctrl: Control) -> void:
	# Rolls one species-specific resource payout when a trad animal finishes a
	# full meal. The authored min/max now describe one completed feed event, not
	# one bite or one consumed fudge unit.
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return

	var species_id: String = _get_trad_animal_species_id(trad_animal_ctrl)
	var variant_id: String = _get_trad_animal_variant_id(trad_animal_ctrl)
	var resource_key: String = GameState.get_trad_animal_resource_key_for_species(species_id)
	if resource_key == "":
		return
	var resource_variant_id: String = GameState.get_trad_animal_resource_variant_id_for_variant(species_id, variant_id)
	var min_count: int = GameState.get_trad_animal_drop_min_per_feed_for_variant(species_id, variant_id)
	var max_count: int = GameState.get_trad_animal_drop_max_per_feed_for_variant(species_id, variant_id)
	if max_count < min_count:
		max_count = min_count

	var drop_count: int = _rng.randi_range(min_count, max_count)
	if drop_count <= 0:
		return

	_spawn_resource_collectible_group_above_actor(
		resource_key,
		drop_count,
		trad_animal_ctrl.get_global_rect(),
		resource_variant_id
	)

func _should_grant_pathogen_for_trad_animal_exit(trad_animal_ctrl: Control) -> bool:
	# Pathogen should only be granted when a trad animal finishes exiting AND
	# has eaten to its full capacity.
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return false

	var species_id: String = _get_trad_animal_species_id(trad_animal_ctrl)
	if species_id == "":
		return false

	var required_fudge_count: int = _get_initial_trad_animal_fudge_capacity_for_trad_animal(trad_animal_ctrl)
	if required_fudge_count <= 0:
		return false

	var consumed_fudge_count: int = _get_trad_animal_consumed_fudge_count(trad_animal_ctrl)
	return consumed_fudge_count >= required_fudge_count

func _grant_trad_animal_on_exit_effects(trad_animal_ctrl: Control) -> void:
	# Narrow exit-effect seam:
	# - exit-time generic effects live here
	# - current rule: 1 pathogen only if the animal ate to its capacity before
	#   finishing its exit
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return

	if not _should_grant_pathogen_for_trad_animal_exit(trad_animal_ctrl):
		return

	GameState.add_pathogen_points(1)

func _consume_current_container_fudge_with_trad_animal(trad_animal_ctrl: Control, fudge_ctrl: Control) -> void:
	# Finalize one trad-animal container consumption.
	#
	# Responsibilities:
	# - remove one bite's worth of contained value from the active container
	# - decrement this animal's remaining capacity in regular-fudge units
	# - increment its consumed-fudge bookkeeping by that same value
	# - preserve the single-active-target model
	# - trigger one deferred resource payout once the animal fills its capacity
	#
	# Important rule:
	# - pathogen is NOT awarded here
	# - pathogen is awarded on trad-animal exit
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		_reset_trad_animal_eating_progress(trad_animal_ctrl)
		_set_actor_state(trad_animal_ctrl, TRAD_ANIMAL_STATE_PURSUING)
		return
	if not _is_fudge_in_container(fudge_ctrl):
		_reset_trad_animal_eating_progress(trad_animal_ctrl)
		_set_actor_state(trad_animal_ctrl, TRAD_ANIMAL_STATE_PURSUING)
		return

	var contained_total_value: int = _get_contained_fudge_total_value_in_fudges()
	var remaining_capacity: int = _get_trad_animal_remaining_consumption_capacity(trad_animal_ctrl)
	var bite_value: int = mini(
		mini(contained_total_value, remaining_capacity),
		_get_trad_animal_bite_value_in_fudges(trad_animal_ctrl)
	)
	if bite_value <= 0:
		_reset_trad_animal_eating_progress(trad_animal_ctrl)
		_set_actor_state(trad_animal_ctrl, TRAD_ANIMAL_STATE_PURSUING)
		return

	var new_remaining_capacity: int = maxi(0, remaining_capacity - bite_value)
	_set_trad_animal_remaining_consumption_capacity(trad_animal_ctrl, new_remaining_capacity)
	_add_trad_animal_consumed_fudge_count(trad_animal_ctrl, bite_value)
	_rebuild_contained_fudges_to_total_value(
		maxi(0, contained_total_value - bite_value),
		fudge_ctrl.global_position
	)
	_sync_trad_animal_container_fudge_assignments()
	_request_minion_rat_overwatch_refresh()

	if new_remaining_capacity <= 0:
		_grant_trad_animal_completed_feed_rewards(trad_animal_ctrl)
	_reset_trad_animal_eating_progress(trad_animal_ctrl)

	var next_target := _get_assigned_fudge_for_trad_animal(trad_animal_ctrl)
	var slot_info: Dictionary = _get_trad_animal_container_feed_slot(trad_animal_ctrl)
	if next_target != null and is_instance_valid(next_target) and _is_fudge_in_container(next_target) and _is_trad_animal_touching_container_feed_slot(trad_animal_ctrl, slot_info):
		_start_trad_animal_eating(trad_animal_ctrl)
	else:
		_set_actor_state(trad_animal_ctrl, TRAD_ANIMAL_STATE_PURSUING)

func _finish_trad_animal_after_return_from_container(trad_animal_ctrl: Control) -> void:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return

	_release_trad_animal_container_feed_slot(trad_animal_ctrl)

	# Full trad animals should leave immediately, even if a stale contained-fudge
	# assignment survived for a frame during stack reconciliation.
	if _get_trad_animal_remaining_consumption_capacity(trad_animal_ctrl) <= 0:
		_begin_trad_animal_home_side_exit(trad_animal_ctrl)
		return

	var assigned_fudge := _get_assigned_fudge_for_trad_animal(trad_animal_ctrl)
	if assigned_fudge != null and is_instance_valid(assigned_fudge) and _is_fudge_in_container(assigned_fudge):
		_set_actor_state(trad_animal_ctrl, TRAD_ANIMAL_STATE_PURSUING)
		return

	_choose_new_trad_animal_home_side_wander_route(trad_animal_ctrl)

func _should_trad_animal_leave_shared_wander_for_species_logic(trad_animal_ctrl: Control) -> bool:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return false
	if _get_trad_animal_remaining_consumption_capacity(trad_animal_ctrl) <= 0:
		return false

	var assigned_fudge := _get_assigned_fudge_for_trad_animal(trad_animal_ctrl)
	if assigned_fudge != null and is_instance_valid(assigned_fudge) and _is_fudge_in_container(assigned_fudge):
		return true
	return false

func _update_trad_animal_pursuit_runtime(trad_animal_ctrl: Control, delta: float) -> void:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return

	var assigned_fudge := _get_assigned_fudge_for_trad_animal(trad_animal_ctrl)
	var has_actionable_target: bool = (
		assigned_fudge != null
		and is_instance_valid(assigned_fudge)
		and _is_fudge_in_container(assigned_fudge)
		and _get_trad_animal_remaining_consumption_capacity(trad_animal_ctrl) > 0
	)

	var slot_info: Dictionary = {}
	if has_actionable_target:
		slot_info = _ensure_trad_animal_reserved_feed_slot_for_current_target(trad_animal_ctrl)
	else:
		slot_info = _get_trad_animal_container_feed_slot(trad_animal_ctrl)

	var move_speed: float = _get_trad_animal_move_speed_px_per_second(trad_animal_ctrl)
	var inside_feeding_area: bool = _is_trad_animal_inside_feeding_area(trad_animal_ctrl)

	if not has_actionable_target:
		if not inside_feeding_area and not slot_info.is_empty():
			var return_staging_target: Vector2 = _get_trad_animal_feed_staging_target_global(trad_animal_ctrl, slot_info)
			_set_actor_state(trad_animal_ctrl, TRAD_ANIMAL_STATE_PURSUING)
			_set_actor_route_waypoints(trad_animal_ctrl, [])
			if _move_actor_directly_toward_target(trad_animal_ctrl, return_staging_target, delta, move_speed, ANIMAL_ROUTE_REACHED_EPSILON):
				_finish_trad_animal_after_return_from_container(trad_animal_ctrl)
			return

		_finish_trad_animal_after_return_from_container(trad_animal_ctrl)
		return

	if slot_info.is_empty():
		_choose_new_trad_animal_home_side_wander_route(trad_animal_ctrl)
		return

	var staging_target: Vector2 = _get_trad_animal_feed_staging_target_global(trad_animal_ctrl, slot_info)
	var slot_target: Vector2 = Vector2(slot_info.get("target_pos", staging_target))

	_set_actor_state(trad_animal_ctrl, TRAD_ANIMAL_STATE_PURSUING)

	if inside_feeding_area:
		if trad_animal_ctrl.global_position.distance_to(staging_target) > ANIMAL_ROUTE_REACHED_EPSILON:
			if not _actor_route_ends_near(trad_animal_ctrl, staging_target, ANIMAL_ROUTE_REACHED_EPSILON):
				var trad_size: Vector2 = _get_trad_animal_size(trad_animal_ctrl)
				_set_actor_route_waypoints(
					trad_animal_ctrl,
					_build_actor_route_to_pos(trad_animal_ctrl, staging_target, trad_size)
				)
			_advance_actor_along_route(
				trad_animal_ctrl,
				delta,
				move_speed,
				ANIMAL_ROUTE_REACHED_EPSILON
			)
			return

		# Once at the staging point, the animal leaves the feeding area using
		# special direct movement so it reaches the reserved outside feed slot
		# flush with the container edge on its home side.
		_set_actor_route_waypoints(trad_animal_ctrl, [])
		if _move_actor_directly_toward_target(trad_animal_ctrl, slot_target, delta, move_speed, ANIMAL_ROUTE_REACHED_EPSILON):
			if has_actionable_target:
				_start_trad_animal_eating(trad_animal_ctrl)
		return

	# Already outside the feeding area on the container side.
	if _is_trad_animal_touching_container_feed_slot(trad_animal_ctrl, slot_info):
		_start_trad_animal_eating(trad_animal_ctrl)
		return

	_set_actor_route_waypoints(trad_animal_ctrl, [])
	_move_actor_directly_toward_target(trad_animal_ctrl, slot_target, delta, move_speed, ANIMAL_ROUTE_REACHED_EPSILON)

func _track_fudge_for_animal_runtime(fudge_ctrl: Control) -> void:
	# Attaches cleanup bookkeeping to a newly spawned fudge so animal runtime
	# registries cannot retain stale references after the fudge is freed.
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return

	_clear_unattended_wild_rat_timer_for_fudge(fudge_ctrl)

	fudge_ctrl.tree_exiting.connect(func():
		if fudge_ctrl != null and is_instance_valid(fudge_ctrl) and fudge_ctrl.is_queued_for_deletion():
			_clear_wild_rat_tracking_for_fudge(fudge_ctrl)
			_clear_minion_rat_tracking_for_fudge(fudge_ctrl)
			_clear_trad_animal_tracking_for_fudge(fudge_ctrl)
	)

func _connect_fudge_drag_signals(fudge_ctrl: Control, source_door_id: int = -1) -> void:
	# Centralizes drag signal wiring so all fudge instances, including special
	# door spawns and regular-fudge conversion outputs, share one drag contract.
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return
	if fudge_ctrl.has_signal("drag_started"):
		fudge_ctrl.drag_started.connect(_on_fudge_drag_started.bind(source_door_id, fudge_ctrl))
	if fudge_ctrl.has_signal("drag_released"):
		fudge_ctrl.drag_released.connect(_on_fudge_drag_released.bind(source_door_id, fudge_ctrl))

func _get_fudge_scene_for_type_id(fudge_type_id: String) -> PackedScene:
	# Resolves the authored scene used for one produced/overflow fudge node.
	# Unknown ids fall back to Regular so debug mistakes degrade safely.
	var clean_type_id := String(fudge_type_id).strip_edges().to_lower()
	match clean_type_id:
		GameState.FUDGE_TYPE_SUPER:
			if super_fudge_scene != null:
				return super_fudge_scene
		GameState.FUDGE_TYPE_MEGA:
			if mega_fudge_scene != null:
				return mega_fudge_scene
	return fudge_scene

func _instantiate_fudge_control_for_type_id(fudge_type_id: String, source_door_id: int = -1) -> Control:
	# Spawns one authored fudge variant and immediately attaches the shared
	# runtime bookkeeping that loose/containered fudge depends on later.
	var scene_to_instantiate := _get_fudge_scene_for_type_id(fudge_type_id)
	if scene_to_instantiate == null:
		push_error("Main: no fudge scene is configured for fudge type '%s'." % fudge_type_id)
		return null

	var fudge_ctrl := scene_to_instantiate.instantiate() as Control
	if fudge_ctrl == null:
		push_error("Main: fudge scene for type '%s' did not instance as a Control." % fudge_type_id)
		return null

	_track_fudge_for_animal_runtime(fudge_ctrl)
	_connect_fudge_drag_signals(fudge_ctrl, source_door_id)

	if fudge_ctrl.size == Vector2.ZERO and fudge_ctrl.custom_minimum_size != Vector2.ZERO:
		fudge_ctrl.size = fudge_ctrl.custom_minimum_size

	return fudge_ctrl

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
	# Enforces one-to-one assignment ownership between a fudge and a minion rat.
	# Rebinding either side first clears any previous relationship.
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return

	var existing_minion_rat := _get_assigned_minion_rat_for_fudge(fudge_ctrl)
	var existing_fudge := _get_assigned_fudge_for_minion_rat(minion_rat_ctrl)
	if existing_minion_rat == minion_rat_ctrl and existing_fudge == fudge_ctrl:
		return

	# Minion rats take precedence over wild rats.
	# If a wild rat currently owns this fudge, boot it off before binding the
	# fudge to the minion rat.
	_clear_wild_rat_assignment_for_fudge(fudge_ctrl)
	_clear_minion_rat_assignment_for_fudge(fudge_ctrl)
	_clear_minion_rat_assignment_for_rat(minion_rat_ctrl)

	_fudge_to_minion_rat[fudge_ctrl] = minion_rat_ctrl
	_minion_rat_to_fudge[minion_rat_ctrl] = fudge_ctrl

	if minion_rat_ctrl.has_method("assign_fudge"):
		minion_rat_ctrl.call("assign_fudge", fudge_ctrl)
	_request_minion_rat_overwatch_refresh()

func _clear_minion_rat_assignment_for_fudge(fudge_ctrl: Control) -> void:
	# Clears whichever minion rat currently owns this fudge, if any.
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
	# Clears whichever fudge this minion rat currently owns, if any.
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
	# Full cleanup path for a fudge that should no longer participate in minion-rat
	# selection/tracking (eaten, containered, deleted, etc.).
	_clear_minion_rat_assignment_for_fudge(fudge_ctrl)
	_request_minion_rat_overwatch_refresh()

func _assign_resource_to_minion_rat(resource_ctrl: Control, minion_rat_ctrl: Control) -> void:
	# Enforces one-to-one assignment ownership between a loose resource collectible
	# and a minion rat.
	#
	# This mirrors the minion-fudge ownership model:
	# - one loose resource may belong to at most one minion rat
	# - one minion rat may own at most one loose resource target
	# - rebinding either side first clears any previous relationship
	#
	# Resource ownership is kept world-level in Main on purpose so future
	# overwrite/priority/arbitration rules stay centralized rather than being
	# split across collectible scenes or per-animal scripts.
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
	# the normal transport -> resource -> eat priority ladder.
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
	# state. A minion can be PURSUING while its job is:
	# - eat_fudge
	# - transport_fudge
	# - collect_resource
	#
	# Keeping this separate avoids overloading locomotion state with assignment
	# meaning and gives future overwatch logic one clean source of intent truth.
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

func _assign_fudge_to_trad_animal(fudge_ctrl: Control, trad_animal_ctrl: Control) -> void:
	# Queue-aware trad reservation binding:
	# - one fudge belongs to at most one trad animal
	# - one trad animal keeps only one live contained target at a time
	# - the actor script still receives a single active target: the queue head
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return
	if not _is_fudge_in_container(fudge_ctrl):
		return
	if not _can_trad_animal_reserve_more_fudges(trad_animal_ctrl):
		return

	var existing_trad_animal := _get_assigned_trad_animal_for_fudge(fudge_ctrl)
	if existing_trad_animal == trad_animal_ctrl:
		return

	if existing_trad_animal != null and existing_trad_animal != trad_animal_ctrl:
		return

	_fudge_to_trad_animal[fudge_ctrl] = trad_animal_ctrl
	var queue: Array[Control] = _get_assigned_fudges_for_trad_animal(trad_animal_ctrl)
	if not queue.has(fudge_ctrl):
		queue.append(fudge_ctrl)
	_trad_animal_to_fudges[trad_animal_ctrl] = queue
	_sync_trad_animal_active_target_from_queue(trad_animal_ctrl)
	if _chum_v2_marked_trad_animal == trad_animal_ctrl:
		_clear_chum_v2_marked_trad_animal()

func _clear_trad_animal_assignment_for_fudge(fudge_ctrl: Control) -> void:
	if fudge_ctrl == null:
		return
	if not _fudge_to_trad_animal.has(fudge_ctrl):
		return

	var trad_animal_ctrl := _fudge_to_trad_animal.get(fudge_ctrl, null) as Control
	_fudge_to_trad_animal.erase(fudge_ctrl)

	if trad_animal_ctrl != null and is_instance_valid(trad_animal_ctrl):
		var queue: Array[Control] = _get_assigned_fudges_for_trad_animal(trad_animal_ctrl)
		var idx := queue.find(fudge_ctrl)
		if idx != -1:
			queue.remove_at(idx)
		if queue.is_empty():
			_trad_animal_to_fudges.erase(trad_animal_ctrl)
		else:
			_trad_animal_to_fudges[trad_animal_ctrl] = queue
		_sync_trad_animal_active_target_from_queue(trad_animal_ctrl)

func _clear_trad_animal_assignment_for_rat(trad_animal_ctrl: Control) -> void:
	if trad_animal_ctrl == null:
		return
	if not _trad_animal_to_fudges.has(trad_animal_ctrl):
		return

	var queue: Array[Control] = _get_assigned_fudges_for_trad_animal(trad_animal_ctrl)
	_trad_animal_to_fudges.erase(trad_animal_ctrl)
	for fudge_ctrl in queue:
		if fudge_ctrl != null and _fudge_to_trad_animal.get(fudge_ctrl, null) == trad_animal_ctrl:
			_fudge_to_trad_animal.erase(fudge_ctrl)
	_sync_trad_animal_active_target_from_queue(trad_animal_ctrl)

func _get_assigned_trad_animal_for_fudge(fudge_ctrl: Control) -> Control:
	if fudge_ctrl == null:
		return null
	var trad_animal_ctrl := _fudge_to_trad_animal.get(fudge_ctrl, null) as Control
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return null
	return trad_animal_ctrl

func _has_trad_animal_assignment_for_fudge(fudge_ctrl: Control) -> bool:
	return _get_assigned_trad_animal_for_fudge(fudge_ctrl) != null

func _clear_trad_animal_tracking_for_fudge(fudge_ctrl: Control) -> void:
	_clear_trad_animal_assignment_for_fudge(fudge_ctrl)
	_sync_trad_animal_container_fudge_assignments()

func _assign_fudge_to_wild_rat(fudge_ctrl: Control, wild_rat_ctrl: Control) -> void:
	# Enforces one-to-one assignment ownership between a fudge and a wild rat.
	# Rebinding either side first clears any previous relationship.
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return
	if _has_minion_rat_assignment_for_fudge(fudge_ctrl):
		return
	if _is_fudge_claimable_by_available_minion_now(fudge_ctrl):
		return

	var existing_wild_rat := _get_assigned_wild_rat_for_fudge(fudge_ctrl)
	var existing_fudge := _get_assigned_fudge_for_wild_rat(wild_rat_ctrl)
	if existing_wild_rat == wild_rat_ctrl and existing_fudge == fudge_ctrl:
		return

	_clear_wild_rat_assignment_for_fudge(fudge_ctrl)
	_clear_wild_rat_assignment_for_rat(wild_rat_ctrl)

	_fudge_to_wild_rat[fudge_ctrl] = wild_rat_ctrl
	_wild_rat_to_fudge[wild_rat_ctrl] = fudge_ctrl

	if wild_rat_ctrl.has_method("assign_fudge"):
		wild_rat_ctrl.call("assign_fudge", fudge_ctrl)

func _clear_wild_rat_assignment_for_fudge(fudge_ctrl: Control) -> void:
	# Clears whichever wild rat currently owns this fudge, if any.
	if fudge_ctrl == null:
		return
	if not _fudge_to_wild_rat.has(fudge_ctrl):
		return

	var wild_rat_ctrl := _fudge_to_wild_rat.get(fudge_ctrl, null) as Control
	_fudge_to_wild_rat.erase(fudge_ctrl)

	if wild_rat_ctrl != null and _wild_rat_to_fudge.get(wild_rat_ctrl, null) == fudge_ctrl:
		_wild_rat_to_fudge.erase(wild_rat_ctrl)
		_clear_remembered_rat_fudge_face_left(_wild_rat_fudge_face_left, wild_rat_ctrl)

	if wild_rat_ctrl != null and is_instance_valid(wild_rat_ctrl) and wild_rat_ctrl.has_method("clear_assigned_fudge"):
		wild_rat_ctrl.call("clear_assigned_fudge")

func _clear_wild_rat_assignment_for_rat(wild_rat_ctrl: Control) -> void:
	# Clears whichever fudge this wild rat currently owns, if any.
	if wild_rat_ctrl == null:
		return
	if not _wild_rat_to_fudge.has(wild_rat_ctrl):
		return

	var fudge_ctrl := _wild_rat_to_fudge.get(wild_rat_ctrl, null) as Control
	_wild_rat_to_fudge.erase(wild_rat_ctrl)
	_clear_remembered_rat_fudge_face_left(_wild_rat_fudge_face_left, wild_rat_ctrl)

	if fudge_ctrl != null and _fudge_to_wild_rat.get(fudge_ctrl, null) == wild_rat_ctrl:
		_fudge_to_wild_rat.erase(fudge_ctrl)

	if wild_rat_ctrl != null and is_instance_valid(wild_rat_ctrl) and wild_rat_ctrl.has_method("clear_assigned_fudge"):
		wild_rat_ctrl.call("clear_assigned_fudge")

func _get_assigned_wild_rat_for_fudge(fudge_ctrl: Control) -> Control:
	if fudge_ctrl == null:
		return null
	var wild_rat_ctrl := _fudge_to_wild_rat.get(fudge_ctrl, null) as Control
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return null
	return wild_rat_ctrl

func _get_assigned_fudge_for_wild_rat(wild_rat_ctrl: Control) -> Control:
	if wild_rat_ctrl == null:
		return null
	var fudge_ctrl := _wild_rat_to_fudge.get(wild_rat_ctrl, null) as Control
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return null
	return fudge_ctrl

func _has_wild_rat_assignment_for_fudge(fudge_ctrl: Control) -> bool:
	return _get_assigned_wild_rat_for_fudge(fudge_ctrl) != null

func _get_unattended_wild_rat_seconds_for_fudge(fudge_ctrl: Control) -> float:
	if fudge_ctrl == null:
		return 0.0
	return float(_unattended_fudge_elapsed_seconds.get(fudge_ctrl, 0.0))

func _set_unattended_wild_rat_seconds_for_fudge(fudge_ctrl: Control, seconds: float) -> void:
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return
	_unattended_fudge_elapsed_seconds[fudge_ctrl] = maxf(0.0, seconds)

func _add_unattended_wild_rat_seconds_for_fudge(fudge_ctrl: Control, delta: float) -> float:
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return 0.0
	var next_seconds: float = _get_unattended_wild_rat_seconds_for_fudge(fudge_ctrl) + maxf(0.0, delta)
	_unattended_fudge_elapsed_seconds[fudge_ctrl] = next_seconds
	return next_seconds

func _clear_unattended_wild_rat_timer_for_fudge(fudge_ctrl: Control) -> void:
	if fudge_ctrl == null:
		return
	_unattended_fudge_elapsed_seconds.erase(fudge_ctrl)

func _clear_wild_rat_tracking_for_fudge(fudge_ctrl: Control) -> void:
	# Full cleanup path for a fudge that should no longer participate in wild-rat
	# selection/tracking (eaten, containered, deleted, etc.).
	_clear_unattended_wild_rat_timer_for_fudge(fudge_ctrl)
	_clear_wild_rat_assignment_for_fudge(fudge_ctrl)

func _prune_invalid_wild_rat_runtime_state() -> void:
	# Defensive cleanup so central registries cannot retain dead refs if objects
	# are freed through alternate code paths.
	for i in range(_wild_rats.size() - 1, -1, -1):
		var wild_rat_ctrl := _wild_rats[i] as Control
		if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
			_wild_rats.remove_at(i)

	var stale_fudge_keys: Array = []
	for fudge_ctrl in _fudge_to_wild_rat.keys():
		var wild_rat_ctrl := _fudge_to_wild_rat.get(fudge_ctrl, null) as Control
		if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
			stale_fudge_keys.append(fudge_ctrl)
			continue
		if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
			stale_fudge_keys.append(fudge_ctrl)
			continue
		if _wild_rat_to_fudge.get(wild_rat_ctrl, null) != fudge_ctrl:
			stale_fudge_keys.append(fudge_ctrl)
	for fudge_ctrl in stale_fudge_keys:
		_fudge_to_wild_rat.erase(fudge_ctrl)

	var stale_wild_rat_keys: Array = []
	for wild_rat_ctrl in _wild_rat_to_fudge.keys():
		var fudge_ctrl := _wild_rat_to_fudge.get(wild_rat_ctrl, null) as Control
		if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
			stale_wild_rat_keys.append(wild_rat_ctrl)
			continue
		if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
			stale_wild_rat_keys.append(wild_rat_ctrl)
			continue
		if _fudge_to_wild_rat.get(fudge_ctrl, null) != wild_rat_ctrl:
			stale_wild_rat_keys.append(wild_rat_ctrl)
	for wild_rat_ctrl in stale_wild_rat_keys:
		_wild_rat_to_fudge.erase(wild_rat_ctrl)

	var stale_timer_keys: Array = []
	for fudge_ctrl in _unattended_fudge_elapsed_seconds.keys():
		if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
			stale_timer_keys.append(fudge_ctrl)
			continue
		if _is_fudge_in_container(fudge_ctrl):
			stale_timer_keys.append(fudge_ctrl)
	for fudge_ctrl in stale_timer_keys:
		_unattended_fudge_elapsed_seconds.erase(fudge_ctrl)

func _prune_invalid_minion_rat_runtime_state() -> void:
	# Defensive cleanup so minion-rat runtime registries cannot retain dead refs
	# if objects are freed through alternate code paths.
	#
	# This is the main consistency sweep for minion bookkeeping.
	# It keeps the following structures aligned with reality:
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

func _prune_invalid_trad_animal_runtime_state() -> void:
	# Defensive cleanup so trad-animal runtime registries cannot retain dead refs
	# if objects are freed through alternate code paths.
	for i in range(_trad_animals.size() - 1, -1, -1):
		var trad_animal_ctrl := _trad_animals[i] as Control
		if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
			_trad_animals.remove_at(i)

	var stale_fudge_keys: Array = []
	for fudge_ctrl in _fudge_to_trad_animal.keys():
		var trad_animal_ctrl := _fudge_to_trad_animal.get(fudge_ctrl, null) as Control
		if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
			stale_fudge_keys.append(fudge_ctrl)
			continue
		if not _is_fudge_in_container(fudge_ctrl):
			stale_fudge_keys.append(fudge_ctrl)
			continue
		if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
			stale_fudge_keys.append(fudge_ctrl)
			continue
		var queue: Array[Control] = _get_assigned_fudges_for_trad_animal(trad_animal_ctrl)
		if not queue.has(fudge_ctrl):
			stale_fudge_keys.append(fudge_ctrl)
	for fudge_ctrl in stale_fudge_keys:
		_fudge_to_trad_animal.erase(fudge_ctrl)

	var stale_trad_keys: Array = []
	for trad_animal_ctrl in _trad_animal_to_fudges.keys():
		if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
			stale_trad_keys.append(trad_animal_ctrl)
			continue
		var clean_queue: Array[Control] = []
		var raw_queue: Variant = _trad_animal_to_fudges.get(trad_animal_ctrl, [])
		if raw_queue is Array:
			for item in raw_queue:
				var fudge_ctrl := item as Control
				if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
					continue
				if not _is_fudge_in_container(fudge_ctrl):
					continue
				if _fudge_to_trad_animal.get(fudge_ctrl, null) != trad_animal_ctrl:
					continue
				if clean_queue.has(fudge_ctrl):
					continue
				clean_queue.append(fudge_ctrl)
		if clean_queue.is_empty():
			stale_trad_keys.append(trad_animal_ctrl)
		else:
			_trad_animal_to_fudges[trad_animal_ctrl] = clean_queue
	for trad_animal_ctrl in stale_trad_keys:
		_trad_animal_to_fudges.erase(trad_animal_ctrl)

	var stale_capacity_keys: Array = []
	for trad_animal_ctrl in _trad_animal_remaining_consumption_capacity.keys():
		if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
			stale_capacity_keys.append(trad_animal_ctrl)
	for trad_animal_ctrl in stale_capacity_keys:
		_trad_animal_remaining_consumption_capacity.erase(trad_animal_ctrl)

	var stale_species_keys: Array = []
	for trad_animal_ctrl in _trad_animal_species_id.keys():
		if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
			stale_species_keys.append(trad_animal_ctrl)
	for trad_animal_ctrl in stale_species_keys:
		_trad_animal_species_id.erase(trad_animal_ctrl)

	var stale_variant_keys: Array = []
	for trad_animal_ctrl in _trad_animal_variant_id.keys():
		if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
			stale_variant_keys.append(trad_animal_ctrl)
	for trad_animal_ctrl in stale_variant_keys:
		_trad_animal_variant_id.erase(trad_animal_ctrl)

	var stale_home_side_keys: Array = []
	for trad_animal_ctrl in _trad_animal_home_side.keys():
		if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
			stale_home_side_keys.append(trad_animal_ctrl)
	for trad_animal_ctrl in stale_home_side_keys:
		_trad_animal_home_side.erase(trad_animal_ctrl)

	var stale_feed_side_keys: Array = []
	for trad_animal_ctrl in _trad_animal_assigned_feed_side.keys():
		if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
			stale_feed_side_keys.append(trad_animal_ctrl)
	for trad_animal_ctrl in stale_feed_side_keys:
		_trad_animal_assigned_feed_side.erase(trad_animal_ctrl)

	var stale_slot_keys: Array = []
	for trad_animal_ctrl in _trad_animal_container_feed_slot.keys():
		if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
			stale_slot_keys.append(trad_animal_ctrl)
			continue

		var slot_info_v: Variant = _trad_animal_container_feed_slot.get(trad_animal_ctrl, {})
		if not (slot_info_v is Dictionary):
			stale_slot_keys.append(trad_animal_ctrl)
			continue

		var slot_info: Dictionary = slot_info_v
		var slot_side: String = String(slot_info.get("side", "")).strip_edges()
		var home_side: String = _get_trad_animal_home_side(trad_animal_ctrl)
		var assigned_fudge := _get_assigned_fudge_for_trad_animal(trad_animal_ctrl)
		var state: int = _get_actor_state(trad_animal_ctrl, TRAD_ANIMAL_STATE_IDLE)

		if slot_side == "":
			stale_slot_keys.append(trad_animal_ctrl)
			continue
		if slot_side != home_side:
			stale_slot_keys.append(trad_animal_ctrl)
			continue
		if not slot_info.has("target_pos") or not slot_info.has("rect"):
			stale_slot_keys.append(trad_animal_ctrl)
			continue
		if assigned_fudge == null or not is_instance_valid(assigned_fudge) or not _is_fudge_in_container(assigned_fudge):
			stale_slot_keys.append(trad_animal_ctrl)
			continue
		if state != TRAD_ANIMAL_STATE_PURSUING and state != TRAD_ANIMAL_STATE_EATING:
			stale_slot_keys.append(trad_animal_ctrl)
	for trad_animal_ctrl in stale_slot_keys:
		_trad_animal_container_feed_slot.erase(trad_animal_ctrl)
		_trad_animal_assigned_feed_side.erase(trad_animal_ctrl)

	var stale_center_waypoint_keys: Array = []
	for trad_animal_ctrl in _trad_animal_center_waypoints_remaining.keys():
		if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
			stale_center_waypoint_keys.append(trad_animal_ctrl)
	for trad_animal_ctrl in stale_center_waypoint_keys:
		_trad_animal_center_waypoints_remaining.erase(trad_animal_ctrl)

	_trad_animals_by_home_side = {
		"left": [],
		"right": [],
		"center": [],
	}
	# Defensive rebuild note:
	# center is not a legal authored home side for trad animals.
	# The center bucket remains here only as a tolerant cleanup/debug bucket while
	# the trad-animal system is still being assembled in stages.
	for trad_animal_ctrl in _trad_animals:
		if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
			continue
		var home_side: String = String(_trad_animal_home_side.get(trad_animal_ctrl, ""))
		if home_side == "":
			continue
		if not _trad_animals_by_home_side.has(home_side):
			_trad_animals_by_home_side[home_side] = []
		var bucket: Array = _trad_animals_by_home_side[home_side]
		if not bucket.has(trad_animal_ctrl):
			bucket.append(trad_animal_ctrl)

func _wild_rats_line() -> String:
	if _wild_rats.is_empty():
		return "Wild_Rats = (none)"

	var parts: Array[String] = []
	for wild_rat_ctrl in _wild_rats:
		if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
			continue
		parts.append(wild_rat_ctrl.name)
	if parts.is_empty():
		return "Wild_Rats = (none)"
	return "Wild_Rats = " + ", ".join(parts)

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

func _wild_rat_assignments_line() -> String:
	if _wild_rat_to_fudge.is_empty():
		return "Wild_Rat_Assignments = (none)"

	var parts: Array[String] = []
	for wild_rat_ctrl in _wild_rat_to_fudge.keys():
		var fudge_ctrl := _wild_rat_to_fudge.get(wild_rat_ctrl, null) as Control
		if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
			continue
		if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
			continue
		parts.append("%s->%s" % [wild_rat_ctrl.name, fudge_ctrl.name])
	if parts.is_empty():
		return "Wild_Rat_Assignments = (none)"
	return "Wild_Rat_Assignments = " + ", ".join(parts)

func _trad_animal_assignments_line() -> String:
	if _trad_animals.is_empty():
		return "Trad_Assignments = (none)"

	var parts: Array[String] = []
	for trad_animal_ctrl in _trad_animals:
		if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
			continue
		var queue: Array[Control] = _get_assigned_fudges_for_trad_animal(trad_animal_ctrl)
		if queue.is_empty():
			continue
		var fudge_names: Array[String] = []
		for fudge_ctrl in queue:
			if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
				continue
			fudge_names.append(fudge_ctrl.name)
		if fudge_names.is_empty():
			continue
		parts.append("%s->[%s]" % [trad_animal_ctrl.name, ", ".join(fudge_names)])
	if parts.is_empty():
		return "Trad_Assignments = (none)"
	return "Trad_Assignments = " + ", ".join(parts)
 

func _wild_rat_unattended_timer_count_line() -> String:
	return "Wild_Rat_Unattended_Tracked = %d" % _unattended_fudge_elapsed_seconds.size()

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

func _can_wild_rat_target_fudge(fudge_ctrl: Control) -> bool:
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return false
	if fudge_ctrl.has_method("can_wild_rat_target"):
		return bool(fudge_ctrl.call("can_wild_rat_target"))
	return true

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

func _is_fudge_eligible_for_wild_rat_spawn(fudge_ctrl: Control) -> bool:
	# Wild-rat spawn eligibility:
	# - real loose fudge in the feeding area
	# - landed in SpawnLayer
	# - not containered
	# - not being tween-moved
	# - not already reserved for minion-rat priority
	# - not already assigned to a wild rat
	if not _is_loose_fudge_ctrl_for_animal_runtime(fudge_ctrl):
		return false
	if not _can_wild_rat_target_fudge(fudge_ctrl):
		return false
	if _is_fudge_in_container(fudge_ctrl):
		return false
	if fudge_ctrl.get_parent() != spawn_layer:
		return false
	if _feeding_in_motion.has(fudge_ctrl) and bool(_feeding_in_motion[fudge_ctrl]) == true:
		return false
	if not _is_control_fully_inside_feeding_area(fudge_ctrl):
		return false
	if _has_minion_rat_assignment_for_fudge(fudge_ctrl):
		return false
	if _is_fudge_claimable_by_available_minion_now(fudge_ctrl):
		return false
	if _has_wild_rat_assignment_for_fudge(fudge_ctrl):
		return false
	return true

func _get_wild_rat_spawn_candidate_fudges() -> Array[Control]:
	# Returns all currently eligible loose fudges that should be accumulating
	# unattended time toward wild-rat spawning.
	var fudges: Array[Control] = []
	for ctrl in _feeding_occupants:
		var fudge_ctrl := ctrl as Control
		if not _is_fudge_eligible_for_wild_rat_spawn(fudge_ctrl):
			continue
		fudges.append(fudge_ctrl)
	return fudges

func _update_unattended_wild_rat_fudge_runtime(delta: float) -> void:
	# Real-time unattended-fudge accumulation.
	# This decides when an eligible loose fudge should spawn and receive a wild rat.
	if delta <= 0.0:
		return

	var threshold_seconds: float = GameState.get_wild_rat_fudge_spawn_seconds()
	var eligible_fudges := _get_wild_rat_spawn_candidate_fudges()
	var eligible_lookup: Dictionary = {}

	for fudge_ctrl in eligible_fudges:
		eligible_lookup[fudge_ctrl] = true

		# If the fudge already has a rat, it should not keep accumulating time.
		if _has_wild_rat_assignment_for_fudge(fudge_ctrl):
			_clear_unattended_wild_rat_timer_for_fudge(fudge_ctrl)
			continue

		var unattended_seconds := _add_unattended_wild_rat_seconds_for_fudge(fudge_ctrl, delta)
		if unattended_seconds < threshold_seconds:
			continue

		if _spawn_and_assign_wild_rat_for_fudge(fudge_ctrl):
			_clear_unattended_wild_rat_timer_for_fudge(fudge_ctrl)

	# Any tracked fudge that is no longer eligible should immediately stop
	# accumulating unattended time.
	var stale_timer_keys: Array = []
	for tracked_fudge in _unattended_fudge_elapsed_seconds.keys():
		if tracked_fudge == null or not is_instance_valid(tracked_fudge):
			stale_timer_keys.append(tracked_fudge)
			continue
		if not eligible_lookup.has(tracked_fudge):
			stale_timer_keys.append(tracked_fudge)
			continue
		if _has_wild_rat_assignment_for_fudge(tracked_fudge):
			stale_timer_keys.append(tracked_fudge)
	for tracked_fudge in stale_timer_keys:
		_unattended_fudge_elapsed_seconds.erase(tracked_fudge)

func _spawn_and_assign_wild_rat_for_fudge(fudge_ctrl: Control) -> bool:
	# Creates one wild-rat instance, registers it, and binds it to the provided fudge.
	if not _is_fudge_eligible_for_wild_rat_spawn(fudge_ctrl):
		return false
	if wild_rat_scene == null:
		push_warning("Main: wild_rat_scene is not set on the Main node.")
		return false
	if animal_layer == null or not is_instance_valid(animal_layer):
		push_warning("Main: AnimalLayer is missing; cannot spawn wild rats.")
		return false
	if _has_minion_rat_assignment_for_fudge(fudge_ctrl):
		return false
	if _is_fudge_claimable_by_available_minion_now(fudge_ctrl):
		return false
	if _has_wild_rat_assignment_for_fudge(fudge_ctrl):
		return false

	var wild_rat := wild_rat_scene.instantiate()
	var wild_rat_ctrl := wild_rat as Control
	if wild_rat_ctrl == null:
		push_error("Main: wild_rat_scene did not instance as a Control.")
		return false

	animal_layer.add_child(wild_rat_ctrl)
	wild_rat_ctrl.name = "WildRat_%d" % wild_rat_ctrl.get_instance_id()
	_begin_actor_edge_entry(
		wild_rat_ctrl,
		WILD_RAT_STATE_ENTERING,
		ANIMAL_EDGE_OUTSIDE_PX,
		Vector2(72.0, 36.0)
	)

	_register_wild_rat(wild_rat_ctrl)
	_assign_fudge_to_wild_rat(fudge_ctrl, wild_rat_ctrl)
	return true

func _spawn_one_minion_rat(subtype_id: String = MINION_RAT_SUBTYPE_STANDARD) -> bool:
	# Creates one minion-rat instance, applies its runtime subtype presentation,
	# starts edge entry, and registers it with the shared live-animal registry.
	if minion_rat_scene == null:
		push_warning("Main: minion_rat_scene is not set on the Main node.")
		return false
	if animal_layer == null or not is_instance_valid(animal_layer):
		push_warning("Main: AnimalLayer is missing; cannot spawn minion rats.")
		return false

	var minion_rat := minion_rat_scene.instantiate()
	var minion_rat_ctrl := minion_rat as Control
	if minion_rat_ctrl == null:
		push_error("Main: minion_rat_scene did not instance as a Control.")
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

func _wild_rat_eligible_fudges_line() -> String:
	return "Wild_Rat_Eligible_Fudges = %d" % _get_wild_rat_spawn_candidate_fudges().size()

func _get_actor_size(actor_ctrl: Control, fallback_size: Vector2 = Vector2(72.0, 36.0)) -> Vector2:
	if actor_ctrl == null or not is_instance_valid(actor_ctrl):
		return fallback_size

	var actor_size := actor_ctrl.size
	if actor_size == Vector2.ZERO and actor_ctrl.custom_minimum_size != Vector2.ZERO:
		actor_size = actor_ctrl.custom_minimum_size
	if actor_size == Vector2.ZERO:
		actor_size = fallback_size
	return actor_size

# --- Shared animal movement architecture ---
# These helpers own the movement patterns that are shared by wild rats, minion
# rats, and future animals:
# - entering from a feeding-area edge
# - wandering within the feeding area
# - exiting toward the nearest feeding-area edge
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
			# FeedingGuides currently returns rects in this order:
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

func _get_wild_rat_move_speed_px_per_second(_wild_rat_ctrl: Control) -> float:
	return GameState.get_rat_move_speed_px_per_second()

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

func _get_trad_animal_move_speed_px_per_second(trad_animal_ctrl: Control) -> float:
	return GameState.get_trad_animal_move_speed_px_per_second_for_variant(
		_get_trad_animal_species_id(trad_animal_ctrl),
		_get_trad_animal_variant_id(trad_animal_ctrl)
	)

func _get_trad_animal_size(trad_animal_ctrl: Control) -> Vector2:
	# Trad-animal size is now authored in GameState per species + variant.
	var authored_size := GameState.get_trad_animal_size_for_variant(
		_get_trad_animal_species_id(trad_animal_ctrl),
		_get_trad_animal_variant_id(trad_animal_ctrl)
	)
	return _get_actor_size(trad_animal_ctrl, authored_size)

func _begin_trad_animal_home_side_entry(trad_animal_ctrl: Control, home_side: String) -> void:
	# Generic trad-animal home-side entry:
	# the animal comes in from its authored home edge and keeps that side as home.
	var trad_size: Vector2 = _get_trad_animal_size(trad_animal_ctrl)
	_begin_actor_edge_entry_from_side(
		trad_animal_ctrl,
		TRAD_ANIMAL_STATE_ENTERING,
		home_side,
		ANIMAL_EDGE_OUTSIDE_PX,
		trad_size
	)

func _begin_trad_animal_home_side_exit(trad_animal_ctrl: Control) -> void:
	# Generic trad-animal home-side exit:
	# the animal leaves through its authored home edge, not via a nearest-edge shortcut.
	var home_side: String = _get_trad_animal_home_side(trad_animal_ctrl)
	if home_side == "":
		home_side = TRAD_HOME_SIDE_LEFT
	var trad_size: Vector2 = _get_trad_animal_size(trad_animal_ctrl)
	_begin_actor_exit_via_side(
		trad_animal_ctrl,
		TRAD_ANIMAL_STATE_EXITING,
		home_side,
		ANIMAL_EDGE_OUTSIDE_PX,
		trad_size
	)

func _choose_new_trad_animal_home_side_wander_route(trad_animal_ctrl: Control) -> void:
	# Trad-animal wandering policy:
	# - normal wandering stays on the animal's authored home side (left or right)
	# - sometimes the animal temporarily wanders into center
	# - after a small authored number of center targets, it returns to home-side wandering
	#
	# IMPORTANT:
	# center is only a temporary excursion target band
	# center is not a legal home side
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return

	var home_side: String = _get_trad_animal_home_side(trad_animal_ctrl)
	if home_side == "":
		home_side = TRAD_HOME_SIDE_LEFT

	var trad_size: Vector2 = _get_trad_animal_size(trad_animal_ctrl)
	var center_waypoints_remaining: int = _get_trad_animal_center_waypoints_remaining(trad_animal_ctrl)
	if center_waypoints_remaining <= 0 and _rng.randf() < GameState.get_trad_animal_center_wander_chance():
		center_waypoints_remaining = _rng.randi_range(
			GameState.get_trad_animal_center_waypoints_min(),
			GameState.get_trad_animal_center_waypoints_max()
		)
		_set_trad_animal_center_waypoints_remaining(trad_animal_ctrl, center_waypoints_remaining)

	var target_pos := Vector2.ZERO
	if center_waypoints_remaining > 0:
		target_pos = _get_random_center_feeding_pos_for_actor(trad_animal_ctrl, trad_size)
		_set_trad_animal_center_waypoints_remaining(trad_animal_ctrl, center_waypoints_remaining - 1)
	else:
		target_pos = _get_random_feeding_pos_for_actor_on_side(
			trad_animal_ctrl,
			home_side,
			trad_size
		)

	var route := _build_actor_route_to_pos(trad_animal_ctrl, target_pos, trad_size)

	var pause_chance: float = ANIMAL_WANDER_PAUSE_CHANCE_ON_RETARGET
	if _get_actor_state(trad_animal_ctrl, TRAD_ANIMAL_STATE_WANDERING) != TRAD_ANIMAL_STATE_WANDERING:
		pause_chance = ANIMAL_WANDER_PAUSE_CHANCE_ON_ENTER
	var pause_seconds: float = 0.0
	if _rng.randf() < pause_chance:
		pause_seconds = _get_random_animal_wander_pause_seconds()

	if trad_animal_ctrl.has_method("set_wander_target_global"):
		trad_animal_ctrl.call("set_wander_target_global", target_pos)
	if trad_animal_ctrl.has_method("set_wander_retarget_remaining_seconds"):
		trad_animal_ctrl.call("set_wander_retarget_remaining_seconds", _get_random_animal_wander_interval_seconds())
	if trad_animal_ctrl.has_method("set_wander_pause_remaining_seconds"):
		trad_animal_ctrl.call("set_wander_pause_remaining_seconds", pause_seconds)
	_set_actor_route_waypoints(trad_animal_ctrl, route)
	_set_actor_state(trad_animal_ctrl, TRAD_ANIMAL_STATE_WANDERING)

func _on_trad_animal_enter_finished(trad_animal_ctrl: Control) -> void:
	# After edge entry completes, trad animals always begin from their normal
	# home-side wandering flow. If they already have a contained-fudge target,
	# the species runtime will interrupt wandering on the next update tick and
	# move them into pursuit / staging / feed-slot behavior.
	_choose_new_trad_animal_home_side_wander_route(trad_animal_ctrl)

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

func _get_wild_rat_size(wild_rat_ctrl: Control) -> Vector2:
	return _get_actor_size(wild_rat_ctrl, Vector2(72.0, 36.0))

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

func _get_wild_rat_state(wild_rat_ctrl: Control) -> int:
	return _get_actor_state(wild_rat_ctrl, WILD_RAT_STATE_IDLE)

func _set_wild_rat_state(wild_rat_ctrl: Control, state: int) -> void:
	_set_actor_state(wild_rat_ctrl, state)

func _is_fudge_pursuable_for_wild_rat(fudge_ctrl: Control) -> bool:
	# Pursuable means:
	# - still a loose fudge
	# - still exists in the feeding area
	# - not in a container
	# - not currently being tween-moved back into place
	if not _is_loose_fudge_ctrl_for_animal_runtime(fudge_ctrl):
		return false
	if not _can_wild_rat_target_fudge(fudge_ctrl):
		return false
	if _is_fudge_in_container(fudge_ctrl):
		return false
	if fudge_ctrl.get_parent() != spawn_layer:
		return false
	if _feeding_in_motion.has(fudge_ctrl) and bool(_feeding_in_motion[fudge_ctrl]) == true:
		return false
	if not _is_control_fully_inside_feeding_area(fudge_ctrl):
		return false
	return true

func _is_fudge_pursuable_for_minion_rat(fudge_ctrl: Control) -> bool:
	# Pursuable for a minion rat means:
	# - still a loose fudge
	# - still exists in the feeding area
	# - not in a container
	# - not currently being tween-moved
	# - not currently being carried
	# - not currently targeted by another minion rat
	#
	# Wild-rat ownership does NOT disqualify the fudge here, because minion rats
	# can take precedence and eject a wild rat from that assignment.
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
	# "Available for minion assignment" means:
	# - physically pursuable by a minion rat right now
	# - not already assigned to some OTHER minion rat
	#
	# Wild-rat ownership does not block availability, because minion rats can
	# preempt wild-rat assignments.
	if not _is_fudge_pursuable_for_minion_rat(fudge_ctrl):
		return false

	var assigned_minion_rat := _get_assigned_minion_rat_for_fudge(fudge_ctrl)
	if assigned_minion_rat != null and assigned_minion_rat != requesting_minion_rat_ctrl:
		return false
	if requesting_minion_rat_ctrl != null and not _can_minion_rat_reach_target_control(requesting_minion_rat_ctrl, fudge_ctrl):
		return false
	return true

func _is_minion_rat_available_for_new_fudge_claim(minion_rat_ctrl: Control) -> bool:
	# "Available for a new claim" means:
	# - the minion exists
	# - the minion currently has no assigned fudge
	# - the minion is already inside the feeding area
	#
	# This helper deliberately reflects the intended minion-priority policy:
	# fresh loose fudge should belong to minions before wild rats, regardless of
	# whether the minion will eventually eat or collect it.
	#
	# Important nuance:
	# This helper is only about "can this minion reserve fresh loose fudge right
	# now?" It intentionally checks fudge assignment only. A minion that is busy
	# with a resource job has no assigned fudge, so it does not count as free for
	# fresh fudge-claim priority until overwatch actually makes it claim one.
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
	# A fudge is reserved for minion priority if:
	# - it is already assigned to a minion rat, or
	# - at least one currently available unassigned minion rat would choose it
	#   as its best target right now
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
	# Step 2.6 helper:
	# Answers whether this loose fudge is a valid eat target for the requesting
	# minion rat. This is intentionally selection-only and performs no mutation.
	if not _can_minion_eat_fudge(fudge_ctrl):
		return false
	return _is_fudge_available_for_minion_rat_assignment(fudge_ctrl, requesting_minion_rat_ctrl)

func _is_loose_fudge_eligible_for_minion_rat_transport_assignment(
	fudge_ctrl: Control,
	requesting_minion_rat_ctrl: Control = null
) -> bool:
	# Step 2.6 helper:
	# Answers whether this loose fudge is a valid transport candidate.
	#
	# Container-room reservation is intentionally NOT duplicated here; that
	# question is answered centrally by _can_minion_rat_collect_into_active_container_now().
	if not _can_minion_rat_transport_fudge(requesting_minion_rat_ctrl, fudge_ctrl):
		return false
	return _is_fudge_available_for_minion_rat_assignment(fudge_ctrl, requesting_minion_rat_ctrl)

func _is_resource_collectible_eligible_for_minion_rat_assignment(
	resource_ctrl: Control,
	requesting_minion_rat_ctrl: Control = null
) -> bool:
	# Step 2.6 helper:
	# Answers whether this loose resource collectible is a valid pickup target.
	# Eligibility means:
	# - valid live control
	# - landed in SpawnLayer / registered as a feeding occupant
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
	# Step 2.6 helper:
	# Returns the nearest currently eligible loose fudge for eat behavior.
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
	# Step 2.6 helper:
	# Returns the nearest currently eligible loose fudge for transport behavior.
	# If the active container has no reservable room, transport selection should
	# immediately return null.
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
	# Step 2.6 helper:
	# Returns the nearest currently eligible loose resource collectible whose
	# wallet can currently accept it.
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

func _build_wild_rat_route_to_pos(wild_rat_ctrl: Control, target_pos: Vector2) -> Array[Vector2]:
	return _build_actor_route_to_pos(wild_rat_ctrl, target_pos, Vector2(72.0, 36.0))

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
	# target rect. Larger rats use this so they only claim passive objects they
	# can actually reach without leaving the feeding area.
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
	# anchor point inside the target rect. Minion rats use this to line up their
	# visible mouth with fudge instead of relying on whole-rect overlap.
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
	# Narrows rat/fudge contact to a bite strip: centered vertically within the
	# middle 25% of the fudge, and 5% in from the edge the rat is approaching.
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
	# Carried fudge uses the same side-specific bite point as loose-fudge
	# interaction so the fudge can visually swap sides when a rat turns.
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
	# Keeps the rat on the chosen side of the fudge while its mouth lines up with
	# that side's bite strip, so the body stays outside instead of drifting in.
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

func _should_wild_rat_face_left_for_target(wild_rat_ctrl: Control, target_ctrl: Control) -> bool:
	# Fallback guess for which side of the fudge a wild rat should approach when
	# the current sprite-facing alone does not already determine a bite side.
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return true
	if target_ctrl == null or not is_instance_valid(target_ctrl):
		if wild_rat_ctrl.has_method("is_facing_left"):
			return bool(wild_rat_ctrl.call("is_facing_left"))
		return true

	var target_center_x: float = target_ctrl.get_global_rect().get_center().x
	var rat_center_x: float = wild_rat_ctrl.get_global_rect().get_center().x
	if absf(target_center_x - rat_center_x) <= 0.001 and wild_rat_ctrl.has_method("is_facing_left"):
		return bool(wild_rat_ctrl.call("is_facing_left"))
	return target_center_x < rat_center_x

func _should_minion_rat_face_left_for_target(minion_rat_ctrl: Control, target_ctrl: Control) -> bool:
	# Fallback guess for which side of the fudge a minion should approach when
	# the current sprite-facing alone does not already determine a bite side.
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
	# Optional facing override lets pursuit/range logic query the mouth position
	# for the orientation the rat should use against a specific fudge target,
	# even before the sprite has visibly flipped there.
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return Vector2.ZERO
	if face_left_override != null and minion_rat_ctrl.has_method("get_mouth_anchor_global_for_facing"):
		return Vector2(minion_rat_ctrl.call("get_mouth_anchor_global_for_facing", bool(face_left_override)))
	if minion_rat_ctrl.has_method("get_mouth_anchor_global"):
		return Vector2(minion_rat_ctrl.call("get_mouth_anchor_global"))
	return minion_rat_ctrl.global_position

func _get_wild_rat_mouth_anchor_global(wild_rat_ctrl: Control, face_left_override: Variant = null) -> Vector2:
	# Optional facing override lets wild-rat pursuit/range query the mouth
	# position for the orientation the rat should use against its target fudge.
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return Vector2.ZERO
	if face_left_override != null and wild_rat_ctrl.has_method("get_mouth_anchor_global_for_facing"):
		return Vector2(wild_rat_ctrl.call("get_mouth_anchor_global_for_facing", bool(face_left_override)))
	if wild_rat_ctrl.has_method("get_mouth_anchor_global"):
		return Vector2(wild_rat_ctrl.call("get_mouth_anchor_global"))
	return wild_rat_ctrl.global_position

func _get_fudge_carry_anchor_global(carrier_ctrl: Control) -> Vector2:
	if carrier_ctrl == null or not is_instance_valid(carrier_ctrl):
		return Vector2.ZERO
	if carrier_ctrl.has_method("get_mouth_anchor_global"):
		return Vector2(carrier_ctrl.call("get_mouth_anchor_global"))
	return carrier_ctrl.global_position

func _get_dynamic_rat_fudge_carry_anchor_offset(fudge_ctrl: Control, carrier_ctrl: Control) -> Dictionary:
	# Rat carriers keep carried fudge attached to the side-specific bite point,
	# so turning during transport also flips which side of the fudge meets the mouth.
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

func _align_wild_rat_facing_for_fudge_target(wild_rat_ctrl: Control, fudge_ctrl: Control) -> void:
	# Zero-length pursuit routes can reach a valid mouth-anchor target without
	# any movement step, so wild rats also need an explicit facing snap before
	# they transition into eating.
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return
	if wild_rat_ctrl.has_method("set_facing_left"):
		var target_info := _get_wild_rat_interaction_target_info(wild_rat_ctrl, fudge_ctrl)
		wild_rat_ctrl.call(
			"set_facing_left",
			bool(target_info.get("face_left", _get_current_rat_facing_left(wild_rat_ctrl)))
		)

func _get_wild_rat_interaction_target_pos(wild_rat_ctrl: Control, target_ctrl: Control) -> Vector2:
	var info := _get_wild_rat_interaction_target_info(wild_rat_ctrl, target_ctrl)
	return Vector2(info.get("target_pos", wild_rat_ctrl.global_position))

func _build_wild_rat_interaction_target_info_for_facing(
	wild_rat_ctrl: Control,
	target_ctrl: Control,
	face_left: bool
) -> Dictionary:
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return {
			"reachable": false,
			"target_pos": Vector2.ZERO,
			"face_left": face_left,
		}
	if target_ctrl == null or not is_instance_valid(target_ctrl):
		return {
			"reachable": false,
			"target_pos": wild_rat_ctrl.global_position,
			"face_left": face_left,
		}
	if not wild_rat_ctrl.has_method("get_mouth_anchor_local_for_facing"):
		return {
			"reachable": false,
			"target_pos": wild_rat_ctrl.global_position,
			"face_left": face_left,
		}

	var mouth_anchor_local: Vector2 = wild_rat_ctrl.call("get_mouth_anchor_local_for_facing", face_left)
	if _is_minion_rat_target_fudge(target_ctrl):
		return _get_actor_fudge_side_target_info(
			wild_rat_ctrl.global_position,
			_get_wild_rat_size(wild_rat_ctrl),
			mouth_anchor_local,
			target_ctrl,
			face_left
		)
	var info := _get_actor_anchor_point_target_info(
		wild_rat_ctrl.global_position,
		_get_wild_rat_size(wild_rat_ctrl),
		mouth_anchor_local,
		target_ctrl.get_global_rect()
	)
	info["face_left"] = face_left
	return info

func _get_wild_rat_interaction_target_info(wild_rat_ctrl: Control, target_ctrl: Control) -> Dictionary:
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return {
			"reachable": false,
			"target_pos": Vector2.ZERO,
			"face_left": true,
		}
	if target_ctrl == null or not is_instance_valid(target_ctrl):
		return {
			"reachable": false,
			"target_pos": wild_rat_ctrl.global_position,
			"face_left": _get_current_rat_facing_left(wild_rat_ctrl),
		}
	if wild_rat_ctrl.has_method("get_mouth_anchor_local_for_facing"):
		var preferred_face_left: bool = _get_remembered_rat_fudge_face_left(
			_wild_rat_fudge_face_left,
			wild_rat_ctrl,
			_get_current_rat_facing_left(
				wild_rat_ctrl,
				_should_wild_rat_face_left_for_target(wild_rat_ctrl, target_ctrl)
			)
		)
		var preferred_info := _build_wild_rat_interaction_target_info_for_facing(
			wild_rat_ctrl,
			target_ctrl,
			preferred_face_left
		)
		if bool(preferred_info.get("reachable", false)):
			_remember_rat_fudge_face_left(_wild_rat_fudge_face_left, wild_rat_ctrl, preferred_face_left)
			return preferred_info

		var alternate_info := _build_wild_rat_interaction_target_info_for_facing(
			wild_rat_ctrl,
			target_ctrl,
			not preferred_face_left
		)
		if bool(alternate_info.get("reachable", false)):
			_remember_rat_fudge_face_left(_wild_rat_fudge_face_left, wild_rat_ctrl, not preferred_face_left)
			return alternate_info
		return preferred_info

	var overlap_info := _get_actor_overlap_target_info(
		wild_rat_ctrl.global_position,
		_get_wild_rat_size(wild_rat_ctrl),
		target_ctrl.get_global_rect()
	)
	overlap_info["face_left"] = _should_wild_rat_face_left_for_target(wild_rat_ctrl, target_ctrl)
	return overlap_info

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

func _remember_wild_rat_pursuit_target_pos(wild_rat_ctrl: Control, target_pos: Vector2) -> void:
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return
	_wild_rat_last_pursuit_target_pos[wild_rat_ctrl] = target_pos

func _abort_wild_rat_unreachable_target(wild_rat_ctrl: Control, fudge_ctrl: Control, delta: float) -> void:
	# If a bite target cannot be reached from either mouth-facing approach, clear
	# the assignment and exit instead of leaving the rat stuck in PURSUE forever.
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return
	if fudge_ctrl != null and is_instance_valid(fudge_ctrl):
		_clear_unattended_wild_rat_timer_for_fudge(fudge_ctrl)
	_clear_wild_rat_assignment_for_rat(wild_rat_ctrl)
	_reset_wild_rat_eating_progress(wild_rat_ctrl)
	_begin_wild_rat_exit(wild_rat_ctrl)
	_advance_wild_rat_along_route(wild_rat_ctrl, delta)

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

func _should_refresh_wild_rat_pursuit_route(wild_rat_ctrl: Control, target_pos: Vector2) -> bool:
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return false

	# If we are transitioning out of shared wandering, any currently queued
	# route is a stale wander route and must be replaced immediately.
	if _get_wild_rat_state(wild_rat_ctrl) == WILD_RAT_STATE_WANDERING:
		return true

	if not _actor_has_route_waypoints(wild_rat_ctrl):
		return true

	var previous_target: Variant = _wild_rat_last_pursuit_target_pos.get(wild_rat_ctrl, null)
	if previous_target == null:
		return true
	if not (previous_target is Vector2):
		return true

	return (previous_target as Vector2).distance_to(target_pos) > WILD_RAT_PURSUIT_REPATH_DISTANCE_PX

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

	return (previous_target as Vector2).distance_to(target_pos) > WILD_RAT_PURSUIT_REPATH_DISTANCE_PX

func _is_wild_rat_in_eating_range(wild_rat_ctrl: Control, fudge_ctrl: Control) -> bool:
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return false
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return false

	var fudge_rect := fudge_ctrl.get_global_rect()
	if wild_rat_ctrl.has_method("get_mouth_anchor_global"):
		const MOUTH_INTERACTION_PADDING_PX: float = 2.0
		var target_info := _get_wild_rat_interaction_target_info(wild_rat_ctrl, fudge_ctrl)
		var face_left: bool = bool(target_info.get("face_left", _get_current_rat_facing_left(wild_rat_ctrl)))
		var interaction_rect := _get_fudge_mouth_interaction_rect(fudge_ctrl, face_left)
		var mouth_anchor: Vector2 = _get_wild_rat_mouth_anchor_global(
			wild_rat_ctrl,
			face_left
		)
		return interaction_rect.grow(MOUTH_INTERACTION_PADDING_PX).has_point(mouth_anchor)

	var wild_rat_rect := wild_rat_ctrl.get_global_rect()
	return wild_rat_rect.intersects(fudge_rect)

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

	var container_rect := active_container.get_global_rect()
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
	# Planning-time guard for minion transport assignment.
	#
	# This intentionally differs from the lower-level physical acceptance check:
	# - _can_accept_fudge_into_active_container(...) answers "can this fudge be
	#   inserted right now?"
	# - this helper answers "does overwatch consider there to be free capacity
	#   after counting already-contained fudge plus in-flight minion transport
	#   reservations?"
	#
	# The reservation view is what prevents multiple minion rats from all being
	# assigned transport jobs when only one container slot is effectively left.
	if active_container == null or not is_instance_valid(active_container):
		return false
	return _get_effective_reserved_container_fudge_load() < active_container.get_capacity()

func _get_effective_reserved_container_fudge_load() -> int:
	# Returns the container load that minion transport planning should see:
	# - real contained fudge already inside the active container
	# - plus loose/carrying fudge already reserved to minion rats for transport
	#
	# Important:
	# This is NOT the same as the container's real current occupancy.
	# It is an overwatch/planning view so assignment logic can reserve future
	# slots before the fudge physically arrives.
	#
	# Why this exists:
	# Without this reservation view, two minion rats can both be assigned
	# transport jobs while only one real slot remains, because assignment happens
	# before the carried fudge reaches the container.
	#
	# Counting rule:
	# - only valid minion->fudge assignments count
	# - contained fudge does not count twice
	# - one-to-one ownership means each assigned fudge contributes its full value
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

		# Only transport jobs reserve future container capacity.
		# Eat assignments must NOT count here, otherwise active eaters make the
		# container look falsely "spoken for" and block new transport assignments
		# until all eating stops.
		if (
			not _is_minion_rat_job_transport_fudge(minion_rat_ctrl)
			and not _is_fudge_carried_by_minion_rat(fudge_ctrl, minion_rat_ctrl)
		):
			continue

		# Only count assignments that still point at loose/carried fudge destined
		# for future insertion. Fudge already inside the container is already
		# represented by _contained_fudges and must not be counted twice.
		if _is_fudge_in_container(fudge_ctrl):
			continue

		reserved_load += _get_fudge_value_in_fudges(fudge_ctrl)

	return reserved_load

func _drop_fudge_from_carry_and_settle_to_feeding_area(fudge_ctrl: Control) -> bool:
	# Releases a carried fudge back into normal world ownership without assuming
	# it is already inside the feeding area. The normal settle flow will then
	# clamp/tween it back to a legal feeding-area landing spot.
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
	await _settle_fudge_into_feeding_area(fudge_ctrl)

func _continue_minion_rat_carried_delivery_runtime(minion_rat_ctrl: Control, assigned_fudge: Control, delta: float) -> bool:
	# Handles the "already carrying a fudge" runtime path:
	# - continue delivery toward the active container
	# - handle no-room cases using the collect-mode overflow rules
	# - deposit into the active container on contact
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return false
	if assigned_fudge == null or not is_instance_valid(assigned_fudge):
		return false
	if not _is_fudge_carried_by_minion_rat(assigned_fudge, minion_rat_ctrl):
		return false
	if not _can_minion_rat_transport_fudge(minion_rat_ctrl, assigned_fudge):
		# If a minion loses transport permission for the fudge it is holding during
		# a subtype rebalance, drop the stale carry cleanly back into the world.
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

func _reset_wild_rat_eating_progress(wild_rat_ctrl: Control) -> void:
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return
	if wild_rat_ctrl.has_method("reset_eat_elapsed_seconds"):
		wild_rat_ctrl.call("reset_eat_elapsed_seconds")

func _reset_minion_rat_eating_progress(minion_rat_ctrl: Control) -> void:
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	if minion_rat_ctrl.has_method("reset_eat_elapsed_seconds"):
		minion_rat_ctrl.call("reset_eat_elapsed_seconds")

func _start_wild_rat_eating(wild_rat_ctrl: Control) -> void:
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return
	_reset_wild_rat_eating_progress(wild_rat_ctrl)
	if wild_rat_ctrl.has_method("clear_route_waypoints"):
		wild_rat_ctrl.call("clear_route_waypoints")
	_set_wild_rat_state(wild_rat_ctrl, WILD_RAT_STATE_EATING)

func _start_minion_rat_eating(minion_rat_ctrl: Control) -> void:
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	_reset_minion_rat_eating_progress(minion_rat_ctrl)
	if minion_rat_ctrl.has_method("clear_route_waypoints"):
		minion_rat_ctrl.call("clear_route_waypoints")
	_set_minion_rat_state(minion_rat_ctrl, MINION_RAT_STATE_EATING)

func _consume_fudge_with_wild_rat(wild_rat_ctrl: Control, fudge_ctrl: Control) -> void:
	# Finalize a completed wild-rat consumption:
	# - remove the consumed fudge from feeding/runtime registries
	# - spawn crumbs at the fudge's current position
	# - clear the rat/fudge assignment
	# - send the wild rat to its exit flow
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		_begin_wild_rat_exit(wild_rat_ctrl)
		return

	var crumb_pos: Vector2 = fudge_ctrl.global_position

	_clear_wild_rat_tracking_for_fudge(fudge_ctrl)
	_clear_minion_rat_tracking_for_fudge(fudge_ctrl)
	_unregister_feeding_occupant(fudge_ctrl)
	_feeding_in_motion.erase(fudge_ctrl)
	_bounce_chain_depth_by_ctrl.erase(fudge_ctrl)

	_spawn_crumbs_at(crumb_pos)

	if is_instance_valid(fudge_ctrl):
		fudge_ctrl.queue_free()

	_reset_wild_rat_eating_progress(wild_rat_ctrl)
	_begin_wild_rat_exit(wild_rat_ctrl)

func _consume_fudge_with_minion_rat(minion_rat_ctrl: Control, fudge_ctrl: Control) -> void:
	# Finalize a completed minion-rat consumption:
	# - remove the consumed fudge from feeding/runtime registries
	# - spawn crumbs at the fudge's current position
	# - clear the minion-rat assignment
	# - send the minion back to its normal wandering/eat loop
	if minion_rat_ctrl == null or not is_instance_valid(minion_rat_ctrl):
		return
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		_clear_minion_rat_assignment_for_rat(minion_rat_ctrl)
		_choose_new_minion_rat_wander_route(minion_rat_ctrl)
		return

	var crumb_pos: Vector2 = fudge_ctrl.global_position

	_clear_wild_rat_tracking_for_fudge(fudge_ctrl)
	_clear_minion_rat_tracking_for_fudge(fudge_ctrl)
	_unregister_feeding_occupant(fudge_ctrl)
	_feeding_in_motion.erase(fudge_ctrl)
	_bounce_chain_depth_by_ctrl.erase(fudge_ctrl)

	_spawn_crumbs_at(crumb_pos)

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

func _choose_new_wild_rat_wander_route(wild_rat_ctrl: Control) -> void:
	_choose_new_actor_wander_route(wild_rat_ctrl, WILD_RAT_STATE_WANDERING, Vector2(72.0, 36.0))

func _is_wild_rat_currently_in_wander_pause(wild_rat_ctrl: Control) -> bool:
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return false
	if not wild_rat_ctrl.has_method("get_wander_pause_remaining_seconds"):
		return false
	return float(wild_rat_ctrl.call("get_wander_pause_remaining_seconds")) > 0.0

func _begin_wild_rat_exit(wild_rat_ctrl: Control) -> void:
	_begin_actor_exit(wild_rat_ctrl, WILD_RAT_STATE_EXITING, ANIMAL_EDGE_OUTSIDE_PX, Vector2(72.0, 36.0))

func _advance_wild_rat_along_route(wild_rat_ctrl: Control, delta: float) -> bool:
	return _advance_actor_along_route(
		wild_rat_ctrl,
		delta,
		_get_wild_rat_move_speed_px_per_second(wild_rat_ctrl),
		ANIMAL_ROUTE_REACHED_EPSILON
	)

func _on_wild_rat_enter_finished(wild_rat_ctrl: Control) -> void:
	var entering_target := _get_assigned_fudge_for_wild_rat(wild_rat_ctrl)
	if entering_target != null and _is_fudge_pursuable_for_wild_rat(entering_target):
		_set_wild_rat_state(wild_rat_ctrl, WILD_RAT_STATE_PURSUING)
	else:
		_choose_new_wild_rat_wander_route(wild_rat_ctrl)

func _on_wild_rat_exit_finished(wild_rat_ctrl: Control) -> void:
	# Wild rats are temporary visitors. Once their shared exit movement finishes,
	# they should be removed from the scene.
	if wild_rat_ctrl != null and is_instance_valid(wild_rat_ctrl):
		wild_rat_ctrl.queue_free()

func _on_trad_animal_exit_finished(trad_animal_ctrl: Control) -> void:
	# Dedicated post-exit hook for passive trad animals.
	#
	# Responsibilities:
	# - apply exit-time effects (currently pathogen)
	# - unregister and free the actor
	# - perform the redundant "check whether passive spawning should resume now"
	#   after one trad animal has fully left the screen
	_grant_trad_animal_on_exit_effects(trad_animal_ctrl)
	_unregister_trad_animal(trad_animal_ctrl)
	if trad_animal_ctrl != null and is_instance_valid(trad_animal_ctrl):
		trad_animal_ctrl.queue_free()
	_ensure_trad_animal_spawn_timer_running_if_needed()

func _on_minion_rat_enter_finished(minion_rat_ctrl: Control) -> void:
	# Minion-rat-specific entry completion:
	# for now, minions simply begin shared wandering after entering.
	_choose_new_minion_rat_wander_route(minion_rat_ctrl)

func _on_minion_rat_exit_finished(minion_rat_ctrl: Control) -> void:
	# Rebalance exits and any future minion-despawn flows both resolve here:
	# free the actor, then defer the next composition sync until tree-exit cleanup
	# has removed the old reference from the live registries.
	if minion_rat_ctrl != null and is_instance_valid(minion_rat_ctrl):
		minion_rat_ctrl.queue_free()
	call_deferred("_sync_minion_rat_population_to_cap")

func _should_wild_rat_leave_shared_wander_for_species_logic(wild_rat_ctrl: Control) -> bool:
	# Shared wandering is only appropriate for wild rats while their assigned
	# target is currently not actionable.
	#
	# We must return control to the bespoke wild-rat logic when:
	# - the assigned fudge becomes pursuable again (resume pursuit)
	# - the rat no longer has an assigned fudge at all (begin exit)
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return false

	var assigned_fudge := _get_assigned_fudge_for_wild_rat(wild_rat_ctrl)
	if assigned_fudge == null:
		return true
	if _is_fudge_pursuable_for_wild_rat(assigned_fudge):
		return true
	return false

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

func _update_single_trad_animal_behavior(trad_animal_ctrl: Control, delta: float) -> void:
	if trad_animal_ctrl == null or not is_instance_valid(trad_animal_ctrl):
		return

	# Trad-animal runtime split:
	# - shared movement runtime owns ENTERING / WANDERING / EXITING movement
	# - trad-specific runtime below owns PURSUING / EATING
	# - assignment is driven elsewhere by _sync_trad_animal_container_fudge_assignments()
	# - reward/effect plumbing is kept in narrow helpers called from consume/exit
	#
	# In practice this means:
	# - wandering can be interrupted when the animal gets a contained-fudge target
	# - pursuit handles "wander -> staging point -> direct move to outside feed slot"
	# - eating handles timed container consumption while touching that reserved slot
	# - once the queue empties or capacity is exhausted, control returns to
	#   wander/exit flow as appropriate
	_update_actor_shared_movement_runtime(
		trad_animal_ctrl,
		delta,
		_get_trad_animal_move_speed_px_per_second(trad_animal_ctrl),
		TRAD_ANIMAL_STATE_ENTERING,
		TRAD_ANIMAL_STATE_WANDERING,
		TRAD_ANIMAL_STATE_EXITING,
		Callable(self, "_choose_new_trad_animal_home_side_wander_route"),
		Callable(self, "_on_trad_animal_enter_finished"),
		Callable(self, "_on_trad_animal_exit_finished"),
		Callable(self, "_should_trad_animal_leave_shared_wander_for_species_logic")
	)

	var state: int = _get_actor_state(trad_animal_ctrl, TRAD_ANIMAL_STATE_IDLE)
	var assigned_fudge := _get_assigned_fudge_for_trad_animal(trad_animal_ctrl)

	# PURSUING:
	# - move from home-side wander to an inside-feeding-area staging point
	# - then use direct special movement out to the reserved container-edge slot
	#
	# EATING:
	# - consume one bite's worth of contained value from that reserved slot
	# - if the container runs dry before capacity is exhausted, return to the
	#   feeding area and resume normal behavior
	if state == TRAD_ANIMAL_STATE_EATING:
		var slot_info: Dictionary = _get_trad_animal_container_feed_slot(trad_animal_ctrl)
		if assigned_fudge == null or not is_instance_valid(assigned_fudge) or not _is_fudge_in_container(assigned_fudge):
			_reset_trad_animal_eating_progress(trad_animal_ctrl)
			_set_actor_state(trad_animal_ctrl, TRAD_ANIMAL_STATE_PURSUING)
			_update_trad_animal_pursuit_runtime(trad_animal_ctrl, delta)
			return

		if not _is_trad_animal_touching_container_feed_slot(trad_animal_ctrl, slot_info):
			_reset_trad_animal_eating_progress(trad_animal_ctrl)
			_set_actor_state(trad_animal_ctrl, TRAD_ANIMAL_STATE_PURSUING)
			_update_trad_animal_pursuit_runtime(trad_animal_ctrl, delta)
			return

		if trad_animal_ctrl.has_method("add_eat_elapsed_seconds"):
			trad_animal_ctrl.call("add_eat_elapsed_seconds", delta)

		var eat_elapsed: float = 0.0
		if trad_animal_ctrl.has_method("get_eat_elapsed_seconds"):
			eat_elapsed = float(trad_animal_ctrl.call("get_eat_elapsed_seconds"))

		if eat_elapsed >= _get_trad_animal_eat_time_seconds(trad_animal_ctrl):
			_consume_current_container_fudge_with_trad_animal(trad_animal_ctrl, assigned_fudge)
		return

	if assigned_fudge != null and is_instance_valid(assigned_fudge) and _is_fudge_in_container(assigned_fudge):
		_update_trad_animal_pursuit_runtime(trad_animal_ctrl, delta)
		return

	if state == TRAD_ANIMAL_STATE_PURSUING:
		_update_trad_animal_pursuit_runtime(trad_animal_ctrl, delta)
		return

func _update_trad_animal_behavior_runtime(delta: float) -> void:
	for trad_animal_ctrl in _trad_animals:
		_update_single_trad_animal_behavior(trad_animal_ctrl, delta)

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

			# 5.13: re-check target validity / wallet room every frame while the
			# pickup timer is running so a wallet-full race or stale target clears
			# immediately instead of leaving the rat stuck.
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
			# Player pickup / drag-start makes this loose fudge temporarily
			# unavailable. For transport jobs we do NOT want to keep a stale
			# assignment, because that blocks overwatch from selecting a new best
			# target and can leave the rat appearing to "wander" with no route.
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
			# Player pickup / drag-start makes this loose fudge temporarily
			# unavailable. For eat jobs we also want to clear the stale
			# assignment immediately so overwatch can pick a new best target
			# instead of leaving the rat stuck on a no-longer-actionable fudge.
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
		# The assigned eat target stopped being claimable/pursuable while this
		# rat was still in pursuit (for example, the player picked it up before
		# the rat reached eating range). Clear the stale assignment immediately
		# so the rat can choose a new best target instead of idling on a dead
		# claim until that same fudge becomes available again.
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

func _update_single_wild_rat_behavior(wild_rat_ctrl: Control, delta: float) -> void:
	if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
		return

	# Shared runtime fully owns ENTERING / WANDERING / EXITING. If it handled the
	# current frame, there is nothing left for the wild-rat-specific logic to do.
	#
	# What remains below is intentionally bespoke to wild rats:
	# - quit/discharge timing
	# - assigned-fudge validation
	# - pursuing
	# - eating
	if _update_actor_shared_movement_runtime(
		wild_rat_ctrl,
		delta,
		_get_wild_rat_move_speed_px_per_second(wild_rat_ctrl),
		WILD_RAT_STATE_ENTERING,
		WILD_RAT_STATE_WANDERING,
		WILD_RAT_STATE_EXITING,
		Callable(self, "_choose_new_wild_rat_wander_route"),
		Callable(self, "_on_wild_rat_enter_finished"),
		Callable(self, "_on_wild_rat_exit_finished"),
		Callable(self, "_should_wild_rat_leave_shared_wander_for_species_logic")
	):
		return

	var state: int = _get_wild_rat_state(wild_rat_ctrl)

	# Quit timer only runs while the rat is NOT actively pursuing/eating.
	if wild_rat_ctrl.has_method("should_pause_quit_timer"):
		if not bool(wild_rat_ctrl.call("should_pause_quit_timer")):
			wild_rat_ctrl.call("add_quit_elapsed_seconds", delta)
	else:
		wild_rat_ctrl.call("add_quit_elapsed_seconds", delta)

	if wild_rat_ctrl.has_method("get_quit_elapsed_seconds"):
		var quit_elapsed: float = float(wild_rat_ctrl.call("get_quit_elapsed_seconds"))
		if quit_elapsed >= GameState.get_wild_rat_fudge_quit_seconds():
			_clear_wild_rat_assignment_for_rat(wild_rat_ctrl)
			_begin_wild_rat_exit(wild_rat_ctrl)
			_advance_wild_rat_along_route(wild_rat_ctrl, delta)
			return

	var assigned_fudge := _get_assigned_fudge_for_wild_rat(wild_rat_ctrl)
	if assigned_fudge == null:
		_reset_wild_rat_eating_progress(wild_rat_ctrl)
		_begin_wild_rat_exit(wild_rat_ctrl)
		_advance_wild_rat_along_route(wild_rat_ctrl, delta)
		return

	if state == WILD_RAT_STATE_EATING:
		if not _is_fudge_pursuable_for_wild_rat(assigned_fudge):
			# Player snatched it away or it otherwise stopped being a valid loose target.
			_reset_wild_rat_eating_progress(wild_rat_ctrl)
			_choose_new_wild_rat_wander_route(wild_rat_ctrl)
			_advance_wild_rat_along_route(wild_rat_ctrl, delta)
			return

		if not _is_wild_rat_in_eating_range(wild_rat_ctrl, assigned_fudge):
			# Target moved enough that the rat should resume active pursuit.
			_reset_wild_rat_eating_progress(wild_rat_ctrl)
			var rejoin_info := _get_wild_rat_interaction_target_info(wild_rat_ctrl, assigned_fudge)
			if not bool(rejoin_info.get("reachable", false)):
				_abort_wild_rat_unreachable_target(wild_rat_ctrl, assigned_fudge, delta)
				return
			var rejoin_target_pos: Vector2 = Vector2(rejoin_info.get("target_pos", wild_rat_ctrl.global_position))
			var rejoin_route := _build_wild_rat_route_to_pos(wild_rat_ctrl, rejoin_target_pos)
			_set_actor_route_waypoints(wild_rat_ctrl, rejoin_route)
			_remember_wild_rat_pursuit_target_pos(wild_rat_ctrl, rejoin_target_pos)
			_set_wild_rat_state(wild_rat_ctrl, WILD_RAT_STATE_PURSUING)
			_advance_wild_rat_along_route(wild_rat_ctrl, delta)
			return

		if wild_rat_ctrl.has_method("add_eat_elapsed_seconds"):
			wild_rat_ctrl.call("add_eat_elapsed_seconds", delta)

		var eat_elapsed: float = 0.0
		if wild_rat_ctrl.has_method("get_eat_elapsed_seconds"):
			eat_elapsed = float(wild_rat_ctrl.call("get_eat_elapsed_seconds"))

		if eat_elapsed >= GameState.get_rat_eat_time_seconds():
			_consume_fudge_with_wild_rat(wild_rat_ctrl, assigned_fudge)
		return

	if _is_fudge_pursuable_for_wild_rat(assigned_fudge):
		if _is_wild_rat_in_eating_range(wild_rat_ctrl, assigned_fudge):
			_align_wild_rat_facing_for_fudge_target(wild_rat_ctrl, assigned_fudge)
			if _get_wild_rat_state(wild_rat_ctrl) != WILD_RAT_STATE_EATING:
				_start_wild_rat_eating(wild_rat_ctrl)
			return

		var target_info := _get_wild_rat_interaction_target_info(wild_rat_ctrl, assigned_fudge)
		if not bool(target_info.get("reachable", false)):
			_abort_wild_rat_unreachable_target(wild_rat_ctrl, assigned_fudge, delta)
			return
		var target_pos: Vector2 = Vector2(target_info.get("target_pos", wild_rat_ctrl.global_position))
		if _should_refresh_wild_rat_pursuit_route(wild_rat_ctrl, target_pos):
			var route := _build_wild_rat_route_to_pos(wild_rat_ctrl, target_pos)
			_set_actor_route_waypoints(wild_rat_ctrl, route)
			_remember_wild_rat_pursuit_target_pos(wild_rat_ctrl, target_pos)
		_set_wild_rat_state(wild_rat_ctrl, WILD_RAT_STATE_PURSUING)
		# Shared movement runtime does not own PURSUING, so pursuit movement must
		# still advance here in the wild-rat-specific code path.
		_advance_wild_rat_along_route(wild_rat_ctrl, delta)
		return
	else:
		_reset_wild_rat_eating_progress(wild_rat_ctrl)
		if _get_wild_rat_state(wild_rat_ctrl) != WILD_RAT_STATE_WANDERING:
			_choose_new_wild_rat_wander_route(wild_rat_ctrl)
		return

func _update_wild_rat_behavior_runtime(delta: float) -> void:
	if delta <= 0.0:
		return

	var live_snapshot: Array[Control] = _wild_rats.duplicate()
	for wild_rat_ctrl in live_snapshot:
		_update_single_wild_rat_behavior(wild_rat_ctrl, delta)

func _wild_rat_states_line() -> String:
	if _wild_rats.is_empty():
		return "Wild_Rat_States = (none)"

	var parts: Array[String] = []
	for wild_rat_ctrl in _wild_rats:
		if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
			continue
		var state_name: String = "UNKNOWN"
		if wild_rat_ctrl.has_method("get_state_name"):
			state_name = str(wild_rat_ctrl.call("get_state_name"))
		parts.append("%s:%s" % [wild_rat_ctrl.name, state_name])

	if parts.is_empty():
		return "Wild_Rat_States = (none)"
	return "Wild_Rat_States = " + ", ".join(parts)

func _wild_rat_eating_count_line() -> String:
	var count: int = 0
	for wild_rat_ctrl in _wild_rats:
		if wild_rat_ctrl == null or not is_instance_valid(wild_rat_ctrl):
			continue
		if _get_wild_rat_state(wild_rat_ctrl) == WILD_RAT_STATE_EATING:
			count += 1
	return "Wild_Rat_Eating = %d" % count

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

func _on_resource_auto_feed_toggled(pressed: bool, resource_key: String) -> void:
	# Generic auto-feed toggle handler for a resource row.
	# This mirrors the sell-toggle flow so future resource rows can reuse the
	# same wiring with only a different bound resource key.
	if _syncing_resource_auto:
		return
	var cur := GameState.get_resource_auto_mode(resource_key)
	if pressed:
		GameState.set_resource_auto_mode(resource_key, GameState.AutoMode.FEED)
	elif cur == GameState.AutoMode.FEED:
		GameState.set_resource_auto_mode(resource_key, GameState.AutoMode.NONE)

func _update_readout() -> void:
	if not DEBUG_READOUT_ENABLED:
		return
	if readout == null or not is_instance_valid(readout):
		return
	var lines: Array[String] = []
	var door_count := GameState.get_door_count()

	for i in range(door_count):
		lines.append("Door_Knock[%d] = %d" % [i, GameState.get_knocks(i)])

	lines.append("Active_Collectibles = %d" % _active_collectibles)
#	lines.append(_feeding_occupants_line())
#	lines.append(_contained_fudges_line())
#	lines.append(_wild_rats_line())
#	lines.append(_minion_rats_line())
#	lines.append(_minion_rat_states_line())
#	lines.append(_wild_rat_states_line())
#	lines.append(_wild_rat_eating_count_line())
#	lines.append(_wild_rat_assignments_line())
	lines.append(_trad_animal_count_line())
	lines.append(_wild_rat_eligible_fudges_line())
#	lines.append(_wild_rat_unattended_timer_count_line())
	lines.append(_overlap_line)

	# Resource system sanity check 
#	lines.append("Owned_Cheese_Crumbs = %d" % GameState.get_resource_amount(GameState.RES_CHEESE_CRUMBS))
#	lines.append("Owned_Bones = %d" % GameState.get_resource_amount(GameState.RES_BONES))
#	lines.append("Money_Cents = %d" % GameState.get_money_cents())
#	lines.append("Knocks_Per_Fudge = %d" % GameState.get_knocks_per_fudge())
#	lines.append("Cheese_Sell_Cents = %d" % GameState.get_resource_sell_value_cents(GameState.RES_CHEESE_CRUMBS))
#	lines.append("Bone_Feed_Value = %d" % GameState.get_resource_feed_value(GameState.RES_BONES))
#	lines.append("Upgrade_UI_Open = %s" % str(_is_upgrades_overlay_open))
	
	lines.append("Active Container ID: " + String(GameState.get_active_container_def().get("id", "")))
	if _upgrade_service != null:
		lines.append("Upgrade_First = %s" % GameState.get_first_unlocked_upgrade_id())
		lines.append("Upgrade_Radius = %d" % _upgrade_service.get_current_visibility_radius())
		lines.append("Upgrade_Visible_Count = %d" % _upgrade_service.get_visible_node_ids().size())
		lines.append("Upgrade_Ready = %s" % ", ".join(_upgrade_service.get_prereq_ready_node_ids()))
		lines.append("Upgrade_Unlockable = %s" % ", ".join(_upgrade_service.get_unlockable_node_ids()))
		lines.append("Upgrade_Flags = %s" % ", ".join(GameState.get_enabled_upgrade_flags()))

	readout.text = "\n".join(lines)

func _on_door_knocked(door_id_from_door: int) -> void:
	# Shared entry point for both player clicks and the auto-knocker. The
	# FeedingAreaFudgeCap gate lives here so both input sources are blocked
	# together when the feeding area (including in-flight production) is full.
	var active_fudge_count: int = _count_active_fudge_for_cap()
	if not GameState.can_door_accept_knocks(door_id_from_door, active_fudge_count):
		return

	var previous_knocks: int = GameState.get_knocks(door_id_from_door)
	var knock_result: Dictionary = GameState.knock(door_id_from_door, 1, _get_runtime_seconds(), active_fudge_count)
	var current_knocks: int = GameState.get_knocks(door_id_from_door)

	_refresh_door_visuals(door_id_from_door, current_knocks > previous_knocks)

	if bool(knock_result.get("threshold_reached", false)):
		_begin_door_production_after_fill_delay(door_id_from_door)

func _tick_auto_knocker(delta: float) -> void:
	# Drives the automatic door knocker on real elapsed time. The accumulator
	# is restarted from zero whenever the door cannot currently accept knocks,
	# so the first knock of each cycle always happens exactly one full interval
	# after the door reopens (no banking time during production/cap-block).
	if not GameState.get_auto_knocker_enabled():
		_auto_knocker_elapsed = 0.0
		return

	var door_id: int = 0
	if GameState.get_door_count() <= 0:
		_auto_knocker_elapsed = 0.0
		return

	var active_fudge_count: int = _count_active_fudge_for_cap()
	if not GameState.can_door_accept_knocks(door_id, active_fudge_count):
		_auto_knocker_elapsed = 0.0
		return

	_auto_knocker_elapsed += delta
	var interval: float = GameState.get_auto_knocker_interval_seconds()
	if interval <= 0.0:
		return
	if _auto_knocker_elapsed >= interval:
		# Subtract (rather than reset to zero) so tiny overshoots from variable
		# frame delta do not slowly drift the effective cadence longer than
		# the authored interval. One knock per tick is plenty because the
		# interval floor in GameState is already >= 0.05 seconds.
		_auto_knocker_elapsed -= interval
		_on_door_knocked(door_id)

func _count_active_fudge_for_cap() -> int:
	# Total fudges that count against FeedingAreaFudgeCap. A fudge can live in
	# any of these states between leaving the door and landing in the
	# container, and all of them count:
	#   1) Landed feeding-area occupant in _feeding_occupants
	#   2) Player-held mid-drag (parented under DragLayer, not in any list)
	#   3) Mid-settle right after spawn (also parented under DragLayer in the
	#      window between finish_door_production and _register_feeding_occupant)
	#   4) Carried by a minion rat in _carried_fudges
	#   5) Currently being eaten (stays in _feeding_occupants until release)
	#   6) Mid-production at a door (reserve a slot via fudge_per_trigger so we
	#      cannot overshoot the cap while a knock cycle is already in flight)
	# Container-held fudges are excluded.
	var count: int = 0

	for ctrl in _feeding_occupants:
		if ctrl == null or not is_instance_valid(ctrl):
			continue
		# Fudge nodes expose is_carried(); rats/trad animals do not. This duck-
		# type predicate is how main.gd tells fudge apart from other feeding-
		# area occupants without importing the scene.
		if ctrl.has_method("is_carried"):
			count += 1

	for carried_ref in _carried_fudges:
		if carried_ref != null and is_instance_valid(carried_ref):
			count += 1

	# Player-held drags AND mid-settle freshly-spawned fudges both live under
	# drag_layer. Counting them here is what closes the player-drag edge case
	# AND the brief mid-settle window where a spawned fudge is no longer
	# accounted for by the door's in-production reservation but has not yet
	# been registered as a feeding occupant.
	if drag_layer != null and is_instance_valid(drag_layer):
		for child in drag_layer.get_children():
			if child == null or not is_instance_valid(child):
				continue
			if child is Control and (child as Control).has_method("is_carried"):
				count += 1

	var per_trigger: int = GameState.get_fudge_per_trigger()
	if per_trigger > 0:
		for i in range(GameState.get_door_count()):
			if GameState.is_door_producing(i) or GameState.is_door_waiting_for_production_start(i):
				count += per_trigger
	return count

func _register_door(door: Control, door_id: int) -> void:
	door.door_id = door_id
	door.knocked.connect(_on_door_knocked)
	door_row.add_child(door)

	if _doors.size() <= door_id:
		_doors.resize(door_id + 1)
	_doors[door_id] = door

	# Initialize the door UI from the current tracked per-door runtime state.
	_refresh_door_visuals(door_id)

func _get_runtime_seconds() -> float:
	# Returns monotonic runtime in seconds while the app is running.
	# This is suitable for gameplay timers because it is based on real elapsed time,
	# not frame count, and it does not advance while the app is closed.
	return float(Time.get_ticks_msec()) / 1000.0

func _begin_door_production_after_fill_delay(door_id: int) -> void:
	# Waits for the visible fill tween to complete, then hands the door off into
	# production mode if the door is still in the expected waiting state.
	var fill_delay: float = GameState.get_knock_bar_fill_speed()
	if fill_delay > 0.0:
		await get_tree().create_timer(fill_delay).timeout

	if GameState.begin_door_production(door_id):
		# Belt-and-suspenders sync:
		# production start is a natural gameplay heartbeat where we make sure the
		# live minion population is topped up before the next fudge completes.
		_sync_minion_rat_population_to_cap()
		_ensure_trad_animal_spawn_timer_running_if_needed()
		_refresh_door_visuals(door_id)

func _handle_knocks_per_fudge_change() -> void:
	# If the effective threshold changes at runtime (for example from an upgrade),
	# clear all in-flight door progress immediately so no stale partial/fill state
	# survives under the new requirement.
	var current_threshold: int = GameState.get_knocks_per_fudge()
	if current_threshold == _last_effective_knocks_per_fudge:
		return

	_last_effective_knocks_per_fudge = current_threshold
	GameState.reset_all_door_knocks()
	_refresh_all_door_visuals()

func _refresh_all_door_visuals() -> void:
	# Re-pushes the current GameState-derived visuals into every live door.
	for door_id in range(_doors.size()):
		_refresh_door_visuals(door_id)

func _update_door_production(delta: float) -> void:
	# Advances active door production timers using real elapsed game time,
	# keeps the brown production bar visually synced, and spawns fudge only
	# when production fully completes.
	if delta <= 0.0:
		return

	for door_id in range(_doors.size()):
		if not GameState.is_door_producing(door_id):
			continue

		var finished_this_frame: bool = GameState.advance_door_production(door_id, delta)
		if finished_this_frame:
			var fudge_to_spawn: int = GameState.finish_door_production(door_id)
			_refresh_door_visuals(door_id)
			for n in range(fudge_to_spawn):
				_spawn_fudge_under_door(door_id)
		else:
			_refresh_door_visuals(door_id)

func _update_door_decay_wait(delta: float) -> void:
	# Advances the inactivity gate for knock decay.
	# Once the gate opens, active decay removes one
	# stored knock per second and refreshes the bar with the normal tween speed.
	if delta <= 0.0:
		return

	for door_id in range(_doors.size()):
		if GameState.is_door_producing(door_id):
			continue
		if GameState.is_door_waiting_for_production_start(door_id):
			continue
		if GameState.get_knocks(door_id) <= 0:
			continue

		var knock_count_changed: bool = false
		if GameState.is_door_decay_active(door_id):
			knock_count_changed = GameState.advance_door_decay(door_id, delta)
		else:
			GameState.advance_door_decay_wait(door_id, delta)

		if knock_count_changed:
			_refresh_door_visuals(door_id)

# Centralized door visual refresh path.
# This is the single place that translates GameState's per-door runtime state
# into the current door UI appearance across idle knock progress, threshold
# waiting, and active production.
func _refresh_door_visuals(door_id: int, pulse_on_increase: bool = false) -> void:
	if door_id < 0 or door_id >= _doors.size():
		return

	var door := _doors[door_id]
	if door == null or not is_instance_valid(door):
		return

	var door_state: Dictionary = GameState.get_door_state(door_id)
	var current_knocks: int = int(door_state.get("knocks", 0))
	var is_waiting_for_production_start: bool = bool(door_state.get("is_waiting_for_production_start", false))
	var is_producing: bool = bool(door_state.get("is_producing", false))
	var production_remaining: float = float(door_state.get("production_remaining", 0.0))
	var knock_threshold: int = GameState.get_knocks_per_fudge()
	var fill_speed: float = GameState.get_knock_bar_fill_speed()
	var production_total: float = GameState.get_fudge_production_time()
	var current_fraction: float = 0.0
	if knock_threshold > 0:
		current_fraction = float(current_knocks) / float(knock_threshold)

	if is_producing:
		var production_fraction: float = 0.0
		if production_total > 0.0:
			production_fraction = clampf(production_remaining / production_total, 0.0, 1.0)
		door.set_knock_bar_visible(true)
		door.set_knock_bar_fill_color(Color(0.45, 0.28, 0.12, 1.0))
		door.set_knock_bar_text_visible(false)
		door.set_knock_bar_fraction(production_fraction)
		return

	if is_waiting_for_production_start:
		door.set_knock_bar_visible(true)
		door.set_knock_bar_fill_color(Color(0.18, 0.72, 0.22, 1.0))
		var show_waiting_text: bool = knock_threshold > 1
		door.set_knock_bar_text_visible(show_waiting_text)
		if show_waiting_text:
			door.set_knock_bar_text("%d/%d" % [current_knocks, knock_threshold])
		if fill_speed <= 0.0:
			door.set_knock_bar_fraction(1.0)
		else:
			door.tween_knock_bar_fraction(1.0, fill_speed)
		return

	if current_knocks <= 0:
		door.reset_knock_bar_visuals()
		return

	door.set_knock_bar_visible(true)
	door.set_knock_bar_fill_color(Color(0.18, 0.72, 0.22, 1.0))
	door.set_knock_bar_text_visible(true)
	door.set_knock_bar_text("%d/%d" % [current_knocks, knock_threshold])
	if fill_speed <= 0.0:
		door.set_knock_bar_fraction(current_fraction)
	else:
		door.tween_knock_bar_fraction(current_fraction, fill_speed)

	if pulse_on_increase:
		door.play_knock_bar_text_increase_pulse()

func _spawn_fudge_under_door(door_id: int) -> void:
	if door_id < 0 or door_id >= _doors.size() or _doors[door_id] == null:
		return

	var produced_fudge_type_id := GameState.roll_produced_fudge_type_id()
	var fudge_ctrl := _instantiate_fudge_control_for_type_id(produced_fudge_type_id, door_id)
	if fudge_ctrl == null:
		return

	# Spawn into DragLayer first so the "settle into feeding area" behavior matches
	# an out-of-bounds drag-drop release: it can tween while above UI, then re-enter
	# SpawnLayer once landed.
	drag_layer.add_child(fudge_ctrl)

	var fudge_size := _get_fudge_size_with_fallback(fudge_ctrl)
	var door_rect := _doors[door_id].get_global_rect()
	var spawn_x := door_rect.position.x
	var spawn_y := door_rect.position.y + door_rect.size.y - 100.0 - fudge_size.y
	fudge_ctrl.global_position = Vector2(spawn_x, spawn_y)

	# Treat door spawn like a raw drop placement:
	# settle into the feeding area, then let normal landing/overlap systems take over.
	call_deferred("_settle_fudge_into_feeding_area", fudge_ctrl)

func _on_fudge_drag_started(_fudge_self: Control, _door_id: int, fudge_ctrl: Control) -> void:
	# Drag behavior note:
	# While dragging, the fudge is moved into DragLayer so it renders above other UI.
	# Overlap checks intentionally ignore DragLayer occupants; we only consider SpawnLayer ("landed").
	# Occupant membership should be managed explicitly (removed on pickup, re-added when landed).
	#
	# Overwatch refresh:
	# Player pickup is an immediate availability change. Once the fudge leaves
	# landed feeding-area state, minion assignment should stop considering it
	# right away rather than waiting for release/settle/consume cleanup later.

	# While being dragged, it should not count as a landed feeding occupant.
	_unregister_feeding_occupant(fudge_ctrl)
	_clear_unattended_wild_rat_timer_for_fudge(fudge_ctrl)
	_request_minion_rat_overwatch_refresh()

	# Move to DragLayer so it draws above UI while dragging.
	_reparent_keep_global(fudge_ctrl, drag_layer)

func _on_fudge_drag_released(_fudge_self: Control, _door_id: int, fudge_ctrl: Control) -> void:
	# Release routing order:
	# 1) If this released fudge overlaps the active container AND the current
	#    fudge variant should route through container intake/conversion, hand it
	#    to the container system.
	# 2) Otherwise, continue the normal feeding-area landing flow unchanged.
	if _should_route_released_fudge_into_active_container(fudge_ctrl):
		_accept_fudge_into_active_container(fudge_ctrl)
		return

	# - ensure FeedingGuides layout is ready
	# - if not fully inside feeding area, tween to nearest valid pos (0.5s)
	# - treat the end state like a normal landed feeding object
	await _settle_fudge_into_feeding_area(fudge_ctrl)

func _settle_fudge_into_feeding_area(fudge_ctrl: Control) -> void:
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return
	if _is_fudge_in_container(fudge_ctrl):
		return
	if _is_fudge_carried(fudge_ctrl):
		return

	if feeding_guides == null or not is_instance_valid(feeding_guides):
		return

	# Wait until FeedingGuides has computed real rects.
	if feeding_guides.has_method("is_layout_ready") and not feeding_guides.call("is_layout_ready"):
		if feeding_guides.has_signal("feeding_area_ready"):
			await feeding_guides.feeding_area_ready

	var is_inside := false
	if feeding_guides.has_method("is_control_fully_inside_feeding_area"):
		is_inside = bool(feeding_guides.call("is_control_fully_inside_feeding_area", fudge_ctrl))

	# Intended landing:
	# - if already fully inside, intended landing is current position
	# - else clamp to nearest valid top-left that fully fits inside feeding area
	var intended_target := fudge_ctrl.global_position
	if not is_inside and feeding_guides.has_method("nearest_valid_pos_for_control"):
		intended_target = feeding_guides.call("nearest_valid_pos_for_control", fudge_ctrl, fudge_ctrl.global_position)

	# Try to land clean (non-overlapping) BEFORE we need bounce.
	# If intended landing overlaps any landed occupant (with 15px buffer), search nearby for a clean spot.
	var blockers := _all_landed_blockers_except(fudge_ctrl)
	var base_rect := fudge_ctrl.get_global_rect()
	var candidate_size := base_rect.size

	var final_target := intended_target
	if not _candidate_ok_against_blockers(intended_target, candidate_size, blockers, 15.0):
		var alt_v: Variant = _find_bounce_target_global_pos(fudge_ctrl, blockers, intended_target)
		if alt_v != null:
			final_target = alt_v

	# If we can land immediately (already inside + clean), do so without tween.
	if is_inside and final_target == fudge_ctrl.global_position:
		_reparent_keep_global(fudge_ctrl, spawn_layer)
		_register_feeding_occupant(fudge_ctrl)
		_on_feeding_object_placed(fudge_ctrl, "drag_release_inside")
		return

	# Otherwise, tween to final target (drift-back / clean-landing adjustment).
	await _tween_move_passive_feeding_object_to(
		fudge_ctrl,
		final_target,
		GameState.get_fudge_drift_seconds(),
		true,   # ensure_spawn_layer_on_finish
		"drag_release"
	)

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
	
# Returns true when a released fudge should be routed into the active container
# instead of going through the normal feeding-area settle logic.
#
# - release only
# - any positive overlap with the active container counts
# - regular fudge still requires open capacity
# - multi-value fudge routes even when the container is full so the intake seam
#   can decide between an intact rebound vs partial acceptance + decomposition
func _should_route_released_fudge_into_active_container(fudge_ctrl: Control) -> bool:
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return false
	if active_container == null or not is_instance_valid(active_container):
		return false
	if not _can_route_fudge_into_active_container(fudge_ctrl):
		return false

	var fudge_rect := fudge_ctrl.get_global_rect()
	var container_rect := active_container.get_global_rect()
	return fudge_rect.intersects(container_rect)
	
# --- Container-owned fudge state ---
#
# This is the source of truth for fudges that have been accepted into the active container.
# Once a fudge enters this list, it is no longer treated like normal feeding-area fudge.
func _sync_container_held_count() -> void:
	_prune_invalid_contained_fudges()
	if active_container != null and is_instance_valid(active_container):
		active_container.set_held_count(_get_contained_fudge_total_value_in_fudges())

func _get_contained_fudge_total_value_in_fudges() -> int:
	# Container capacity is authored in regular-fudge units, so all runtime
	# capacity checks read from the summed contained value instead of node count.
	var total_value: int = 0
	for fudge_ctrl in _contained_fudges:
		if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
			continue
		total_value += _get_fudge_value_in_fudges(fudge_ctrl)
	return total_value

func _prune_invalid_contained_fudges() -> void:
	for i in range(_contained_fudges.size() - 1, -1, -1):
		var f := _contained_fudges[i]
		if f == null or not is_instance_valid(f):
			_clear_trad_animal_assignment_for_fudge(f)
			_contained_fudges.remove_at(i)

func _build_fudge_type_sequence_for_total_value(total_value: int) -> Array[String]:
	# Container intake/release always decomposes value into regular 1-unit fudge
	# so contained stacks stay standard-only and any overflow spills back out as
	# loose standard fudge instead of re-forming special chunks.
	var out: Array[String] = []
	var remaining_value: int = maxi(0, total_value)
	if remaining_value <= 0:
		return out

	for _i in range(remaining_value):
		out.append(GameState.FUDGE_TYPE_REGULAR)

	return out

func _build_contained_fudge_type_sequence_for_total_value(total_value: int) -> Array[String]:
	return _build_fudge_type_sequence_for_total_value(total_value)

func _get_current_contained_fudge_type_sequence() -> Array[String]:
	var out: Array[String] = []
	for fudge_ctrl in _contained_fudges:
		if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
			continue
		out.append(_get_fudge_type_id(fudge_ctrl))
	return out

func _get_default_contained_fudge_spawn_origin() -> Vector2:
	if active_container == null or not is_instance_valid(active_container):
		return Vector2.ZERO
	var container_rect: Rect2 = active_container.get_global_rect()
	return container_rect.position + (container_rect.size * 0.5)

func _reconcile_contained_fudges_to_type_sequence(target_types: Array[String], spawn_origin: Vector2) -> void:
	# Reconciles the live contained nodes to a target type sequence while
	# preserving unchanged prefix/suffix nodes so normal add/pop operations only
	# touch the top of the stack.
	_prune_invalid_contained_fudges()
	var current_types: Array[String] = _get_current_contained_fudge_type_sequence()
	var prefix_count: int = 0
	var compare_count: int = mini(current_types.size(), target_types.size())
	while prefix_count < compare_count and current_types[prefix_count] == target_types[prefix_count]:
		prefix_count += 1

	var current_remaining_after_prefix: int = current_types.size() - prefix_count
	var target_remaining_after_prefix: int = target_types.size() - prefix_count
	var suffix_count: int = 0
	while (
		suffix_count < current_remaining_after_prefix
		and suffix_count < target_remaining_after_prefix
		and current_types[current_types.size() - 1 - suffix_count] == target_types[target_types.size() - 1 - suffix_count]
	):
		suffix_count += 1

	var remove_start: int = prefix_count
	var remove_end_exclusive: int = _contained_fudges.size() - suffix_count
	for i in range(remove_end_exclusive - 1, remove_start - 1, -1):
		var removed_fudge_ctrl := _contained_fudges[i] as Control
		_contained_fudges.remove_at(i)
		_clear_trad_animal_assignment_for_fudge(removed_fudge_ctrl)
		if removed_fudge_ctrl != null and is_instance_valid(removed_fudge_ctrl):
			removed_fudge_ctrl.queue_free()

	var insert_at: int = prefix_count
	var target_replace_end_exclusive: int = target_types.size() - suffix_count
	for i in range(prefix_count, target_replace_end_exclusive):
		var contained_fudge_ctrl := _instantiate_fudge_control_for_type_id(target_types[i])
		if contained_fudge_ctrl == null:
			continue

		spawn_layer.add_child(contained_fudge_ctrl)
		contained_fudge_ctrl.global_position = spawn_origin
		if contained_fudge_ctrl.has_method("mark_as_contained"):
			contained_fudge_ctrl.call("mark_as_contained")
		_contained_fudges.insert(insert_at, contained_fudge_ctrl)
		insert_at += 1

	_sync_container_held_count()

func _rebuild_contained_fudges_to_total_value(total_value: int, spawn_origin: Vector2 = Vector2.ZERO) -> void:
	var resolved_spawn_origin: Vector2 = spawn_origin if spawn_origin != Vector2.ZERO else _get_default_contained_fudge_spawn_origin()
	_reconcile_contained_fudges_to_type_sequence(
		_build_contained_fudge_type_sequence_for_total_value(total_value),
		resolved_spawn_origin
	)
	_reflow_all_contained_fudges_clean_layout()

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
	# Converts a loose feeding-area fudge into carried state.
	#
	# Responsibilities:
	# - stop landed-feeding-area participation
	# - stop unattended/assignment tracking that only makes sense for loose fudge
	# - move visuals into CarryLayer
	# - store carried state on the fudge scene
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
	# Returns a carried fudge to normal feeding-area ownership.
	#
	# This helper is specifically for the "back to world / back to feeding area"
	# path:
	# - collect -> eat switch while still inside the feeding area
	# - collect-mode overflow handling while still inside the feeding area
	# - defensive recovery if carry ownership is lost unexpectedly
	# - always re-enter through the normal settle flow so large fudge cannot be
	#   re-registered at an unreachable carried offset
	#
	# Container delivery is intentionally NOT handled here. Successful delivery
	# goes through the container-accept path instead of re-registering the fudge
	# as a landed feeding-area occupant.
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

func _can_route_fudge_into_active_container(fudge_ctrl: Control) -> bool:
	# Release/drop routing is slightly broader than literal container acceptance:
	# large-value fudge should still route into the intake/conversion seam even
	# when the active container has no room. That seam now decides whether the
	# result is:
	# - a standard-fudge intake split, or
	# - full rejection back into the feeding area as regular loose fudges.
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return false
	if _is_fudge_in_container(fudge_ctrl):
		return false
	if active_container == null or not is_instance_valid(active_container):
		return false
	if _is_multi_value_fudge(fudge_ctrl):
		return true
	return active_container.can_accept_more()

func _can_accept_fudge_into_active_container(fudge_ctrl: Control) -> bool:
	# - requires a valid fudge
	# - ignores fudges already contained
	# - checks the active container's real capacity state
	if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
		return false
	if _is_fudge_in_container(fudge_ctrl):
		return false
	if active_container == null or not is_instance_valid(active_container):
		return false
	return active_container.can_accept_more()

func _spawn_loose_fudge_sequence_from_conversion(fudge_type_ids: Array[String], spawn_pos: Vector2) -> void:
	# Spawns a typed loose sequence back into the feeding area. Both partial
	# intake overflow and container-capacity shrink reuse this landing path.
	if fudge_type_ids.is_empty():
		return

	var spacing_size := GameState.fudge_fallback_size_px
	for fudge_type_id in fudge_type_ids:
		var preview_ctrl := _instantiate_fudge_control_for_type_id(fudge_type_id)
		if preview_ctrl == null:
			continue
		spacing_size = Vector2(
			maxf(spacing_size.x, _get_fudge_size_with_fallback(preview_ctrl).x),
			maxf(spacing_size.y, _get_fudge_size_with_fallback(preview_ctrl).y)
		)
		preview_ctrl.queue_free()

	var columns: int = maxi(1, ceili(sqrt(float(fudge_type_ids.size()))))
	for i in range(fudge_type_ids.size()):
		var loose_fudge_ctrl := _instantiate_fudge_control_for_type_id(fudge_type_ids[i])
		if loose_fudge_ctrl == null:
			continue

		var col: int = i % columns
		var row: int = floori(float(i) / float(columns))
		var offset := Vector2(float(col) * (spacing_size.x * 0.35), float(row) * (spacing_size.y * 0.20))
		drag_layer.add_child(loose_fudge_ctrl)
		loose_fudge_ctrl.global_position = spawn_pos + offset
		call_deferred("_settle_fudge_into_feeding_area", loose_fudge_ctrl)

func _accept_fudge_into_active_container(fudge_ctrl: Control) -> void:
	# Moves loose fudge into the container system.
	# The container tracks occupancy in regular-fudge units, then reconciles the
	# visible contained nodes to a stable regular-only stack when that total changes.
	#
	# Outcome split:
	# - accepted_count > 0: add that accepted value into the contained stack
	# - overflow_count > 0: re-spawn the rejected remainder as loose regular fudges
	# - accepted_count == 0 for non-regular fudge: spill the full value back out as loose regular fudges
	# - accepted_count == 0 for regular fudge: rebound the original node intact
	if not _can_route_fudge_into_active_container(fudge_ctrl):
		return

	var intake_origin: Vector2 = fudge_ctrl.global_position
	var fudge_value_in_fudges: int = _get_fudge_value_in_fudges(fudge_ctrl)
	var current_total_value: int = _get_contained_fudge_total_value_in_fudges()
	var is_multi_value_input: bool = _is_multi_value_fudge(fudge_ctrl)

	# Container fudge should no longer participate in feeding-area systems.
	_clear_wild_rat_tracking_for_fudge(fudge_ctrl)
	_clear_minion_rat_tracking_for_fudge(fudge_ctrl)
	_unregister_feeding_occupant(fudge_ctrl)
	_feeding_in_motion.erase(fudge_ctrl)
	_bounce_chain_depth_by_ctrl.erase(fudge_ctrl)
	var carried_idx := _carried_fudges.find(fudge_ctrl)
	if carried_idx != -1:
		_carried_fudges.remove_at(carried_idx)

	var remaining_capacity: int = max(0, active_container.get_capacity() - current_total_value)
	var accepted_count: int = mini(fudge_value_in_fudges, remaining_capacity)
	var overflow_count: int = maxi(0, fudge_value_in_fudges - accepted_count)

	if accepted_count <= 0:
		# Full rejection from special fudge still decomposes through the container
		# seam so the result stays standard-only. Regular fudge keeps its original
		# node because that is already a 1-unit loose fudge.
		if is_multi_value_input:
			if is_instance_valid(fudge_ctrl):
				fudge_ctrl.queue_free()
			_spawn_loose_fudge_sequence_from_conversion(
				_build_fudge_type_sequence_for_total_value(overflow_count),
				intake_origin
			)
			_request_minion_rat_overwatch_refresh()
			return

		call_deferred("_settle_fudge_into_feeding_area", fudge_ctrl)
		_request_minion_rat_overwatch_refresh()
		return

	if is_instance_valid(fudge_ctrl):
		fudge_ctrl.queue_free()

	_rebuild_contained_fudges_to_total_value(current_total_value + accepted_count, intake_origin)
	if overflow_count > 0:
		_spawn_loose_fudge_sequence_from_conversion(
			_build_fudge_type_sequence_for_total_value(overflow_count),
			intake_origin
		)

	_request_minion_rat_overwatch_refresh()
	_sync_trad_animal_container_fudge_assignments()
	
func _pop_container_overflow_fudge_value_for_active_capacity() -> int:
	# If the active container becomes smaller than the current contained value,
	# shrink the contained stack and return the rejected value so it can spill
	# back into the feeding area as loose chunks.
	_prune_invalid_contained_fudges()

	if active_container == null or not is_instance_valid(active_container):
		return 0

	var current_total_value: int = _get_contained_fudge_total_value_in_fudges()
	var allowed_value: int = max(0, active_container.get_capacity())
	var overflow_value: int = maxi(0, current_total_value - allowed_value)
	if overflow_value <= 0:
		return 0

	_rebuild_contained_fudges_to_total_value(current_total_value - overflow_value)
	_sync_trad_animal_container_fudge_assignments()
	return overflow_value

func _release_overflow_fudges_from_container(overflow_value: int) -> void:
	# Container-shrink overflow re-enters the world as loose regular fudges so
	# container capacity changes never preserve legacy special contained chunks.
	if overflow_value <= 0:
		return
	_spawn_loose_fudge_sequence_from_conversion(
		_build_fudge_type_sequence_for_total_value(overflow_value),
		_get_default_contained_fudge_spawn_origin()
	)

func _contained_fudges_line() -> String:
	_prune_invalid_contained_fudges()
	if _contained_fudges.is_empty():
		return "Contained_Fudges = (none)"

	var parts: Array[String] = []
	for i in range(_contained_fudges.size()):
		var fudge_ctrl := _contained_fudges[i] as Control
		parts.append(
			"%d:%s/%s/%d" % [
				i,
				fudge_ctrl.name,
				_get_fudge_type_id(fudge_ctrl),
				_get_fudge_value_in_fudges(fudge_ctrl),
			]
		)
	return "Contained_Fudges = " + ", ".join(parts)
	
# --- clean-layout reflow for all contained fudges ---
#
# Every time the contained stack changes, we recalculate the append-only slot
# layout and tween only the nodes whose target positions actually changed.
func _reflow_all_contained_fudges_clean_layout() -> void:
	_prune_invalid_contained_fudges()
	if active_container == null or not is_instance_valid(active_container):
		return
	if _contained_fudges.is_empty():
		return

	var slot_positions: Array[Vector2] = _build_clean_layout_positions_for_contained_fudges()
	var count: int = min(_contained_fudges.size(), slot_positions.size())

	for i in range(count):
		var fudge_ctrl: Control = _contained_fudges[i] as Control
		if fudge_ctrl == null or not is_instance_valid(fudge_ctrl):
			continue

		# Ensure fudge visually sits over the container sprite/rect.
		fudge_ctrl.z_index = max(fudge_ctrl.z_index, active_container.z_index + 1)
		var target_pos: Vector2 = slot_positions[i]
		if fudge_ctrl.global_position.distance_to(target_pos) <= 0.1:
			fudge_ctrl.global_position = target_pos
			continue

		var tween := create_tween()
		tween.set_trans(Tween.TRANS_SINE)
		tween.set_ease(Tween.EASE_OUT)
		tween.tween_property(fudge_ctrl, "global_position", target_pos, 0.35)

# Builds append-only slot positions for the current contained fudges.
# Each returned Vector2 is a top-left GLOBAL position corresponding to the fudge
# at the same index in _contained_fudges, preserving bottom-up / left-to-right
# add order and top-down / right-to-left removal order.
func _build_clean_layout_positions_for_contained_fudges() -> Array[Vector2]:
	var positions: Array[Vector2] = []
	_prune_invalid_contained_fudges()

	if active_container == null or not is_instance_valid(active_container):
		return positions
	if _contained_fudges.is_empty():
		return positions

	var container_rect := active_container.get_global_rect()
	var inner_left := container_rect.position.x + 15.0
	var inner_right := container_rect.position.x + container_rect.size.x - 15.0
	var inner_top := container_rect.position.y + 15.0
	var inner_bottom := container_rect.position.y + container_rect.size.y - 15.0
	var inner_width := inner_right - inner_left
	var inner_height := inner_bottom - inner_top
	var v_gap := 0.0

	# Contained fudge should now be regular-only, but size to the largest live
	# footprint defensively in case older runtime nodes survive until rebuild.
	var fudge_w: float = 0.0
	var fudge_h: float = 0.0
	for contained_fudge_ctrl in _contained_fudges:
		var fudge_size := _get_fudge_size_with_fallback(contained_fudge_ctrl as Control)
		fudge_w = maxf(fudge_w, fudge_size.x)
		fudge_h = maxf(fudge_h, fudge_size.y)

	if fudge_w <= 0.0 or fudge_h <= 0.0:
		for f in _contained_fudges:
			positions.append((f as Control).global_position)
		return positions

	var max_rows := _get_container_clean_slot_count_along_axis(inner_height, fudge_h, v_gap)
	max_rows = max(1, max_rows)
	var target_row_capacities := _build_container_target_row_capacities(
		active_container.get_capacity(),
		max_rows
	)

	var row_members := _build_container_row_members_from_targets(
		_contained_fudges.size(),
		target_row_capacities
	)

	# Build final positions row by row.
	# Rows stack upward from the bottom of the container and stay anchored to the
	# inner-left edge so rows only settle in one direction as counts change.
	for row in range(row_members.size()):
		var members: Array = row_members[row]
		var items_in_row: int = members.size()
		if items_in_row <= 0:
			continue

		var row_y: float = inner_bottom - fudge_h - float(row) * (fudge_h + v_gap)
		# Lock row spacing to that row's full target allotment so partially filled
		# rows stay left-aligned and use the same overlap they will have when full.
		var row_target: int = 0
		if row < target_row_capacities.size():
			row_target = max(0, target_row_capacities[row])
		var spacing_slot_count: int = max(items_in_row, row_target)
		var step_x: float = _get_container_row_step_x(inner_width, fudge_w, spacing_slot_count)

		for col in range(items_in_row):
			var fudge_index: int = members[col]
			var slot_x: float = inner_left + float(col) * step_x
			var fudge_ctrl := _contained_fudges[fudge_index] as Control
			var fudge_size := _get_fudge_size_with_fallback(fudge_ctrl)
			var x: float = slot_x + (fudge_w - fudge_size.x) * 0.5
			var y: float = row_y + (fudge_h - fudge_size.y)

			# Ensure positions array aligns to contained-fudge indices.
			while positions.size() <= fudge_index:
				positions.append(Vector2.ZERO)
			positions[fudge_index] = Vector2(x, y)

	return positions

func _get_container_clean_slot_count_along_axis(
	available_span: float,
	item_span: float,
	gap: float
) -> int:
	# Counts how many items fit cleanly along one axis.
	#
	# We do this with an iterative fit check instead of floor-based division so
	# exact-fit cases remain stable even when Control/global-rect math produces
	# tiny float drift such as 95.99999 instead of 96.0.
	if available_span <= 0.0 or item_span <= 0.0:
		return 1

	var count: int = 0
	var used_span: float = 0.0
	const FIT_EPSILON: float = 0.01

	while true:
		var next_used_span: float = item_span
		if count > 0:
			next_used_span = used_span + gap + item_span

		if next_used_span > available_span + FIT_EPSILON:
			break

		used_span = next_used_span
		count += 1

	return max(1, count)

func _build_container_target_row_capacities(
	total_capacity: int,
	row_count: int
) -> Array[int]:
	# Splits the authored capacity across every row that fits in the active
	# container. Bottom rows get the extra items so any partially filled state
	# leaves the shortest rows at the top.
	var out: Array[int] = []
	var clamped_row_count: int = max(1, row_count)
	var clamped_total_capacity: int = max(0, total_capacity)
	var base_items_per_row: int = floori(float(clamped_total_capacity) / float(clamped_row_count))
	var remainder_rows: int = clamped_total_capacity % clamped_row_count
	for row in range(clamped_row_count):
		var items_in_row: int = base_items_per_row
		if row < remainder_rows:
			items_in_row += 1
		out.append(items_in_row)
	return out

func _build_container_row_members_from_targets(
	total_count: int,
	target_row_capacities: Array[int]
) -> Array[Array]:
	# Assigns contained-fudge indices sequentially against the row targets so
	# runtime adds fill the bottom row first, then climb upward. If runtime state
	# ever exceeds authored capacity, only the top row absorbs the spill.
	var row_members: Array[Array] = []
	for _row in range(target_row_capacities.size()):
		row_members.append([])

	if total_count <= 0 or row_members.is_empty():
		return row_members

	var next_index: int = 0
	for row in range(row_members.size()):
		if next_index >= total_count:
			break

		var remaining_items: int = total_count - next_index
		var row_target: int = max(0, target_row_capacities[row])
		var items_in_row: int = mini(remaining_items, row_target)

		for _i in range(items_in_row):
			row_members[row].append(next_index)
			next_index += 1

	if next_index < total_count:
		var top_row_index: int = row_members.size() - 1
		while next_index < total_count:
			row_members[top_row_index].append(next_index)
			next_index += 1

	return row_members

func _get_container_row_step_x(
	available_width: float,
	item_width: float,
	slot_count: int
) -> float:
	# Computes the left-to-right step for a row from its full planned slot count
	# so partial rows can fill from the left using their eventual overlap amount.
	if slot_count <= 1:
		return 0.0
	return maxf(0.0, (available_width - item_width) / float(slot_count - 1))

# --- Passive feeding object motion (tween moves) ---
#
# Used for any passive object that needs to move via tween while remaining in the feeding system
# (for example drift-back or bounce).
#
# Behavior:
# - Marks ctrl as "in motion" so we can ignore re-entrant logic during the move.
# - Temporarily disables mouse interaction (mirrors drift-back/drag behavior).
# - Removes ctrl from _feeding_occupants while moving (it is not "landed").
# - Tweens global_position to target.
# - On finish: restores interaction, optionally reparents to SpawnLayer, re-registers as occupant,
#   and then fires the normal landed-placement event.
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

	# Temporarily disable interaction.
	var old_filter := ctrl.mouse_filter
	ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# While moving, it should not count as a landed occupant.
	_unregister_feeding_occupant(ctrl)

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
	feeding_overlap_changed.emit(_last_overlap_pairs, _feeding_occupants)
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
	# - If overlaps exist, attempt bounce search (150/300/600/1200; 12 tries each; 15px buffer).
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
		_request_minion_rat_overwatch_refresh()
		return

	# IMPORTANT: target search must avoid ALL landed occupants, not just the ones
	# currently overlapping ctrl, otherwise we can bounce into a different occupant.
	var all_blockers := _all_landed_blockers_except(ctrl)

	var target_v: Variant = _find_bounce_target_global_pos(ctrl, all_blockers)
	if target_v == null:
		_request_minion_rat_overwatch_refresh()
		return
	if _get_bounce_chain_depth(ctrl) >= 3:
		_request_minion_rat_overwatch_refresh()
		return

	_increment_bounce_chain_depth(ctrl)

	# Bounce move: do not perform any special timer reset; just land normally.
	await _tween_move_passive_feeding_object_to(
		ctrl,
		target_v,
		GameState.get_fudge_drift_seconds(),
		true,
		"bounce_landed"
	)
	_request_minion_rat_overwatch_refresh()

func _expanded_rect(r: Rect2, pad: float) -> Rect2:
	# Expands rect outwards by pad pixels on all sides.
	return Rect2(r.position - Vector2(pad, pad), r.size + Vector2(pad * 2.0, pad * 2.0))

func _candidate_ok_against_blockers(
		candidate_global_pos: Vector2,
		candidate_size: Vector2,
		blockers: Array[Control],
		buffer_px: float
	) -> bool:
	# Candidate rect must not intersect any blocker rect expanded by buffer_px.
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
	return true

func _find_bounce_target_global_pos(
		ctrl: Control,
		blockers: Array[Control],
		origin_override: Variant = null
	) -> Variant:
	# Returns a Vector2 global_position if found, else null (meaning "allow overlap").
	#
	# Search spec (per your requirements):
	# - radii: 150 / 300 / 600 / 1200 px
	# - 12 attempts per radius
	# - must be fully contained in feeding area (via FeedingGuides)
	# - must be >= 15px edge-to-edge from ALL blockers (implemented by expanding blocker rects)
	if ctrl == null or not is_instance_valid(ctrl):
		return null

	# Use the actual on-screen rect size (more reliable than ctrl.size if scaling/anchors change).
	var base_rect := ctrl.get_global_rect()
	var candidate_size := base_rect.size
	var origin := ctrl.global_position
	if origin_override != null:
		origin = origin_override

	var radii := [80.0, 150.0, 300.0, 600.0]
	var attempts_per_radius := 12
	var buffer_px := 15.0

	for r in radii:
		for _i in range(attempts_per_radius):
			# Random point within a circle (uniform-ish enough for our needs).
			var ang := _rng.randf_range(0.0, TAU)
			var dist := _rng.randf_range(0.0, r)
			var raw := origin + Vector2(cos(ang), sin(ang)) * dist

			# Clamp to a fully valid (fully contained) feeding-area position.
			var clamped := raw
			if feeding_guides != null and is_instance_valid(feeding_guides) and feeding_guides.has_method("nearest_valid_pos_for_control"):
				clamped = feeding_guides.call("nearest_valid_pos_for_control", ctrl, raw)

			# Reject if too close to any blocker (15px+ edge buffer).
			if _candidate_ok_against_blockers(clamped, candidate_size, blockers, buffer_px):
				return clamped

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

# --- Landing reservations (Option C groundwork) ---
func _reserve_landing_rect_for(ctrl: Control, landing_top_left_global: Vector2) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	var rid := ctrl.get_instance_id()
	_landing_reservations[rid] = Rect2(landing_top_left_global, ctrl.size)

func _release_reservation_for(ctrl: Control) -> void:
	if ctrl == null:
		return
	var rid := ctrl.get_instance_id()
	if _landing_reservations.has(rid):
		_landing_reservations.erase(rid)

func _nearest_valid_top_left_for_size_global(candidate_size: Vector2, desired_top_left: Vector2) -> Vector2:
	# Generic "fit this top-left rect fully inside the feeding area" helper.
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
	# Preferred behavior for shiny-object drops:
	# - keep the row centered above the animal on the x axis if possible
	# - solve using the nearest y position that fully fits in the feeding area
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
	var radii := [80.0, 150.0, 300.0, 600.0]
	var attempts_per_radius := 12
	var buffer_px := 15.0

	for r in radii:
		for _i in range(attempts_per_radius):
			var ang: float = _rng.randf_range(0.0, TAU)
			var dist: float = _rng.randf_range(0.0, r)
			var raw: Vector2 = origin + Vector2(cos(ang), sin(ang)) * dist
			var clamped: Vector2 = _nearest_valid_top_left_for_size_global(candidate_size, raw)
			if _candidate_ok_against_blockers(clamped, candidate_size, blockers, buffer_px):
				return clamped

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
		old_filters[ctrl] = ctrl.mouse_filter
		ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_unregister_feeding_occupant(ctrl)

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
			_feeding_in_motion.erase(ctrl)
		_check_feeding_overlaps()
		# Grouped collectibles were in motion when first spawned, so the earlier
		# spawn-time refresh sees them as ineligible. Refresh again now that they
		# have actually landed and can be claimed.
		_request_minion_rat_overwatch_refresh()
	)

func _spawn_resource_collectible_group_above_actor(
	resource_key: String,
	count: int,
	actor_rect: Rect2,
	resource_variant_id: String = GameState.RESOURCE_VARIANT_BASE
) -> void:
	# Spawns a collectible row as a group:
	# - starts directly above the actor on the x axis
	# - lands in the nearest y-valid place in the feeding area
	# - if the intended landing overlaps passive blockers, pick a nearby clean
	#   landing using the same style of bounce-search logic
	if count <= 0:
		return

	var scene_to_spawn: PackedScene = _get_collectible_scene_for_resource_variant(resource_key, resource_variant_id)
	if scene_to_spawn == null:
		push_error("Main: no collectible scene is registered for resource '%s' variant '%s'." % [resource_key, resource_variant_id])
		return

	var preview := scene_to_spawn.instantiate() as Control
	if preview == null:
		push_error("Main: collectible scene for resource '%s' did not instantiate as Control." % resource_key)
		return

	var collectible_size: Vector2 = Vector2(18.0, 18.0)
	if preview.size != Vector2.ZERO:
		collectible_size = preview.size
	elif preview.custom_minimum_size != Vector2.ZERO:
		collectible_size = preview.custom_minimum_size
	preview.queue_free()

	var row_width: float = float(count) * collectible_size.x + float(maxi(0, count - 1)) * CRUMB_GAP_X
	var row_size: Vector2 = Vector2(row_width, collectible_size.y)
	var start_origin: Vector2 = Vector2(
		actor_rect.get_center().x - row_width * 0.5,
		actor_rect.position.y - collectible_size.y - 8.0
	)

	var landing_origin: Vector2 = _nearest_valid_group_row_top_left_above_actor_x(row_size, start_origin)
	var blockers: Array[Control] = _all_landed_blockers_except(null)
	if not _candidate_ok_against_blockers(landing_origin, row_size, blockers, 15.0):
		var alt_v: Variant = _find_bounce_target_global_pos_for_size(row_size, blockers, landing_origin)
		if alt_v != null:
			landing_origin = alt_v

	var controls: Array[Control] = []
	var target_positions: Array[Vector2] = []

	for i in range(count):
		var collectible = scene_to_spawn.instantiate()
		var collectible_ctrl := collectible as Control
		if collectible_ctrl == null:
			continue
		_configure_resource_collectible_instance(collectible_ctrl, resource_key, resource_variant_id)

		spawn_layer.add_child(collectible)
		_active_collectibles += 1
		collectible.tree_exited.connect(_on_collectible_tree_exited)
		_register_feeding_occupant(collectible_ctrl)

		var x_offset: float = float(i) * (collectible_size.x + CRUMB_GAP_X)
		var start_pos: Vector2 = start_origin + Vector2(x_offset, 0.0)
		var target_pos: Vector2 = landing_origin + Vector2(x_offset, 0.0)

		collectible_ctrl.global_position = start_pos
		controls.append(collectible_ctrl)
		target_positions.append(target_pos)

	_tween_move_passive_feeding_group_to(
		controls,
		target_positions,
		GameState.get_fudge_drift_seconds(),
		true
	)

	# New loose resources are now valid minion overwatch targets.
	# Request a reassignment pass immediately so idle minions can switch over
	# instead of waiting for some unrelated later event.
	_request_minion_rat_overwatch_refresh()

func _spawn_resource_collectibles_at(
	resource_key: String,
	count: int,
	start_pos: Vector2,
	resource_variant_id: String = GameState.RESOURCE_VARIANT_BASE
) -> void:
	# Spawns world collectibles for a specific resource key using the registered
	# collectible scene for that resource.
	#
	# This makes the spawn path explicitly resource-driven instead of scene-name-
	# driven
	var scene_to_spawn := _get_collectible_scene_for_resource_variant(resource_key, resource_variant_id)
	if scene_to_spawn == null:
		push_error("Main: no collectible scene is registered for resource '%s' variant '%s'." % [resource_key, resource_variant_id])
		return

	_spawn_collectible_row(
		scene_to_spawn,
		resource_key,
		resource_variant_id,
		count,
		start_pos,
		"Main: collectible scene lookup failed for resource '%s' variant '%s'." % [resource_key, resource_variant_id]
	)

func _spawn_collectible_row(
	scene_to_spawn: PackedScene,
	resource_key: String,
	resource_variant_id: String,
	count: int,
	start_pos: Vector2,
	missing_scene_error: String
) -> void:
	# Spawns a left-to-right row of collectible scenes, registers them with the
	# Feeding Area systems, and applies the normal overlap-placement handling.
	#
	# This is generic world-spawn plumbing. Resource/source-specific wrappers
	# decide which scene to use and how many to spawn.
	if scene_to_spawn == null:
		push_error(missing_scene_error)
		return
	if count <= 0:
		return

	var x := start_pos.x
	var y := start_pos.y

	for i in range(count):
		var collectible = scene_to_spawn.instantiate()
		var collectible_ctrl := collectible as Control
		if collectible_ctrl != null:
			_configure_resource_collectible_instance(collectible_ctrl, resource_key, resource_variant_id)
		spawn_layer.add_child(collectible)

		_active_collectibles += 1
		collectible.tree_exited.connect(_on_collectible_tree_exited)
		if collectible_ctrl != null:
			_register_feeding_occupant(collectible_ctrl)

		var collectible_size := Vector2(18, 18) # fallback if the scene has no configured size
		if collectible_ctrl != null:
			# Prefer the scene's actual configured size.
			if collectible_ctrl.size != Vector2.ZERO:
				collectible_size = collectible_ctrl.size
			elif collectible_ctrl.custom_minimum_size != Vector2.ZERO:
				collectible_size = collectible_ctrl.custom_minimum_size

			collectible_ctrl.global_position = Vector2(x + i * (collectible_size.x + CRUMB_GAP_X), y)

			# Spawn placement event: if it spawned overlapping anything, it may bounce.
			_on_feeding_object_placed(collectible_ctrl, "collectible_spawn")

	# New loose resources are now valid minion overwatch targets.
	_request_minion_rat_overwatch_refresh()

func _spawn_crumbs_at(start_pos: Vector2) -> void:
	var min_c := GameState.get_crumbs_min()
	var max_c := GameState.get_crumbs_max()
	if max_c < min_c:
		# Defensive: keep the game running even if values are misconfigured later.
		var tmp := min_c
		min_c = max_c
		max_c = tmp

	var count := _rng.randi_range(min_c, max_c)
	_spawn_resource_collectibles_at(GameState.RES_CHEESE_CRUMBS, count, start_pos)

func _on_collectible_tree_exited() -> void:
	_active_collectibles = maxi(0, _active_collectibles - 1)
	_check_feeding_overlaps()
	_request_minion_rat_overwatch_refresh()

func _on_add_door_button_pressed() -> void:
	# New door gets the next available id
	var new_door_id := GameState.get_door_count()

	# Ensure GameState can store this new door's knocks
	GameState.ensure_door_count(new_door_id + 1)

	# Create the door, assign its id, wire its signal, and add to the row
	var door := door_scene.instantiate() as Control
	_register_door(door, new_door_id)

	# Refresh the label so the new door appears with its own line
