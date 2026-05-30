extends Node

# --- UI layout constants (reference pixels; rely on project stretch settings to scale) ---
# Keep these numbers as "1080p reference" values so the layout stays proportionally identical at 4K.
const UI_MARGIN_PX: int = 15
const UI_REF_WIDTH_PX: int = 1920
const UI_REF_HEIGHT_PX: int = 1080

# --- Balance / tuning knobs (easy to wire into upgrades later) ---
# Tracked-upgrade reminder colors. The light/dark defaults are 25% lighter and
# 25% darker than the base purple so all tracked UI can be retuned in one place.
var tracked_upgrade_purple_color: Color = Color(0.48, 0.20, 0.72, 1.0)
var tracked_upgrade_pulse_loop_seconds: float = 1.0
var tracked_upgrade_pulse_light_color: Color = Color(0.61, 0.40, 0.79, 1.0)
var tracked_upgrade_pulse_dark_color: Color = Color(0.36, 0.15, 0.54, 1.0)
var _tracked_upgrade_pulse_elapsed_seconds: float = 0.0

func advance_tracked_upgrade_pulse(delta: float) -> void:
	# Advances the shared tracked-upgrade pulse clock in real seconds so HUD and
	# tree reminders stay in the same color phase.
	if delta <= 0.0:
		return
	var loop_seconds: float = maxf(0.01, tracked_upgrade_pulse_loop_seconds)
	_tracked_upgrade_pulse_elapsed_seconds = fposmod(_tracked_upgrade_pulse_elapsed_seconds + delta, loop_seconds)

func get_tracked_upgrade_pulse_color(invert_phase: bool = false) -> Color:
	# Returns the current smooth ping-pong color between the authored dark and
	# light tracked-upgrade pulse endpoints.
	var loop_seconds: float = maxf(0.01, tracked_upgrade_pulse_loop_seconds)
	var phase: float = fposmod(_tracked_upgrade_pulse_elapsed_seconds, loop_seconds) / loop_seconds
	var light_weight: float = (cos(phase * TAU) + 1.0) * 0.5
	if invert_phase:
		light_weight = 1.0 - light_weight
	return tracked_upgrade_pulse_dark_color.lerp(tracked_upgrade_pulse_light_color, light_weight)

# Legacy minion fudge type ids. The old door/fudge loop is disconnected; these
# remain only so dormant minion helpers parse until that code is deleted.
const FUDGE_TYPE_REGULAR: String = "regular"
const FUDGE_TYPE_SUPER: String = "super"
const FUDGE_TYPE_MEGA: String = "mega"
const RESOURCE_VARIANT_BASE: String = "base"
const RESOURCE_VARIANT_SUPER: String = "super"
const RESOURCE_VARIANT_MEGA: String = "mega"
const SEED_TYPE_WHEAT: String = "wheat"
const SEED_TYPE_GRASS: String = "grass"
const CROP_TYPE_WHEAT: String = "wheat"
const CROP_TYPE_GRASS: String = "grass"
const PREY_TYPE_HORSE: String = "horse"
const PREY_TYPE_COW: String = "cow"
const SEED_TYPE_IDS: Array[String] = [
	SEED_TYPE_WHEAT,
	SEED_TYPE_GRASS,
]
const PREY_TYPE_IDS: Array[String] = [
	PREY_TYPE_HORSE,
	PREY_TYPE_COW,
]
const CROP_TYPE_IDS: Array[String] = [
	CROP_TYPE_WHEAT,
	CROP_TYPE_GRASS,
]
# Special-fudge values remain only for dormant minion job calculations.
var super_fudge_value_in_fudges: int = 5
var mega_fudge_value_in_fudges: int = 25

# Dormant minion fudge sizing fallback.
var fudge_fallback_size_px: Vector2 = Vector2(96, 48)

var resource_collectible_despawn_seconds: float = 10.0
var generic_seed_growth_seconds: float = 2.0
var generic_crop_capacity: int = 5
var generic_seed_output_count: int = 1

# --- Entity movement easing ---
# Shared ramp profile applied to every entity that walks toward a target
# (prey, bone slaves, future creatures). One knob set here retunes them all.
var movement_ramp_seconds: float = 0.35
var movement_ramp_start_fraction: float = 0.25

# --- Crop field plot tuning ---
# The crop field always builds CROP_FIELD_MAX_PLOTS plots in a fixed grid; the
# number that are currently visible/accept seeds is gated by
# `crop_field_plot_count` plus any upgrade-driven additions. Plots unlock in
# the authored CROP_PLOT_UNLOCK_ORDER (corners first, corner-adjacent edges
# next, remaining edges, then the center 2x2) so the visible pattern fills
# the field symmetrically as the count grows.
const CROP_FIELD_COLUMNS: int = 4
const CROP_FIELD_ROWS: int = 4
const CROP_FIELD_MAX_PLOTS: int = CROP_FIELD_COLUMNS * CROP_FIELD_ROWS
# 1-based (col, row) coords. Index N in this list is the Nth plot to unlock.
const CROP_PLOT_UNLOCK_ORDER: Array[Vector2i] = [
	Vector2i(1, 1), Vector2i(4, 1), Vector2i(4, 4), Vector2i(1, 4),
	Vector2i(2, 1), Vector2i(4, 2), Vector2i(3, 4), Vector2i(1, 3),
	Vector2i(3, 1), Vector2i(4, 3), Vector2i(2, 4), Vector2i(1, 2),
	Vector2i(2, 2), Vector2i(3, 2), Vector2i(3, 3), Vector2i(2, 3),
]
# Base plot count (1..CROP_FIELD_MAX_PLOTS). Tune freely here for local dev;
# upgrades stack on top through the "crop_field_plot_count" tuning key.
var crop_field_plot_count: int = 14
var prey_animal_fa_cap: int = 6
var prey_spawn_min_seconds: float = 0.5
var prey_spawn_max_seconds: float = 1.0
var horse_eat_time_seconds: float = 2.0
var horse_eat_capacity: int = 3
var horse_move_speed_px_per_second: float = 250.0
var horse_fattened_speed_reduction_percent: float = 25.0
var horse_spawn_weight: int = 50
var horse_creature_satiety_points: int = 1
var horse_bones_min_drop: int = 2
var horse_bones_max_drop: int = 3
var horse_viscera_min_drop: int = 1
var horse_viscera_max_drop: int = 2
var horse_mane_min_drop: int = 0
var horse_mane_max_drop: int = 1
var cow_eat_time_seconds: float = 2.0
var cow_eat_capacity: int = 3
var cow_move_speed_px_per_second: float = 250.0
var cow_fattened_speed_reduction_percent: float = 25.0
var cow_spawn_weight: int = 50
var cow_creature_satiety_points: int = 1
var cow_bones_min_drop: int = 1
var cow_bones_max_drop: int = 2
var cow_viscera_min_drop: int = 2
var cow_viscera_max_drop: int = 3
var cow_hide_min_drop: int = 0
var cow_hide_max_drop: int = 1
var _satiety_seed_output_bonus: int = 0
var _satiety_crop_capacity_bonus: int = 0

func get_generic_seed_growth_seconds() -> float:
	# Temporary crop-loop tuning for generic seeds until typed seeds/crops arrive.
	return maxf(0.0, generic_seed_growth_seconds)

func get_generic_crop_capacity() -> int:
	return maxi(0, generic_crop_capacity + _satiety_crop_capacity_bonus)

func get_seed_output_count() -> int:
	return maxi(1, generic_seed_output_count + _satiety_seed_output_bonus)

func get_crop_field_plot_count() -> int:
	# Active number of unlocked crop plots, clamped to the authored grid size.
	# Base tuning + upgrade bonus together decide how many plots are visible
	# and able to accept seeds at any moment.
	return clampi(
		crop_field_plot_count + get_tuning_int_bonus("crop_field_plot_count"),
		1,
		CROP_FIELD_MAX_PLOTS,
	)

func set_crop_field_plot_count(value: int) -> void:
	# Allows runtime callers (debug tools, dev overlays) to change the base
	# crop-plot count and notify the crop field through the standard signal.
	var new_value: int = clampi(value, 1, CROP_FIELD_MAX_PLOTS)
	if crop_field_plot_count == new_value:
		return
	var old_count: int = get_crop_field_plot_count()
	crop_field_plot_count = new_value
	_emit_crop_field_plot_count_changed_if_needed(old_count)

func get_crop_plot_unlock_priority(grid_pos: Vector2i) -> int:
	# Returns the unlock-order index (0 = unlocks first) for a given 1-based
	# (col, row) grid position, or CROP_FIELD_MAX_PLOTS for any position not
	# in the authored order (effectively "never unlocks").
	var index: int = CROP_PLOT_UNLOCK_ORDER.find(grid_pos)
	if index < 0:
		return CROP_FIELD_MAX_PLOTS
	return index

func is_crop_plot_unlocked_for_priority(unlock_priority: int) -> bool:
	# Convenience predicate so crop_field.gd does not have to recompute the
	# comparison against the current count in multiple places.
	return unlock_priority < get_crop_field_plot_count()

func normalize_seed_type_id(seed_type_id: String) -> String:
	match String(seed_type_id).strip_edges().to_lower():
		SEED_TYPE_GRASS:
			return SEED_TYPE_GRASS
		_:
			return SEED_TYPE_WHEAT

func normalize_crop_type_id(crop_type_id: String) -> String:
	match String(crop_type_id).strip_edges().to_lower():
		CROP_TYPE_GRASS:
			return CROP_TYPE_GRASS
		_:
			return CROP_TYPE_WHEAT

func normalize_prey_type_id(prey_type_id: String) -> String:
	match String(prey_type_id).strip_edges().to_lower():
		PREY_TYPE_COW:
			return PREY_TYPE_COW
		_:
			return PREY_TYPE_HORSE

func get_crop_type_for_seed(seed_type_id: String) -> String:
	match normalize_seed_type_id(seed_type_id):
		SEED_TYPE_GRASS:
			return CROP_TYPE_GRASS
		_:
			return CROP_TYPE_WHEAT

func get_crop_type_for_prey(prey_type_id: String) -> String:
	match normalize_prey_type_id(prey_type_id):
		PREY_TYPE_COW:
			return CROP_TYPE_GRASS
		_:
			return CROP_TYPE_WHEAT

# Single-source-of-truth affinity check used by the intelligent spawn selector.
# Today prey eat exactly one crop; when a future prey gains additional crop
# affinities, only this function needs to learn the wider list and the rest of
# the match-count machinery picks it up automatically.
func prey_can_eat_crop(prey_type_id: String, crop_type_id: String) -> bool:
	return normalize_crop_type_id(get_crop_type_for_prey(prey_type_id)) == normalize_crop_type_id(crop_type_id)

# Inverse helper derived from prey_can_eat_crop so callers can ask which prey
# types can eat a given crop without duplicating the affinity table.
func get_prey_types_for_crop(crop_type_id: String) -> Array[String]:
	var result: Array[String] = []
	for prey_type_id in PREY_TYPE_IDS:
		if prey_can_eat_crop(prey_type_id, crop_type_id):
			result.append(prey_type_id)
	return result

func get_seed_color(seed_type_id: String) -> Color:
	match normalize_seed_type_id(seed_type_id):
		SEED_TYPE_GRASS:
			return Color(0.25, 0.72, 0.24, 1.0)
		_:
			return Color(0.92, 0.76, 0.18, 1.0)

func get_crop_color(crop_type_id: String) -> Color:
	match normalize_crop_type_id(crop_type_id):
		CROP_TYPE_GRASS:
			return Color(0.25, 0.72, 0.24, 1.0)
		_:
			return Color(0.92, 0.76, 0.18, 1.0)

func get_prey_color(prey_type_id: String) -> Color:
	match normalize_prey_type_id(prey_type_id):
		PREY_TYPE_COW:
			return Color(0.92, 0.90, 0.82, 1.0)
		_:
			return Color(0.48, 0.28, 0.14, 1.0)

func get_prey_animal_fa_cap() -> int:
	return maxi(0, prey_animal_fa_cap)

func get_prey_spawn_min_seconds() -> float:
	return maxf(0.0, prey_spawn_min_seconds)

func get_prey_spawn_max_seconds() -> float:
	return maxf(get_prey_spawn_min_seconds(), prey_spawn_max_seconds)

func get_prey_spawn_weight(prey_type_id: String) -> int:
	match normalize_prey_type_id(prey_type_id):
		PREY_TYPE_COW:
			return maxi(0, cow_spawn_weight)
		_:
			return maxi(0, horse_spawn_weight)

func get_prey_eat_time_seconds(prey_type_id: String) -> float:
	match normalize_prey_type_id(prey_type_id):
		PREY_TYPE_COW:
			return maxf(0.0, cow_eat_time_seconds)
		_:
			return maxf(0.0, horse_eat_time_seconds)

func get_prey_eat_capacity(prey_type_id: String) -> int:
	match normalize_prey_type_id(prey_type_id):
		PREY_TYPE_COW:
			return maxi(0, cow_eat_capacity)
		_:
			return maxi(0, horse_eat_capacity)

func get_prey_move_speed_px_per_second(prey_type_id: String) -> float:
	match normalize_prey_type_id(prey_type_id):
		PREY_TYPE_COW:
			return maxf(0.0, cow_move_speed_px_per_second)
		_:
			return maxf(0.0, horse_move_speed_px_per_second)

func get_prey_fattened_speed_reduction_percent(prey_type_id: String) -> float:
	match normalize_prey_type_id(prey_type_id):
		PREY_TYPE_COW:
			return clampf(cow_fattened_speed_reduction_percent, 0.0, 100.0)
		_:
			return clampf(horse_fattened_speed_reduction_percent, 0.0, 100.0)

func get_prey_creature_satiety_points(prey_type_id: String) -> int:
	match normalize_prey_type_id(prey_type_id):
		PREY_TYPE_COW:
			return maxi(0, cow_creature_satiety_points)
		_:
			return maxi(0, horse_creature_satiety_points)

func get_prey_resource_drop_min(prey_type_id: String, resource_key: String) -> int:
	match normalize_prey_type_id(prey_type_id):
		PREY_TYPE_COW:
			match resource_key:
				RES_BONES:
					return maxi(0, cow_bones_min_drop)
				RES_VISCERA:
					return maxi(0, cow_viscera_min_drop)
				RES_HIDE:
					return maxi(0, cow_hide_min_drop)
				_:
					return 0
		_:
			match resource_key:
				RES_BONES:
					return maxi(0, horse_bones_min_drop)
				RES_VISCERA:
					return maxi(0, horse_viscera_min_drop)
				RES_MANE:
					return maxi(0, horse_mane_min_drop)
				_:
					return 0

func get_prey_resource_drop_max(prey_type_id: String, resource_key: String) -> int:
	var min_drop: int = get_prey_resource_drop_min(prey_type_id, resource_key)
	match normalize_prey_type_id(prey_type_id):
		PREY_TYPE_COW:
			match resource_key:
				RES_BONES:
					return maxi(min_drop, cow_bones_max_drop)
				RES_VISCERA:
					return maxi(min_drop, cow_viscera_max_drop)
				RES_HIDE:
					return maxi(min_drop, cow_hide_max_drop)
				_:
					return 0
		_:
			match resource_key:
				RES_BONES:
					return maxi(min_drop, horse_bones_max_drop)
				RES_VISCERA:
					return maxi(min_drop, horse_viscera_max_drop)
				RES_MANE:
					return maxi(min_drop, horse_mane_max_drop)
				_:
					return 0

func get_prey_resource_drop_keys(prey_type_id: String) -> Array[String]:
	match normalize_prey_type_id(prey_type_id):
		PREY_TYPE_COW:
			return [RES_BONES, RES_VISCERA, RES_HIDE]
		_:
			return [RES_BONES, RES_VISCERA, RES_MANE]

func roll_prey_type_id() -> String:
	var total_weight: int = 0
	for prey_type_id in PREY_TYPE_IDS:
		total_weight += get_prey_spawn_weight(prey_type_id)
	if total_weight <= 0:
		return PREY_TYPE_HORSE

	var roll: int = randi_range(1, total_weight)
	var running: int = 0
	for prey_type_id in PREY_TYPE_IDS:
		running += get_prey_spawn_weight(prey_type_id)
		if roll <= running:
			return prey_type_id
	return PREY_TYPE_HORSE

# Passive object drift timing for seeds, creature-dropped resources, and future
# passive objects that use the shared avoidance tweening path.
var resource_drop_drift_seconds: float = 0.5
# Creature-fed resource bursts pick their first landing points within this
# shared radius, then retry with the expanded radius if that area is crowded.
var resource_drop_batch_radius_px: float = 55.0
var resource_drop_batch_expanded_radius_px: float = 110.0

# Dormant legacy rat movement/eat knobs. Live bone slaves use the
# bone_slave_* tuning below.
var rat_eat_time_seconds: float = 2.0
var rat_move_speed_px_per_second: float = 325.0
var rat_wander_retarget_min_seconds: float = 0.5
var rat_wander_retarget_max_seconds: float = 3.0

# Bone slaves are the live worker population. Resource collection keeps the old
# pickup timing/cleanup feel, but the implementation is owned by BoneSlaveDirector.
var bone_slave_cap: int = 7
var bone_slave_move_speed_px_per_second: float = 325.0
var bone_slave_wander_retarget_min_seconds: float = 0.5
var bone_slave_wander_retarget_max_seconds: float = 3.0
var bone_slave_resource_pickup_duration_seconds: float = 0.2
var bone_slave_resource_pickup_cleanup_radius_px: float = 160.0
var bone_slave_resource_pickup_cleanup_duration_seconds: float = 4.0
# Max loose seeds a seed-planting bone slave carries before it leaves the seed
# area to plant. Read live by BoneSlaveDirector each decision pass.
var bone_slave_seed_carry_capacity: int = 3

# Dormant legacy minion population cap. Bone slaves are the live worker system;
# this stays at 0 so retained old minion code remains inert.
var minion_rat_fa_cap: int = 0
# Minion-rat subtype pool tuning.
# MRKs and MRMs are optional members of the same shared minion population:
# - all three subtypes count toward minion_rat_fa_cap
# - MRKs fill first up to their cap
# - MRMs fill next up to their cap
# - standard minion rats fill any remaining space
var minion_rat_mutant_enabled: bool = false
var minion_rat_mutant_cap: int = 2
var minion_rat_mutant_move_speed_px_per_second: float = 220.0
var minion_rat_mutant_eat_time_seconds: float = 2.0
var minion_rat_king_enabled: bool = false
var minion_rat_king_cap: int = 5
var minion_rat_king_move_speed_px_per_second: float = 220.0
var minion_rat_king_eat_time_seconds: float = 2.0
# Dormant legacy minion pickup timing. Live collection tuning is
# bone_slave_resource_pickup_* above; these remain only for old minion helpers.
var minion_resource_pickup_duration_seconds: float = 0.2
var minion_resource_pickup_cleanup_radius_px: float = 160.0
var minion_resource_pickup_cleanup_duration_seconds: float = 4.0

# Resource-row manual hold-repeat tuning.
# These authored knobs define the cadence for press-and-hold Sell:
# - slow tier: N ticks spread across the initial slow duration
# - medium tier: N ticks spread across the next medium duration
# - fast tier: ticks-per-second indefinitely after the medium tier ends
#
# This tuning is intentionally owned by GameState so the repeat profile can be
# adjusted later without touching UI/controller logic in main.gd.
var resource_hold_slow_duration_seconds: float = 1.0
var resource_hold_slow_ticks: int = 5
var resource_hold_medium_duration_seconds: float = 1.0
var resource_hold_medium_ticks: int = 10
var resource_hold_fast_ticks_per_second: float = 25.0

# Resource-tooltip authored benchmarks.
# Compared against current effective sell values for resource tooltip guidance.
var resource_sell_optimal_benchmark_cents: int = 25

# Canonical list of getter-backed tuning keys that upgrades are currently
# allowed to target. Keep this list authoritative here in GameState so the
# upgrade registry validates against the same keys gameplay actually exposes.
const SUPPORTED_UPGRADE_TUNING_INT_KEYS: Array[String] = [
	"cash_wallet_capacity_cents",
	"bone_slave_cap",
	"bone_slave_seed_carry_capacity",
	"crop_field_plot_count",
]

const SUPPORTED_UPGRADE_TUNING_FLOAT_KEYS: Array[String] = [
	"resource_collectible_despawn_seconds",
	"bone_slave_move_speed_px_per_second",
	"bone_slave_wander_retarget_min_seconds",
	"bone_slave_wander_retarget_max_seconds",
	"bone_slave_resource_pickup_duration_seconds",
	"bone_slave_resource_pickup_cleanup_radius_px",
	"bone_slave_resource_pickup_cleanup_duration_seconds",
]

# --- UI animation tuning ---
# Profile ids are shared by hover-bounce and breadcrumb-jiggle helpers. A helper
# may intentionally treat a profile as default unless it has distinct tuning for
# that control class; extra_small is currently a breadcrumb-jiggle profile.
const HOVER_BOUNCE_TILT_PROFILE_DEFAULT: StringName = &"default"
const HOVER_BOUNCE_TILT_PROFILE_SMALL: StringName = &"small"
const HOVER_BOUNCE_TILT_PROFILE_EXTRA_SMALL: StringName = &"extra_small"
const HOVER_BOUNCE_TILT_PROFILE_BIG: StringName = &"big"

# Rest-to-rest delay between jiggle sequences for breadcrumb-jiggled UI
# elements (see scripts/UI/ui_jiggle.gd). The first jiggle after entering
# jiggle state fires immediately; subsequent jiggles wait this many real
# seconds after the prior sequence fully returns to rest before starting
# the next sequence. Read each cycle so live edits take effect on the
# next gap rather than requiring a restart.
var jiggle_delay_time: float = 2.0
# Standard hover-bounce tilt ranges, authored in degrees for easy tuning.
# Each hover-enter picks either a random positive tilt or a random negative
# tilt, then the control eases back to 0 rotation on hover-exit.
var hover_bounce_positive_tilt_min_degrees: float = 1.5
var hover_bounce_positive_tilt_max_degrees: float = 2.5
var hover_bounce_negative_tilt_min_degrees: float = -2.5
var hover_bounce_negative_tilt_max_degrees: float = -1.5
var hover_bounce_small_positive_tilt_min_degrees: float = 3.0
var hover_bounce_small_positive_tilt_max_degrees: float = 5.0
var hover_bounce_small_negative_tilt_min_degrees: float = -5.0
var hover_bounce_small_negative_tilt_max_degrees: float = -3.0
var hover_bounce_big_positive_tilt_min_degrees: float = 0.8
var hover_bounce_big_positive_tilt_max_degrees: float = 1.5
var hover_bounce_big_negative_tilt_min_degrees: float = -1.5
var hover_bounce_big_negative_tilt_max_degrees: float = -0.8

func get_random_hover_bounce_tilt_radians(
	tilt_profile: StringName = HOVER_BOUNCE_TILT_PROFILE_DEFAULT
) -> float:
	# Samples the authored signed hover-tilt ranges for the requested UI
	# profile and returns the chosen angle in radians. The ranges are
	# normalized so live tuning edits stay safe even if min/max values are
	# entered out of order.
	var positive_min: float = hover_bounce_positive_tilt_min_degrees
	var positive_max: float = hover_bounce_positive_tilt_max_degrees
	var negative_min: float = hover_bounce_negative_tilt_min_degrees
	var negative_max: float = hover_bounce_negative_tilt_max_degrees

	if tilt_profile == HOVER_BOUNCE_TILT_PROFILE_SMALL:
		positive_min = hover_bounce_small_positive_tilt_min_degrees
		positive_max = hover_bounce_small_positive_tilt_max_degrees
		negative_min = hover_bounce_small_negative_tilt_min_degrees
		negative_max = hover_bounce_small_negative_tilt_max_degrees
	elif tilt_profile == HOVER_BOUNCE_TILT_PROFILE_BIG:
		positive_min = hover_bounce_big_positive_tilt_min_degrees
		positive_max = hover_bounce_big_positive_tilt_max_degrees
		negative_min = hover_bounce_big_negative_tilt_min_degrees
		negative_max = hover_bounce_big_negative_tilt_max_degrees

	var normalized_positive_min: float = minf(positive_min, positive_max)
	var normalized_positive_max: float = maxf(positive_min, positive_max)
	var normalized_negative_min: float = minf(negative_min, negative_max)
	var normalized_negative_max: float = maxf(negative_min, negative_max)

	var positive_range_min: float = maxf(0.0, normalized_positive_min)
	var positive_range_max: float = maxf(0.0, normalized_positive_max)
	var negative_range_min: float = minf(0.0, normalized_negative_min)
	var negative_range_max: float = minf(0.0, normalized_negative_max)

	var can_use_positive: bool = positive_range_max > 0.0
	var can_use_negative: bool = negative_range_min < 0.0

	if not can_use_positive and not can_use_negative:
		return 0.0

	var chosen_degrees: float = 0.0
	if can_use_positive and can_use_negative:
		if randf() < 0.5:
			chosen_degrees = randf_range(positive_range_min, positive_range_max)
		else:
			chosen_degrees = randf_range(negative_range_min, negative_range_max)
	elif can_use_positive:
		chosen_degrees = randf_range(positive_range_min, positive_range_max)
	else:
		chosen_degrees = randf_range(negative_range_min, negative_range_max)

	return deg_to_rad(chosen_degrees)

# --- Run state: resources / currency (UI reads from here) ---
signal resource_unlocked(resource_key: String)
signal resource_amount_changed(resource_key: String, new_amount: int, delta: int)
signal resource_auto_mode_changed(resource_key: String, new_mode: int)
signal resource_wallet_capacity_changed(resource_key: String, new_capacity: int, old_capacity: int)
signal money_changed(new_amount_cents: int, delta_cents: int)
signal satiety_changed(new_amount: int, delta: int)
# Emitted when the satiety tier state changes: a tier fills up, a reward is
# claimed, or all tiers are completed. UI uses this to refresh the satiety
# bar text, fill, and clickability.
signal satiety_tier_state_changed()
signal upgrade_rank_changed(node_id: String, new_rank: int, old_rank: int)
signal first_unlocked_upgrade_changed(node_id: String)
# Single tracked-upgrade state lives here so the HUD button, upgrade tree view,
# and tooltip prompt can all stay synchronized without owning duplicate state.
signal tracked_upgrade_changed(new_node_id: String, old_node_id: String)
signal bone_slave_cap_changed(new_cap: int, old_cap: int)
signal minion_rat_cap_changed(new_cap: int, old_cap: int)
signal minion_rat_population_config_changed()
# Emitted when the active crop-field plot count changes (base var or upgrade bonus).
# The crop field listens here to show/hide individual plots and clear crops
# that have just become locked.
signal crop_field_plot_count_changed(new_count: int, old_count: int)

enum AutoMode { NONE, SELL }

const RESOURCE_OPTIMAL_ACTION_NONE := ""
const RESOURCE_OPTIMAL_ACTION_SELL := "sell"
const RESOURCE_OPTIMAL_SCORE_DIFFERENTIAL_THRESHOLD: float = 0.20

const RES_BONES := "bones"
const RES_VISCERA := "viscera"
const RES_HIDE := "hide"
const RES_MANE := "mane"

# --- Resource definitions (base values only) ---
# This is the single source of truth for resource properties.
# Later upgrades should modify values through getters/modifier dictionaries,
# not by changing these base definitions at runtime.
const RESOURCE_DEFS := {
	RES_BONES: {
		"display_name": "Bones",
		"sell_value_cents": 285,
		"wallet_capacity": 5,
	},
	RES_VISCERA: {
		"display_name": "Viscera",
		"sell_value_cents": 80,
		"wallet_capacity": 10,
	},
	RES_HIDE: {
		"display_name": "Hide",
		"sell_value_cents": 120,
		"wallet_capacity": 8,
	},
	RES_MANE: {
		"display_name": "Mane",
		"sell_value_cents": 140,
		"wallet_capacity": 8,
	},
}

# Defines the fixed top-to-bottom order for resource rows in the resources chart.
# Main builds rows in this order, then simply hides locked rows, so unlocked
# resources keep this relative arrangement rather than reordering by discovery.
# Later this can still become unlock-driven without moving chart-building logic
# out of GameState again.
const RESOURCE_KEYS_FOR_CHART: Array[String] = [
	RES_BONES,
	RES_VISCERA,
	RES_HIDE,
	RES_MANE,
]

# Satiety tier definitions.
# Each entry is one tier, played in order. "target" is the creature-fed prey
# satiety needed to complete the tier. Reward keys are intentionally small and
# temporary while the early creature/crop loop is being stood up.
const SATIETY_REWARD_SEED_OUTPUT: String = "seed_output"
const SATIETY_REWARD_CROP_CAPACITY: String = "crop_capacity"
const SATIETY_TIERS: Array[Dictionary] = [
	{ "target": 3, "reward_key": SATIETY_REWARD_SEED_OUTPUT, "amount": 1, "reward_text": "+1 seed output" },
	{ "target": 3, "reward_key": SATIETY_REWARD_CROP_CAPACITY, "amount": 1, "reward_text": "+1 crop capacity" },
	{ "target": 3, "reward_key": "", "amount": 0, "reward_text": "PLACEHOLDER" },
	{ "target": 3, "reward_key": "", "amount": 0, "reward_text": "PLACEHOLDER" },
	{ "target": 3, "reward_key": "", "amount": 0, "reward_text": "PLACEHOLDER" },
	{ "target": 3, "reward_key": "", "amount": 0, "reward_text": "PLACEHOLDER" },
	{ "target": 3, "reward_key": "", "amount": 0, "reward_text": "PLACEHOLDER" },
	{ "target": 3, "reward_key": "", "amount": 0, "reward_text": "PLACEHOLDER" },
	{ "target": 3, "reward_key": "", "amount": 0, "reward_text": "PLACEHOLDER" },
	{ "target": 3, "reward_key": "", "amount": 0, "reward_text": "PLACEHOLDER" },
]

# --- Resource runtime modifiers ---
# These stay separate from RESOURCE_DEFS so upgrades can change effective
# values later without mutating the base data table.
var _resource_sell_bonus_cents: Dictionary = {}
var _resource_wallet_capacity_bonus: Dictionary = {}

# Upgrade-effect source tracking / aggregations.
# These are rebuilt from unlocked upgrade ranks; they are not authored data and
# they should not be saved separately from upgrade progress.
var _upgrade_flags: Dictionary = {}
var _upgrade_flag_sources: Dictionary = {}
var _tuning_int_bonus: Dictionary = {}
var _tuning_int_sources: Dictionary = {}
var _tuning_float_bonus: Dictionary = {}
var _tuning_float_sources: Dictionary = {}
var _resource_sell_bonus_sources: Dictionary = {}
var _resource_wallet_capacity_bonus_sources: Dictionary = {}

# Stored as integer cents (e.g. 123 = $1.23)
var cash_wallet_capacity_cents: int = 1000
var money_cents: int = 0
var _has_ever_gained_money: bool = false

# Satiety points accumulate toward the current tier's target.
var satiety_points: int = 0
var _has_ever_gained_satiety: bool = false

# Index into SATIETY_TIERS for the tier currently being filled (0-based).
# When all tiers are complete this equals SATIETY_TIERS.size().
var satiety_tier_index: int = 0

# True while the player is actively filling a tier. False when a tier is
# full and awaiting the player's click, or after all tiers are complete.
var satiety_active: bool = true

# True once every tier has been completed and its reward claimed.
var satiety_all_complete: bool = false

# --- Satiety burn ---
# Disabled: satiety is now stable and only changes through creature-fed prey,
# tier claims, or other explicit transactions. This preserved burn code can be
# re-enabled later by setting `satiety_burn_enabled = true`; when enabled, it
# subtracts 1 satiety point every `satiety_burn_rate_seconds` real seconds while
# a tier is being filled and does not advance while the game is closed.
var satiety_burn_enabled: bool = false
var satiety_burn_rate_seconds: float = 1.0
var _satiety_burn_accum: float = 0.0

# --- Upgrade runtime progress ---
# These hold only player progress/state, not authored upgrade definitions.
# The first unlocked node becomes the visibility-square origin for that save.
# Ranks are stored per upgrade id so future multi-rank nodes are supported.
# _tracked_upgrade_id is a nullable-by-empty-string pointer used for one-at-a-time
# upgrade reminders; eligibility and affordability remain UpgradeService concerns.
var first_unlocked_upgrade_id: String = ""
var _upgrade_ranks: Dictionary = {}
var _tracked_upgrade_id: String = ""

# Dictionaries keyed by resource key strings.
var _resource_owned: Dictionary = {
	RES_BONES: 0,
	RES_VISCERA: 0,
	RES_HIDE: 0,
	RES_MANE: 0,
}
var _resource_unlocked: Dictionary = {
	RES_BONES: false,
	RES_VISCERA: false,
	RES_HIDE: false,
	RES_MANE: false,
}
var _resource_auto_mode: Dictionary = {
	RES_BONES: AutoMode.NONE,
	RES_VISCERA: AutoMode.NONE,
	RES_HIDE: AutoMode.NONE,
	RES_MANE: AutoMode.NONE,
}
var _auto_sell_restore_when_cash_available: Array[String] = []
var _is_pausing_auto_sell_for_cash_cap: bool = false

# Re-entry guard for auto-sell.
# Positive resource gains funnel through add_resource(...), which may
# immediately trigger a bulk sell depending on the resource's auto mode.
# Those follow-up transactions subtract resource again through add_resource(...),
# so this guard prevents the post-gain automation seam from recursively
# re-triggering itself during that cleanup path.
var _is_applying_resource_auto_mode: bool = false

func resource_exists(resource_key: String) -> bool:
	# Returns true if the key exists in the centralized resource definition table.
	return RESOURCE_DEFS.has(resource_key)

func get_resource_def(resource_key: String) -> Dictionary:
	# Returns the base definition dictionary for a resource.
	# If the key is unknown, returns an empty dictionary instead of crashing.
	return Dictionary(RESOURCE_DEFS.get(resource_key, {}))

func get_resource_display_name(resource_key: String) -> String:
	var d := get_resource_def(resource_key)
	return str(d.get("display_name", resource_key))

func get_resource_keys_for_chart() -> Array[String]:
	# Returns a duplicated array so callers do not accidentally mutate the shared
	# chart-config list in place.
	return RESOURCE_KEYS_FOR_CHART.duplicate()

func get_resource_base_sell_value_cents(resource_key: String) -> int:
	# Base sell value before upgrades/modifiers.
	var d := get_resource_def(resource_key)
	return maxi(0, int(d.get("sell_value_cents", 0)))

func get_resource_sell_value_cents(resource_key: String) -> int:
	# Effective sell value after runtime modifiers.
	return maxi(0, get_resource_base_sell_value_cents(resource_key) + int(_resource_sell_bonus_cents.get(resource_key, 0)))

func get_resource_sell_optimal_benchmark_cents() -> int:
	# Authored sell benchmark used by the resource tooltip recommendation logic.
	return maxi(0, resource_sell_optimal_benchmark_cents)

func normalize_resource_variant_id(variant_id: String) -> String:
	match String(variant_id).strip_edges().to_lower():
		RESOURCE_VARIANT_SUPER, RESOURCE_VARIANT_MEGA:
			return String(variant_id).strip_edges().to_lower()
		_:
			return RESOURCE_VARIANT_BASE

func get_resource_variant_collect_amount(variant_id: String) -> int:
	match normalize_resource_variant_id(variant_id):
		RESOURCE_VARIANT_SUPER:
			return 5
		RESOURCE_VARIANT_MEGA:
			return 25
		_:
			return 1

func get_resource_average_drop_rate(resource_key: String) -> float:
	# Returns the authored average drop amount for one resource-producing event
	# so tooltip recommendation scoring can factor in how many units a typical
	# payout yields.
	if [RES_BONES, RES_VISCERA, RES_HIDE, RES_MANE].has(resource_key):
		return _get_prey_resource_average_drop_rate(resource_key)
	return 1.0

func _get_prey_resource_average_drop_rate(resource_key: String) -> float:
	var total_weight: int = 0
	var weighted_total: float = 0.0
	for prey_type_id in PREY_TYPE_IDS:
		var min_drop: int = get_prey_resource_drop_min(prey_type_id, resource_key)
		var max_drop: int = get_prey_resource_drop_max(prey_type_id, resource_key)
		if max_drop <= 0:
			continue
		var weight: int = get_prey_spawn_weight(prey_type_id)
		total_weight += weight
		weighted_total += float(weight) * float(min_drop + max_drop) * 0.5
	if total_weight <= 0:
		return 1.0
	return maxf(1.0, weighted_total / float(total_weight))

func _get_resource_drop_rate_adjusted_sell_value(resource_key: String) -> float:
	# Sell-side tooltip scoring compares the current effective sell value scaled
	# by the resource's average authored drop amount.
	return float(get_resource_sell_value_cents(resource_key)) * get_resource_average_drop_rate(resource_key)

func _get_resource_sell_optimal_score(resource_key: String) -> float:
	# Converts the effective sell value into a relative score above/below the
	# authored sell benchmark after average drop amount has been factored in.
	var benchmark := float(get_resource_sell_optimal_benchmark_cents())
	if benchmark <= 0.0:
		return -INF
	return (_get_resource_drop_rate_adjusted_sell_value(resource_key) / benchmark) - 1.0

func get_resource_optimal_action(resource_key: String) -> String:
	# Returns whether selling is currently benchmark-positive for tooltip messaging.
	if not resource_exists(resource_key):
		return RESOURCE_OPTIMAL_ACTION_NONE

	var sell_score := _get_resource_sell_optimal_score(resource_key)
	if sell_score <= 0.0:
		return RESOURCE_OPTIMAL_ACTION_NONE

	return RESOURCE_OPTIMAL_ACTION_SELL

func get_resource_base_wallet_capacity(resource_key: String) -> int:
	# Base wallet capacity before upgrades/modifiers.
	var d := get_resource_def(resource_key)
	return maxi(0, int(d.get("wallet_capacity", 0)))

func get_resource_wallet_capacity(resource_key: String) -> int:
	# Effective wallet capacity after runtime modifiers.
	return maxi(0, get_resource_base_wallet_capacity(resource_key) + int(_resource_wallet_capacity_bonus.get(resource_key, 0)))

func clear_upgrade_effect_state() -> void:
	# Clears all runtime effect aggregations derived from unlocked upgrades.
	# Authored upgrade definitions and saved rank progress remain untouched.
	var old_bone_slave_cap: int = get_bone_slave_cap()
	var old_minion_rat_cap: int = get_minion_rat_cap()
	var old_minion_rat_population_signature: Dictionary = _get_minion_rat_population_config_signature()
	var old_crop_field_plot_count: int = get_crop_field_plot_count()
	_upgrade_flags.clear()
	_upgrade_flag_sources.clear()
	_tuning_int_bonus.clear()
	_tuning_int_sources.clear()
	_tuning_float_bonus.clear()
	_tuning_float_sources.clear()
	_resource_sell_bonus_cents.clear()
	_resource_wallet_capacity_bonus.clear()
	_resource_sell_bonus_sources.clear()
	_resource_wallet_capacity_bonus_sources.clear()
	_emit_bone_slave_cap_changed_if_needed(old_bone_slave_cap)
	_emit_minion_rat_cap_changed_if_needed(old_minion_rat_cap)
	_emit_minion_rat_population_config_changed_if_needed(old_minion_rat_population_signature)
	_emit_crop_field_plot_count_changed_if_needed(old_crop_field_plot_count)

func set_upgrade_flag(flag_name: String, enabled: bool, sources: Array = []) -> void:
	# Stores a persistent boolean flag derived from unlocked upgrades.
	var clean_flag := String(flag_name).strip_edges()
	if clean_flag == "":
		return
	if enabled:
		_upgrade_flags[clean_flag] = true
		_upgrade_flag_sources[clean_flag] = sources.duplicate(true)
	else:
		_upgrade_flags.erase(clean_flag)
		_upgrade_flag_sources.erase(clean_flag)

func has_upgrade_flag(flag_name: String) -> bool:
	return bool(_upgrade_flags.get(String(flag_name).strip_edges(), false))

func get_enabled_upgrade_flags() -> Array[String]:
	var out: Array[String] = []
	for flag_any in _upgrade_flags.keys():
		out.append(String(flag_any))
	out.sort()
	return out

func get_upgrade_flag_sources(flag_name: String) -> Array:
	var out: Array = _upgrade_flag_sources.get(String(flag_name).strip_edges(), [])
	return out.duplicate(true)

func set_tuning_int_bonus(key: String, total: int, sources: Array = []) -> void:
	# Stores the current aggregated integer bonus for a named tuning key.
	var clean_key := String(key).strip_edges()
	if clean_key == "":
		return
	var old_bone_slave_cap: int = get_bone_slave_cap()
	var old_minion_rat_cap: int = get_minion_rat_cap()
	var old_minion_rat_population_signature: Dictionary = _get_minion_rat_population_config_signature()
	var old_crop_field_plot_count: int = get_crop_field_plot_count()
	if total == 0:
		_tuning_int_bonus.erase(clean_key)
		_tuning_int_sources.erase(clean_key)
	else:
		_tuning_int_bonus[clean_key] = int(total)
		_tuning_int_sources[clean_key] = sources.duplicate(true)
	if clean_key == "bone_slave_cap":
		_emit_bone_slave_cap_changed_if_needed(old_bone_slave_cap)
	if clean_key == "minion_rat_fa_cap":
		_emit_minion_rat_cap_changed_if_needed(old_minion_rat_cap)
	if clean_key in ["minion_rat_fa_cap", "minion_rat_mutant_cap", "minion_rat_king_cap"]:
		_emit_minion_rat_population_config_changed_if_needed(old_minion_rat_population_signature)
	if clean_key == "crop_field_plot_count":
		_emit_crop_field_plot_count_changed_if_needed(old_crop_field_plot_count)

func _emit_bone_slave_cap_changed_if_needed(old_cap: int) -> void:
	var new_cap: int = get_bone_slave_cap()
	if new_cap == old_cap:
		return
	bone_slave_cap_changed.emit(new_cap, old_cap)

func _emit_crop_field_plot_count_changed_if_needed(old_count: int) -> void:
	var new_count: int = get_crop_field_plot_count()
	if new_count == old_count:
		return
	crop_field_plot_count_changed.emit(new_count, old_count)

func _emit_minion_rat_cap_changed_if_needed(old_cap: int) -> void:
	var new_cap: int = get_minion_rat_cap()
	if new_cap == old_cap:
		return
	minion_rat_cap_changed.emit(new_cap, old_cap)

func _get_minion_rat_population_config_signature() -> Dictionary:
	# Captures the effective target mix for the shared minion pool so callers only
	# emit the config-changed signal when live subtype composition may differ.
	var fa_cap: int = get_minion_rat_cap()
	var king_target: int = 0
	if is_minion_rat_king_enabled():
		king_target = mini(fa_cap, get_minion_rat_king_cap())
	var remaining: int = maxi(0, fa_cap - king_target)
	var mutant_target: int = 0
	if is_minion_rat_mutant_enabled():
		mutant_target = mini(remaining, get_minion_rat_mutant_cap())
	remaining = maxi(0, remaining - mutant_target)
	return {
		"standard_target": remaining,
		"mutant_target": mutant_target,
		"king_target": king_target,
	}

func _emit_minion_rat_population_config_changed_if_needed(old_signature: Dictionary) -> void:
	var new_signature: Dictionary = _get_minion_rat_population_config_signature()
	if new_signature == old_signature:
		return
	minion_rat_population_config_changed.emit()

func get_tuning_int_bonus(key: String) -> int:
	return int(_tuning_int_bonus.get(String(key).strip_edges(), 0))

func get_tuning_int_sources(key: String) -> Array:
	var out: Array = _tuning_int_sources.get(String(key).strip_edges(), [])
	return out.duplicate(true)

func set_tuning_float_bonus(key: String, total: float, sources: Array = []) -> void:
	# Stores the current aggregated float bonus for a named tuning key.
	var clean_key := String(key).strip_edges()
	if clean_key == "":
		return
	if is_zero_approx(total):
		_tuning_float_bonus.erase(clean_key)
		_tuning_float_sources.erase(clean_key)
	else:
		_tuning_float_bonus[clean_key] = float(total)
		_tuning_float_sources[clean_key] = sources.duplicate(true)

func get_tuning_float_bonus(key: String) -> float:
	return float(_tuning_float_bonus.get(String(key).strip_edges(), 0.0))

func get_tuning_float_sources(key: String) -> Array:
	var out: Array = _tuning_float_sources.get(String(key).strip_edges(), [])
	return out.duplicate(true)

func apply_resource_bonus_int(resource_key: String, field: String, total: int, sources: Array = []) -> bool:
	# Applies the current aggregated integer bonus for a specific resource field.
	# Returns false if the resource key or field is unknown.
	var clean_resource := String(resource_key).strip_edges()
	var clean_field := String(field).strip_edges()

	if clean_resource == "" or clean_field == "":
		return false
	if not resource_exists(clean_resource):
		return false

	match clean_field:
		"sell_value_cents":
			if total == 0:
				_resource_sell_bonus_cents.erase(clean_resource)
				_resource_sell_bonus_sources.erase(clean_resource)
			else:
				_resource_sell_bonus_cents[clean_resource] = int(total)
				_resource_sell_bonus_sources[clean_resource] = sources.duplicate(true)
			return true
		"wallet_capacity":
			var old_capacity := get_resource_wallet_capacity(clean_resource)
			if total == 0:
				_resource_wallet_capacity_bonus.erase(clean_resource)
				_resource_wallet_capacity_bonus_sources.erase(clean_resource)
			else:
				_resource_wallet_capacity_bonus[clean_resource] = int(total)
				_resource_wallet_capacity_bonus_sources[clean_resource] = sources.duplicate(true)
			var new_capacity := get_resource_wallet_capacity(clean_resource)
			if new_capacity != old_capacity:
				resource_wallet_capacity_changed.emit(clean_resource, new_capacity, old_capacity)
			return true

	return false

func get_resource_bonus_sources(resource_key: String, field: String) -> Array:
	var clean_resource := String(resource_key).strip_edges()
	match String(field).strip_edges():
		"sell_value_cents":
			var sell_out: Array = _resource_sell_bonus_sources.get(clean_resource, [])
			return sell_out.duplicate(true)
		"wallet_capacity":
			var wallet_out: Array = _resource_wallet_capacity_bonus_sources.get(clean_resource, [])
			return wallet_out.duplicate(true)
	var empty_out: Array = []
	return empty_out

func get_supported_upgrade_tuning_int_keys() -> Array[String]:
	# Returns a duplicated list so validators/callers do not mutate the shared
	# authoritative key list in place.
	var keys := SUPPORTED_UPGRADE_TUNING_INT_KEYS.duplicate()
	return keys

func get_supported_upgrade_tuning_int_keys_text() -> String:
	# Debug helper for printing the authoritative supported int tuning keys from
	# the same source the upgrade registry validator queries.
	return ", ".join(get_supported_upgrade_tuning_int_keys())

func get_supported_upgrade_tuning_float_keys_text() -> String:
	# Debug helper for printing the authoritative supported float tuning keys from
	# the same source the upgrade registry validator queries.
	return ", ".join(get_supported_upgrade_tuning_float_keys())

func get_supported_upgrade_tuning_float_keys() -> Array[String]:
	# Returns a duplicated list so validators/callers do not mutate the shared
	# authoritative key list in place.
	var keys := SUPPORTED_UPGRADE_TUNING_FLOAT_KEYS.duplicate()
	return keys

func is_supported_upgrade_tuning_int_key(key: String) -> bool:
	return get_supported_upgrade_tuning_int_keys().has(String(key).strip_edges())

func is_supported_upgrade_tuning_float_key(key: String) -> bool:
	return get_supported_upgrade_tuning_float_keys().has(String(key).strip_edges())

func get_super_fudge_value_in_fudges() -> int:
	# Dormant minion code still compares special fudge against regular-fudge units.
	return maxi(1, super_fudge_value_in_fudges)

func get_mega_fudge_value_in_fudges() -> int:
	return maxi(1, mega_fudge_value_in_fudges)

func get_fudge_value_in_fudges_for_type(fudge_type_id: String) -> int:
	# Canonical type-id -> regular-fudge-unit lookup used by runtime callers
	# that need authored values without holding a live fudge node reference.
	var clean_type_id := String(fudge_type_id).strip_edges().to_lower()
	match clean_type_id:
		FUDGE_TYPE_SUPER:
			return get_super_fudge_value_in_fudges()
		FUDGE_TYPE_MEGA:
			return get_mega_fudge_value_in_fudges()
		_:
			return 1

func get_resource_collectible_despawn_seconds() -> float:
	return maxf(
		0.0,
		resource_collectible_despawn_seconds + get_tuning_float_bonus("resource_collectible_despawn_seconds")
	)

func get_resource_drop_drift_seconds() -> float:
	return maxf(0.0, resource_drop_drift_seconds + get_tuning_float_bonus("resource_drop_drift_seconds"))

func get_resource_drop_batch_radius_px() -> float:
	return maxf(0.0, resource_drop_batch_radius_px + get_tuning_float_bonus("resource_drop_batch_radius_px"))

func get_resource_drop_batch_expanded_radius_px() -> float:
	return maxf(
		get_resource_drop_batch_radius_px(),
		resource_drop_batch_expanded_radius_px + get_tuning_float_bonus("resource_drop_batch_expanded_radius_px")
	)

func get_rat_eat_time_seconds() -> float:
	return maxf(0.0, rat_eat_time_seconds + get_tuning_float_bonus("rat_eat_time_seconds"))

func get_rat_move_speed_px_per_second() -> float:
	return maxf(0.0, rat_move_speed_px_per_second + get_tuning_float_bonus("rat_move_speed_px_per_second"))

func get_rat_wander_retarget_min_seconds() -> float:
	return maxf(0.0, rat_wander_retarget_min_seconds + get_tuning_float_bonus("rat_wander_retarget_min_seconds"))

func get_rat_wander_retarget_max_seconds() -> float:
	return maxf(
		get_rat_wander_retarget_min_seconds(),
		rat_wander_retarget_max_seconds + get_tuning_float_bonus("rat_wander_retarget_max_seconds")
	)

func get_bone_slave_cap() -> int:
	return maxi(0, bone_slave_cap + get_tuning_int_bonus("bone_slave_cap"))

func set_bone_slave_cap(value: int) -> void:
	var new_value: int = maxi(0, value)
	if bone_slave_cap == new_value:
		return
	var old_cap: int = get_bone_slave_cap()
	bone_slave_cap = new_value
	_emit_bone_slave_cap_changed_if_needed(old_cap)

func get_bone_slave_move_speed_px_per_second() -> float:
	return maxf(
		0.0,
		bone_slave_move_speed_px_per_second
		+ get_tuning_float_bonus("bone_slave_move_speed_px_per_second")
	)

# Shared eased-locomotion tuning. Both prey and bone slaves (and future
# entities) read these so changing them retunes the whole feel at once.
func get_movement_ramp_seconds() -> float:
	return maxf(0.01, movement_ramp_seconds + get_tuning_float_bonus("movement_ramp_seconds"))

func get_movement_ramp_start_fraction() -> float:
	return clampf(
		movement_ramp_start_fraction + get_tuning_float_bonus("movement_ramp_start_fraction"),
		0.0,
		1.0
	)

func get_bone_slave_wander_retarget_min_seconds() -> float:
	return maxf(
		0.0,
		bone_slave_wander_retarget_min_seconds
		+ get_tuning_float_bonus("bone_slave_wander_retarget_min_seconds")
	)

func get_bone_slave_wander_retarget_max_seconds() -> float:
	return maxf(
		get_bone_slave_wander_retarget_min_seconds(),
		bone_slave_wander_retarget_max_seconds
		+ get_tuning_float_bonus("bone_slave_wander_retarget_max_seconds")
	)

func get_bone_slave_resource_pickup_duration_seconds() -> float:
	return maxf(
		0.0,
		bone_slave_resource_pickup_duration_seconds
		+ get_tuning_float_bonus("bone_slave_resource_pickup_duration_seconds")
	)

func get_bone_slave_resource_pickup_cleanup_radius_px() -> float:
	return maxf(
		0.0,
		bone_slave_resource_pickup_cleanup_radius_px
		+ get_tuning_float_bonus("bone_slave_resource_pickup_cleanup_radius_px")
	)

func get_bone_slave_resource_pickup_cleanup_duration_seconds() -> float:
	return maxf(
		0.0,
		bone_slave_resource_pickup_cleanup_duration_seconds
		+ get_tuning_float_bonus("bone_slave_resource_pickup_cleanup_duration_seconds")
	)

func get_bone_slave_seed_carry_capacity() -> int:
	return maxi(1, bone_slave_seed_carry_capacity + get_tuning_int_bonus("bone_slave_seed_carry_capacity"))

func get_minion_rat_fa_cap() -> int:
	return maxi(0, minion_rat_fa_cap + get_tuning_int_bonus("minion_rat_fa_cap"))

func get_minion_rat_cap() -> int:
	# Semantic alias for callers that care about "how many minion rats should
	# exist" rather than the older upgrade-key-oriented FA-cap name.
	return get_minion_rat_fa_cap()

func is_minion_rat_mutant_enabled() -> bool:
	return minion_rat_mutant_enabled

func get_minion_rat_mutant_cap() -> int:
	return maxi(0, minion_rat_mutant_cap + get_tuning_int_bonus("minion_rat_mutant_cap"))

func get_minion_rat_mutant_move_speed_px_per_second() -> float:
	return maxf(
		0.0,
		minion_rat_mutant_move_speed_px_per_second
		+ get_tuning_float_bonus("minion_rat_mutant_move_speed_px_per_second")
	)

func get_minion_rat_mutant_eat_time_seconds() -> float:
	return maxf(
		0.0,
		minion_rat_mutant_eat_time_seconds
		+ get_tuning_float_bonus("minion_rat_mutant_eat_time_seconds")
	)

func is_minion_rat_king_enabled() -> bool:
	return minion_rat_king_enabled

func get_minion_rat_king_cap() -> int:
	return maxi(0, minion_rat_king_cap + get_tuning_int_bonus("minion_rat_king_cap"))

func get_minion_rat_king_move_speed_px_per_second() -> float:
	return maxf(
		0.0,
		minion_rat_king_move_speed_px_per_second
		+ get_tuning_float_bonus("minion_rat_king_move_speed_px_per_second")
	)

func get_minion_rat_king_eat_time_seconds() -> float:
	return maxf(
		0.0,
		minion_rat_king_eat_time_seconds
		+ get_tuning_float_bonus("minion_rat_king_eat_time_seconds")
	)

func set_minion_rat_fa_cap(value: int) -> void:
	var new_value: int = maxi(0, value)
	if minion_rat_fa_cap == new_value:
		return
	var old_cap: int = get_minion_rat_cap()
	var old_population_signature: Dictionary = _get_minion_rat_population_config_signature()
	minion_rat_fa_cap = new_value
	_emit_minion_rat_cap_changed_if_needed(old_cap)
	_emit_minion_rat_population_config_changed_if_needed(old_population_signature)

func set_minion_rat_mutant_enabled(enabled: bool) -> void:
	var new_enabled: bool = bool(enabled)
	if minion_rat_mutant_enabled == new_enabled:
		return
	var old_population_signature: Dictionary = _get_minion_rat_population_config_signature()
	minion_rat_mutant_enabled = new_enabled
	_emit_minion_rat_population_config_changed_if_needed(old_population_signature)

func set_minion_rat_mutant_cap(value: int) -> void:
	var new_value: int = maxi(0, value)
	if minion_rat_mutant_cap == new_value:
		return
	var old_population_signature: Dictionary = _get_minion_rat_population_config_signature()
	minion_rat_mutant_cap = new_value
	_emit_minion_rat_population_config_changed_if_needed(old_population_signature)

func set_minion_rat_king_enabled(enabled: bool) -> void:
	var new_enabled: bool = bool(enabled)
	if minion_rat_king_enabled == new_enabled:
		return
	var old_population_signature: Dictionary = _get_minion_rat_population_config_signature()
	minion_rat_king_enabled = new_enabled
	_emit_minion_rat_population_config_changed_if_needed(old_population_signature)

func set_minion_rat_king_cap(value: int) -> void:
	var new_value: int = maxi(0, value)
	if minion_rat_king_cap == new_value:
		return
	var old_population_signature: Dictionary = _get_minion_rat_population_config_signature()
	minion_rat_king_cap = new_value
	_emit_minion_rat_population_config_changed_if_needed(old_population_signature)

func get_minion_resource_pickup_duration_seconds() -> float:
	return maxf(
		0.0,
		minion_resource_pickup_duration_seconds
		+ get_tuning_float_bonus("minion_resource_pickup_duration_seconds")
	)

func get_minion_resource_pickup_cleanup_radius_px() -> float:
	return maxf(
		0.0,
		minion_resource_pickup_cleanup_radius_px
		+ get_tuning_float_bonus("minion_resource_pickup_cleanup_radius_px")
	)

func get_minion_resource_pickup_cleanup_duration_seconds() -> float:
	return maxf(
		0.0,
		minion_resource_pickup_cleanup_duration_seconds
		+ get_tuning_float_bonus("minion_resource_pickup_cleanup_duration_seconds")
	)

func get_resource_hold_slow_duration_seconds() -> float:
	# Authored duration for the initial slow manual hold tier.
	return maxf(0.0, resource_hold_slow_duration_seconds)

func get_resource_hold_slow_ticks() -> int:
	# Authored tick count across the initial slow manual hold tier.
	return maxi(0, resource_hold_slow_ticks)

func get_resource_hold_medium_duration_seconds() -> float:
	# Authored duration for the second manual hold tier.
	return maxf(0.0, resource_hold_medium_duration_seconds)

func get_resource_hold_medium_ticks() -> int:
	# Authored tick count across the medium manual hold tier.
	return maxi(0, resource_hold_medium_ticks)

func get_resource_hold_fast_ticks_per_second() -> float:
	# Authored ongoing tick rate for manual hold after the medium tier ends.
	return maxf(0.0, resource_hold_fast_ticks_per_second)

func can_add_resource_amount(resource_key: String, delta: int = 1) -> bool:
	# Returns true if the resource wallet has room for the requested positive
	# amount, using the current effective wallet capacity.
	#
	# This keeps wallet-cap checks centralized so collection callers do not need
	# to duplicate cap logic.
	if delta <= 0:
		return true
	var owned := get_resource_amount(resource_key)
	var cap := get_resource_wallet_capacity(resource_key)
	return owned + delta <= cap

func is_resource_unlocked(resource_key: String) -> bool:
	return bool(_resource_unlocked.get(resource_key, false))

func unlock_resource(resource_key: String) -> void:
	if is_resource_unlocked(resource_key):
		return
	_resource_unlocked[resource_key] = true
	resource_unlocked.emit(resource_key)

func get_resource_amount(resource_key: String) -> int:
	return int(_resource_owned.get(resource_key, 0))

func set_resource_amount(resource_key: String, amount: int) -> void:
	var clamped: int = maxi(0, amount)
	var old := get_resource_amount(resource_key)
	if clamped == old:
		return
	_resource_owned[resource_key] = clamped
	if clamped > 0 and not is_resource_unlocked(resource_key):
		unlock_resource(resource_key)
	resource_amount_changed.emit(resource_key, clamped, clamped - old)

func add_resource(resource_key: String, delta: int) -> void:
	# Centralized add/subtract helper for resource amounts.
	# Positive additions are clamped to the current effective wallet capacity so
	# all grant paths (collectibles, dev helpers, rewards, etc.) obey the same
	# cap rule. Negative deltas still subtract normally down to 0.
	if delta == 0:
		return
	var current := get_resource_amount(resource_key)
	var target := current + delta
	if delta > 0:
		target = mini(target, get_resource_wallet_capacity(resource_key))
	set_resource_amount(resource_key, target)
	if delta > 0:
		_apply_resource_auto_mode_after_positive_gain(resource_key)

func _apply_resource_auto_mode_after_positive_gain(resource_key: String) -> void:
	# Centralized post-gain automation seam.
	# This runs only after a positive resource gain has already been applied to
	# the wallet. From there, the current auto mode can process the wallet through
	# sell-only rules; resource-to-satiety feeding was removed in the refactor.
	#
	# Keeping this in GameState ensures the behavior applies uniformly to every
	# valid gain path: player pickup, bone-slave pickup, dev grants, and future
	# scripted rewards.
	#
	# The re-entry guard prevents recursion when the follow-up sell performs
	# its own negative resource change through add_resource(..., -amount).
	#
	# Important behavior split:
	# - this helper covers auto-processing after NEW positive gains
	# - set_resource_auto_mode(...) separately handles the "flush what is already
	#   in wallet right now" case when the player turns auto mode on
	if _is_applying_resource_auto_mode:
		return
	if get_resource_amount(resource_key) <= 0:
		return

	var mode := get_resource_auto_mode(resource_key)
	if mode == AutoMode.NONE:
		return

	_is_applying_resource_auto_mode = true
	if mode == AutoMode.SELL:
		if has_cash_wallet_space():
			sell_all_resource(resource_key)
		else:
			_pause_all_auto_sell_until_cash_available()
	_is_applying_resource_auto_mode = false

func has_cash_wallet_space() -> bool:
	return get_cash_wallet_space_cents() > 0

func get_cash_wallet_space_cents() -> int:
	return maxi(0, get_cash_wallet_capacity_cents() - money_cents)

func _get_sellable_amount_for_cash_space(resource_key: String, requested_amount: int) -> int:
	# Allows one final resource sale to overrun the remaining cash space so the
	# wallet receives the partial value and the excess proceeds are wasted.
	var available_amount: int = mini(get_resource_amount(resource_key), requested_amount)
	if available_amount <= 0 or not has_cash_wallet_space():
		return 0
	var sell_value_cents: int = get_resource_sell_value_cents(resource_key)
	if sell_value_cents <= 0:
		return available_amount
	@warning_ignore("integer_division")
	var units_that_can_add_cash: int = (get_cash_wallet_space_cents() + sell_value_cents - 1) / sell_value_cents
	return mini(available_amount, maxi(1, units_that_can_add_cash))

func _remember_auto_sell_restore(resource_key: String) -> void:
	var clean_resource := String(resource_key).strip_edges()
	if clean_resource == "" or _auto_sell_restore_when_cash_available.has(clean_resource):
		return
	_auto_sell_restore_when_cash_available.append(clean_resource)

func _forget_auto_sell_restore(resource_key: String) -> void:
	var clean_resource := String(resource_key).strip_edges()
	var index := _auto_sell_restore_when_cash_available.find(clean_resource)
	if index >= 0:
		_auto_sell_restore_when_cash_available.remove_at(index)

func is_auto_sell_restore_pending(resource_key: String) -> bool:
	return _auto_sell_restore_when_cash_available.has(String(resource_key).strip_edges())

func cancel_auto_sell_restore(resource_key: String) -> void:
	# Lets the UI treat a paused auto-sell toggle click as the player's manual
	# opt-out from resuming that auto-sell when cash space returns.
	_forget_auto_sell_restore(resource_key)
	resource_auto_mode_changed.emit(resource_key, get_resource_auto_mode(resource_key))

func _pause_all_auto_sell_until_cash_available() -> void:
	# Temporarily drops auto-sell modes while the cash wallet is full, preserving
	# the player's intent so those modes can resume once spending opens space.
	if has_cash_wallet_space():
		return
	_is_pausing_auto_sell_for_cash_cap = true
	for resource_key in _resource_auto_mode.keys():
		var clean_resource := String(resource_key)
		if get_resource_auto_mode(clean_resource) == AutoMode.SELL:
			_remember_auto_sell_restore(clean_resource)
			set_resource_auto_mode(clean_resource, AutoMode.NONE)
	_is_pausing_auto_sell_for_cash_cap = false

func _restore_auto_sell_when_cash_available() -> void:
	# Re-enables any cash-cap-paused auto-sells as soon as wallet space returns.
	if not has_cash_wallet_space() or _auto_sell_restore_when_cash_available.is_empty():
		return
	var to_restore: Array[String] = _auto_sell_restore_when_cash_available.duplicate()
	_auto_sell_restore_when_cash_available.clear()
	for resource_key in to_restore:
		if has_cash_wallet_space() and get_resource_auto_mode(resource_key) == AutoMode.NONE:
			set_resource_auto_mode(resource_key, AutoMode.SELL)

func can_sell_resource(resource_key: String, amount: int = 1) -> bool:
	# Returns true if the requested resource amount can be sold right now.
	# We keep this check centralized so UI/buttons/automation all ask the same question.
	if amount <= 0:
		return false
	if not resource_exists(resource_key):
		return false
	if not has_cash_wallet_space():
		return false
	return get_resource_amount(resource_key) >= amount

func sell_resource(resource_key: String, amount: int = 1) -> bool:
	# Sells the requested amount of a resource using its current effective sell value.
	# Returns true if the transaction succeeded, false if it was invalid.
	if not can_sell_resource(resource_key, amount):
		return false

	var sell_amount: int = _get_sellable_amount_for_cash_space(resource_key, amount)
	if sell_amount <= 0:
		return false
	var total_value_cents: int = get_resource_sell_value_cents(resource_key) * sell_amount
	add_resource(resource_key, -sell_amount)
	add_money_cents(total_value_cents)
	return true

func sell_one_resource(resource_key: String) -> bool:
	# Convenience wrapper for manual hold-repeat, which should sell exactly
	# one unit per repeat tick rather than flushing the whole wallet.
	return sell_resource(resource_key, 1)

func sell_all_resource(resource_key: String) -> bool:
	# Bulk-sells as much of the current wallet amount as the cash wallet allows.
	# This is intended for auto-sell mode, which should process as much as the
	# current cash wallet can accept rather than stepping one unit at a time.
	var amount := get_resource_amount(resource_key)
	if amount <= 0:
		return false
	return sell_resource(resource_key, amount)

func get_resource_auto_mode(resource_key: String) -> int:
	return int(_resource_auto_mode.get(resource_key, AutoMode.NONE))

func set_resource_auto_mode(resource_key: String, new_mode: int) -> void:
	# Sets the persistent auto mode for this resource and immediately syncs the
	# current wallet contents to that mode.
	#
	# Behavior:
	# - NONE: disable automation and leave wallet contents alone
	# - SELL: immediately bulk-sell whatever the cash wallet can currently accept
	#
	# Future positive gains are then handled by
	# _apply_resource_auto_mode_after_positive_gain(...).
	var mode := int(new_mode)
	if mode < AutoMode.NONE or mode > AutoMode.SELL:
		mode = AutoMode.NONE
	if mode != AutoMode.SELL and not _is_pausing_auto_sell_for_cash_cap:
		_forget_auto_sell_restore(resource_key)
	if mode == AutoMode.SELL and not has_cash_wallet_space():
		_remember_auto_sell_restore(resource_key)
		if get_resource_auto_mode(resource_key) != AutoMode.NONE:
			_resource_auto_mode[resource_key] = AutoMode.NONE
			resource_auto_mode_changed.emit(resource_key, AutoMode.NONE)
		else:
			resource_auto_mode_changed.emit(resource_key, AutoMode.NONE)
		return
	if get_resource_auto_mode(resource_key) == mode:
		return
	_resource_auto_mode[resource_key] = mode
	resource_auto_mode_changed.emit(resource_key, mode)
	if mode == AutoMode.SELL:
		# Turning auto-sell on should immediately process any resource already
		# sitting in the wallet, up to the current cash-space limit.
		sell_all_resource(resource_key)

func add_money_cents(delta_cents: int) -> void:
	if delta_cents == 0:
		return
	var old := money_cents
	money_cents = clampi(money_cents + delta_cents, 0, get_cash_wallet_capacity_cents())
	if money_cents != old:
		if money_cents > old:
			_has_ever_gained_money = true
		money_changed.emit(money_cents, money_cents - old)
		if has_cash_wallet_space():
			_restore_auto_sell_when_cash_available()
		else:
			_pause_all_auto_sell_until_cash_available()

func get_money_cents() -> int:
	return money_cents

func get_cash_wallet_capacity_cents() -> int:
	# Exposes the authored cash wallet size for UI and future upgrade hooks.
	return maxi(0, cash_wallet_capacity_cents + get_tuning_int_bonus("cash_wallet_capacity_cents"))

func has_ever_gained_money() -> bool:
	# One-time UI unlock helper: stays true after the first positive cash gain,
	# even if the player later spends back down to zero.
	return _has_ever_gained_money or money_cents > 0
	
func can_afford_costs(costs: Dictionary) -> bool:
	# Returns true if the supplied generic cost dictionary can be paid right now.
	# Supported keys in this first pass are:
	# - "cash_cents"
	# - resource keys present in RESOURCE_DEFS
	#
	# Unknown positive-cost keys are treated as unaffordable so bad authored data
	# does not silently succeed.
	for key_any in costs.keys():
		var cost_key := String(key_any).strip_edges()
		if cost_key == "":
			continue

		var required: int = int(costs.get(key_any, 0))
		if required <= 0:
			continue

		if cost_key == "cash_cents":
			if money_cents < required:
				return false
		elif resource_exists(cost_key):
			if get_resource_amount(cost_key) < required:
				return false
		else:
			return false

	return true

func spend_costs(costs: Dictionary) -> bool:
	# Atomically pays a generic cost dictionary.
	# We first verify affordability for the full set so callers never get partial
	# spends when one entry later in the dictionary is invalid or underfunded.
	if not can_afford_costs(costs):
		return false

	var keys: Array[String] = []
	for key_any in costs.keys():
		keys.append(String(key_any).strip_edges())
	keys.sort()

	for cost_key in keys:
		if cost_key == "":
			continue

		var required: int = int(costs.get(cost_key, 0))
		if required <= 0:
			continue

		if cost_key == "cash_cents":
			add_money_cents(-required)
		else:
			add_resource(cost_key, -required)

	return true
	
func format_money_from_cents(amount_cents: int) -> String:
	# Formats integer cents as a UI string like "$1.25".
	# We store money as integer cents to avoid floating-point rounding issues.
	var abs_cents: int = amount_cents
	if abs_cents < 0:
		abs_cents = -abs_cents
	var dollars: int = int(abs_cents / 100.0)
	var cents: int = abs_cents % 100
	var prefix: String = "-" if amount_cents < 0 else ""
	return "%s$%d.%02d" % [prefix, dollars, cents]

func _process(delta: float) -> void:
	# Preserved but disabled satiety burn. When re-enabled, this subtracts 1
	# satiety point every `satiety_burn_rate_seconds` real seconds while a tier
	# is being filled. Skipped when burn is disabled, the rate is non-positive,
	# the current tier is locked awaiting reward claim, all tiers are complete,
	# or the bar is already empty. Uses a while loop so a long frame can catch up
	# (bounded by the current satiety_points, so it cannot spin).
	if not satiety_burn_enabled:
		return
	if satiety_burn_rate_seconds <= 0.0:
		return
	if not satiety_active:
		_satiety_burn_accum = 0.0
		return
	if satiety_points <= 0:
		_satiety_burn_accum = 0.0
		return
	_satiety_burn_accum += delta
	while _satiety_burn_accum >= satiety_burn_rate_seconds and satiety_points > 0:
		_satiety_burn_accum -= satiety_burn_rate_seconds
		add_satiety_points(-1)

func add_satiety_points(delta: int) -> void:
	# Adds satiety points toward the current tier target.
	# Ignored when satiety is inactive (tier full or all complete).
	# Clamped to the current tier target so overshoot is impossible. Positive
	# gains still clear the preserved burn timer, which only matters if satiety
	# burn is explicitly re-enabled later.
	if delta == 0:
		return
	if not satiety_active:
		return

	var target := get_satiety_target_points()
	var old := satiety_points
	satiety_points = clampi(satiety_points + delta, 0, target)
	if satiety_points != old:
		if satiety_points > old:
			_has_ever_gained_satiety = true
			_satiety_burn_accum = 0.0
		satiety_changed.emit(satiety_points, satiety_points - old)

	# Check whether the tier target was just reached.
	if satiety_points >= target and target > 0:
		satiety_active = false
		satiety_tier_state_changed.emit()

func claim_satiety_tier_reward() -> bool:
	# Grants the current tier's reward, resets satiety to zero, then either
	# advances to the next tier or marks all tiers complete.
	# Returns true if a reward was actually claimed.
	if satiety_active or satiety_all_complete:
		return false

	var tier: Dictionary = SATIETY_TIERS[satiety_tier_index]
	_apply_satiety_tier_reward(tier)

	satiety_points = 0
	satiety_changed.emit(satiety_points, 0)
	satiety_tier_index += 1

	if satiety_tier_index >= SATIETY_TIERS.size():
		satiety_all_complete = true
		satiety_active = false
	else:
		satiety_active = true

	satiety_tier_state_changed.emit()
	return true

func add_creature_satiety_from_prey(prey_type_id: String) -> int:
	# Creature feeding uses this transaction so satiety fills to the current cap.
	# Once full, additional feed is ignored until the pending reward is claimed.
	return add_creature_satiety_points(get_prey_creature_satiety_points(prey_type_id))

func add_creature_satiety_points(points: int) -> int:
	if points <= 0 or satiety_all_complete or not satiety_active:
		return 0

	var old_points: int = satiety_points
	add_satiety_points(points)
	return maxi(0, satiety_points - old_points)

func _apply_satiety_tier_reward(tier: Dictionary) -> void:
	var amount: int = int(tier.get("amount", 0))
	match String(tier.get("reward_key", "")):
		SATIETY_REWARD_SEED_OUTPUT:
			_satiety_seed_output_bonus += amount
		SATIETY_REWARD_CROP_CAPACITY:
			_satiety_crop_capacity_bonus += amount
		_:
			pass

func get_satiety_points() -> int:
	return satiety_points

func has_ever_gained_satiety() -> bool:
	# One-time UI unlock helper: remains true after the first successful
	# satiety gain, including after later tier resets.
	return _has_ever_gained_satiety or satiety_points > 0 or satiety_tier_index > 0 or satiety_all_complete

func get_satiety_target_points() -> int:
	# Returns the satiety target for the current tier, or 0 if all tiers are done.
	if satiety_tier_index >= SATIETY_TIERS.size():
		return 0
	return int(SATIETY_TIERS[satiety_tier_index]["target"])

func is_satiety_active() -> bool:
	# True when the player can gain satiety points (a tier is in progress).
	return satiety_active

func is_satiety_all_complete() -> bool:
	# True when every tier has been completed and its reward claimed.
	return satiety_all_complete

func is_satiety_tier_full() -> bool:
	# True when the current tier's target has been reached but the reward
	# has not yet been claimed (the "click for reward" state).
	return not satiety_active and not satiety_all_complete

func get_satiety_reward_text() -> String:
	# Returns the flavor text describing the current tier's reward, used by the
	# creature hover tooltip and growth-achieved reward bar. Empty when all tiers
	# are already complete.
	if satiety_tier_index >= SATIETY_TIERS.size():
		return ""
	var tier: Dictionary = SATIETY_TIERS[satiety_tier_index]
	return str(tier.get("reward_text", ""))

func get_satiety_progress_text() -> String:
	# Returns the bottom-line text for the preserved satiety shell.
	# Active: "x / y", tier full: "CLICK FOR REWARD", all done: "COMPLETE".
	if satiety_all_complete:
		return "COMPLETE"
	if not satiety_active:
		return "CLICK FOR REWARD"
	return "%d / %d" % [get_satiety_points(), get_satiety_target_points()]

func has_any_unlocked_resource() -> bool:
	# Returns true once any resource has been discovered at least once.
	# Resource unlocks are persistent run-state, so this is safe for chart gating.
	for unlocked_any in _resource_unlocked.values():
		if bool(unlocked_any):
			return true
	return false
	
func get_first_unlocked_upgrade_id() -> String:
	return first_unlocked_upgrade_id

func get_tracked_upgrade_id() -> String:
	return _tracked_upgrade_id

func set_tracked_upgrade_id(node_id: String) -> void:
	# Stores the one player-tracked upgrade id. The upgrade UI decides which
	# authored nodes are eligible; GameState only owns the shared run-state value.
	var clean_id := String(node_id).strip_edges()
	var old_id := _tracked_upgrade_id
	if old_id == clean_id:
		return
	_tracked_upgrade_id = clean_id
	tracked_upgrade_changed.emit(_tracked_upgrade_id, old_id)

func clear_tracked_upgrade_id() -> void:
	set_tracked_upgrade_id("")

func get_upgrade_rank(node_id: String) -> int:
	return maxi(0, int(_upgrade_ranks.get(node_id, 0)))

func is_upgrade_unlocked(node_id: String) -> bool:
	return get_upgrade_rank(node_id) > 0

func set_upgrade_rank(node_id: String, new_rank: int) -> void:
	# Stores the rank for a node. Max-rank enforcement belongs in the upgrade
	# service/registry layer, since GameState does not own authored node defs.
	var clean_id := String(node_id).strip_edges()
	if clean_id == "":
		return

	var old_rank := get_upgrade_rank(clean_id)
	var clamped_rank := maxi(0, int(new_rank))
	if old_rank == clamped_rank:
		return

	if clamped_rank <= 0:
		_upgrade_ranks.erase(clean_id)
	else:
		_upgrade_ranks[clean_id] = clamped_rank

	# The first upgrade unlocked in a save becomes the visibility origin.
	# It remains fixed until upgrade progress is fully reset.
	if first_unlocked_upgrade_id == "" and clamped_rank > 0:
		first_unlocked_upgrade_id = clean_id
		first_unlocked_upgrade_changed.emit(first_unlocked_upgrade_id)

	upgrade_rank_changed.emit(clean_id, clamped_rank, old_rank)

func add_upgrade_rank(node_id: String, delta: int = 1) -> void:
	if delta == 0:
		return
	set_upgrade_rank(node_id, get_upgrade_rank(node_id) + delta)

func reset_upgrade_progress() -> void:
	# Clears all upgrade progress for the current run/save.
	_upgrade_ranks.clear()
	first_unlocked_upgrade_id = ""
	clear_tracked_upgrade_id()
	clear_upgrade_effect_state()
