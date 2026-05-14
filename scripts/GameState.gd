extends Node

# --- UI layout constants (reference pixels; rely on project stretch settings to scale) ---
# Keep these numbers as "1080p reference" values so the layout stays proportionally identical at 4K.
const UI_MARGIN_PX: int = 15
const UI_REF_WIDTH_PX: int = 1920
const UI_REF_HEIGHT_PX: int = 1080

# --- Containers (data-only, easy to expand later) ---
# We keep these sizes FIXED and NOT derived from fudge size.
# Each entry is a Dictionary so it's easy to paste/share without extra files.
# Max size = 576 x 216
var container_defs: Array[Dictionary] = [
	{
		"id": "plastic_bag",
		"name": "Plastic Bag",
		"size_px": Vector2(147, 72), # fixed size
		"capacity": 1,
		"appeal": 1,
		"debug_color": Color(0.75, 0.75, 0.85, 0.55),
	},
	{
		"id": "big_bowl_dirty",
		"name": "Big Bowl - Dirty",
		"size_px": Vector2(227, 126), # fixed size
		"capacity": 6,
		"appeal": 1,
		"debug_color": Color(0.55, 0.70, 0.55, 0.55),
	},
	{
		"id": "small_trough",
		"name": "small trough",
		"size_px": Vector2(420, 126), # fixed size
		"capacity": 25,
		"appeal": 1,
		"debug_color": Color(0.55, 0.70, 0.55, 0.55),
	},
	{
		"id": "dumpster",
		"name": "dumpster",
		"size_px": Vector2(400, 210), # fixed size
		"capacity": 65,
		"appeal": 1,
		"debug_color": Color(0.55, 0.70, 0.55, 0.55),
	},
	{
		"id": "tall_trough",
		"name": "tall trough",
		"size_px": Vector2(420, 210), # fixed size
		"capacity": 200,
		"appeal": 1,
		"debug_color": Color(0.55, 0.70, 0.55, 0.55),
	},
	{
		"id": "big_trough",
		"name": "big trough",
		"size_px": Vector2(566, 160), # fixed size
		"capacity": 150,
		"appeal": 1,
		"debug_color": Color(0.55, 0.70, 0.55, 0.55),
	},
]

# One-spot knob: default to Small Trough (index 2); see get_container_index_map_text() for the full map.
var active_container_idx: int = 2

func get_active_container_def() -> Dictionary:
	active_container_idx = clampi(active_container_idx, 0, container_defs.size() - 1)
	return container_defs[active_container_idx]

func get_container_def_by_index(idx: int) -> Dictionary:
	idx = clampi(idx, 0, container_defs.size() - 1)
	return container_defs[idx]

func get_container_name_by_index(idx: int) -> String:
	var d := get_container_def_by_index(idx)
	return String(d.get("name", ""))

func get_container_id_by_index(idx: int) -> String:
	var d := get_container_def_by_index(idx)
	return String(d.get("id", ""))

func get_trad_animal_cap() -> int:
	# Trad-animal population is controlled only by the effective Feeding Area cap.
	# Container capacity controls contained fudge, not how many trad animals may
	# exist in the Feeding Area.
	return get_trad_animal_fa_cap()

# Handy for debugging / future dev UI: prints which index is which container.
func get_container_index_map_text() -> String:
	var lines: Array[String] = []
	for i in range(container_defs.size()):
		var d: Dictionary = container_defs[i]
		var nm := String(d.get("name", ""))
		var cid := String(d.get("id", ""))
		lines.append(str(i) + ": " + nm + " (" + cid + ")")
	return "\n".join(lines)
	
func advance_active_container_idx() -> int:
	# Dev/testing helper:
	# Advances to the next container definition and wraps back to 0 after the last.
	# Returns the new active index so callers can react immediately if needed.
	if container_defs.is_empty():
		active_container_idx = 0
		return active_container_idx

	active_container_idx += 1
	if active_container_idx >= container_defs.size():
		active_container_idx = 0

	return active_container_idx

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

# Door -> Fudge
# Type ids used across authored scenes and runtime helpers. Keep these strings
# centralized so door spawning, animal rules, and container overflow all branch
# on the same canonical identifiers.
const FUDGE_TYPE_REGULAR: String = "regular"
const FUDGE_TYPE_SUPER: String = "super"
const FUDGE_TYPE_MEGA: String = "mega"
const TRAD_ANIMAL_VARIANT_STANDARD: String = "standard"
const TRAD_ANIMAL_VARIANT_SUPER: String = "super"
const TRAD_ANIMAL_VARIANT_MEGA: String = "mega"
const RESOURCE_VARIANT_BASE: String = "base"
const RESOURCE_VARIANT_SUPER: String = "super"
const RESOURCE_VARIANT_MEGA: String = "mega"
const TRAD_ANIMAL_SPECIES_IDS: Array[String] = [
	"trash_panda",
	"squirrel",
	"mutt",
	"cat",
	"skunk",
]
# Chum types are authored in button-cycle order. None is intentionally included
# in the same list even though it has no unlock knob or override table.
const CHUM_TYPE_NONE: String = "none"
const CHUM_TYPE_SQUIRREL: String = "squirrel"
const CHUM_TYPE_MUTT: String = "mutt"
const CHUM_TYPE_CAT: String = "cat"
const CHUM_TYPE_SKUNK: String = "skunk"
const CHUM_TYPE_BALANCED: String = "balanced"
const CHUM_TYPE_IDS: Array[String] = [
	CHUM_TYPE_NONE,
	CHUM_TYPE_SQUIRREL,
	CHUM_TYPE_MUTT,
	CHUM_TYPE_CAT,
	CHUM_TYPE_SKUNK,
	CHUM_TYPE_BALANCED,
]
const CHUM_TYPE_DISPLAY_NAMES := {
	CHUM_TYPE_NONE: "None",
	CHUM_TYPE_SQUIRREL: "Squirrel",
	CHUM_TYPE_MUTT: "Mutt",
	CHUM_TYPE_CAT: "Cat",
	CHUM_TYPE_SKUNK: "Skunk",
	CHUM_TYPE_BALANCED: "Balanced",
}
# Non-None Chum types replace the normal trad-animal spawn weights for future
# passive spawns. Keep each table summing to 100 if you want the authored
# weights to read directly as percentages in the debug tooltip.
const CHUM_SPAWN_WEIGHT_TABLES := {
	CHUM_TYPE_SQUIRREL: {
		"trash_panda": 25,
		"squirrel": 50,
		"mutt": 10,
		"cat": 10,
		"skunk": 5,
	},
	CHUM_TYPE_MUTT: {
		"trash_panda": 35,
		"squirrel": 25,
		"mutt": 25,
		"cat": 10,
		"skunk": 5,
	},
	CHUM_TYPE_CAT: {
		"trash_panda": 35,
		"squirrel": 25,
		"mutt": 10,
		"cat": 25,
		"skunk": 5,
	},
	CHUM_TYPE_SKUNK: {
		"trash_panda": 40,
		"squirrel": 25,
		"mutt": 10,
		"cat": 10,
		"skunk": 15,
	},
	CHUM_TYPE_BALANCED: {
		"trash_panda": 25,
		"squirrel": 25,
		"mutt": 20,
		"cat": 20,
		"skunk": 10,
	},
}

var knocks_per_fudge: int = 2
var knock_bar_fill_speed: float = 0.05
var fudge_production_time: float = 1
var knock_decay_delay_seconds: float = 2.0
var fudge_per_trigger: int = 1
# Special-fudge spawn pool knobs.
# These are authored as top-level percentages, but roll_produced_fudge_type_id()
# applies them sequentially: Mega claims from 100% first, Super claims from the
# remaining chance, and Regular inherits whatever is left.
var super_fudge_enabled: bool = false
var mega_fudge_enabled: bool = false
var super_fudge_spawn_chance_percent: float = 100.0
var mega_fudge_spawn_chance_percent: float = 35.0
# Special-fudge values are always expressed in regular-fudge units so container
# intake, overflow decomposition, and future balance changes all share one scale.
var super_fudge_value_in_fudges: int = 5
var mega_fudge_value_in_fudges: int = 25

# Auto-knocker: automation that knocks the door on a fixed real-time interval
# whenever the door is able to receive knocks. The interval accumulator is
# reset to zero any time the door leaves "can receive knocks" state (during
# production, while waiting for production start, or while the feeding-area
# fudge cap is hit), so cadence is: door-ready -> wait full interval -> knock
# -> ... -> threshold -> production -> (timer dormant) -> production done ->
# wait full interval -> knock. There is no in-game UI for this yet; toggle
# auto_knocker_enabled via the debugger / code.
var auto_knocker_enabled: bool = true
var auto_knocker_interval_seconds: float = 0.3

# Hard ceiling on fudge that exists outside the container. Counts landed
# feeding-area fudge, fudge being carried by minion rats, fudge in the act of
# being eaten, AND fudge currently mid-production at a door (so we cannot
# overshoot by one while a knock cycle is already in flight). A value < 0
# means "no cap". When the count reaches the cap, the door stops accepting
# knocks from either the player or the auto-knocker until a slot frees up.
var feeding_area_fudge_cap: int = 10

# Fudge sizing (fallback only)
# Normally we derive fudge size from the instantiated node at runtime.
# This is only used if Godot reports Vector2.ZERO (rare timing/layout edge case).
var fudge_fallback_size_px: Vector2 = Vector2(96, 48)

# Fudge -> Cheese crumbs
var crumbs_min: int = 2
var crumbs_max: int = 3
var resource_collectible_despawn_seconds: float = 10.0

# Drag/drop drift timing
var fudge_drift_seconds: float = 0.5

# Feeding-area animal tuning
var wild_rat_fudge_spawn_seconds: float = 1.5
var rat_eat_time_seconds: float = 2.0
# This is the rat's accumulated "give up and leave" budget while it is not
# actively pursuing or eating its assigned fudge. Future behavior should PAUSE
# this timer during pursue/eat states, not reset it.
var wild_rat_fudge_quit_seconds: float = 15.0
var rat_move_speed_px_per_second: float = 325.0
var rat_wander_retarget_min_seconds: float = 0.5
var rat_wander_retarget_max_seconds: float = 3.0

# Feeding-area occupancy cap for minion rats.
# Future animal types should add their own per-type FA caps beside this one
# (for example dog_fa_cap) rather than introducing a shared animal_fa_cap.
var minion_rat_fa_cap: int = 3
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
# Hard ceiling on live trad animals in the feeding area. Container capacity no
# longer participates in trad-animal population sizing; upgrades should adjust
# this value through set_trad_animal_fa_cap() or the trad_animal_fa_cap tuning key.
var trad_animal_fa_cap: int = 4

# Shared trad-animal passive spawn / wander tuning.
# The passive trad-animal spawn timing and center-excursion tuning live here so
# balance passes or upgrades can change them without touching callers.
var trad_animal_spawn_min_seconds: float = 0.5
var trad_animal_spawn_max_seconds: float = 1.0
var trad_animal_center_wander_chance: float = 0.08
var trad_animal_center_waypoints_min: int = 2
var trad_animal_center_waypoints_max: int = 5
# Chum controls future trad-animal spawn-species weights. None is always
# unlocked and preserves the normal per-species spawn_weight knobs.
var active_chum_type_id: String = CHUM_TYPE_NONE
var squirrel_chum_unlocked: bool = false
var mutt_chum_unlocked: bool = false
var cat_chum_unlocked: bool = false
var skunk_chum_unlocked: bool = false
var balanced_chum_unlocked: bool = false
# Chum V2 toggles add a shared targeted-feeding effect for the active species.
# They are GameState-owned so future upgrades/debug tools can enable each one
# without adding chum UI state.
var squirrel_chum_v2_active: bool = false
var mutt_chum_v2_active: bool = false
var cat_chum_v2_active: bool = false
var skunk_chum_v2_active: bool = false
var chum_v2_cooldown_seconds: float = 50.0
# Global trad-variant controls for the SECOND spawn roll.
# Spawn flow is:
# 1) pick the trad species from spawn_weight / chum
# 2) pick that species' standard/super/mega variant from variant chance knobs
#
# When on, the enabled bools make that variant eligible for every species,
# overriding the per-species enabled bools. The chance override bools only
# control whether the global percentages override the per-species chance
# percentages; they do not enable variants by themselves. Mega still rolls
# before super.
var all_trad_animals_super_enabled: bool = false
var all_trad_animals_mega_enabled: bool = false
var all_trad_animals_super_spawn_chance_override_enabled: bool = true
var all_trad_animals_super_spawn_chance_percent: float = 50.0
var all_trad_animals_mega_spawn_chance_override_enabled: bool = false
var all_trad_animals_mega_spawn_chance_percent: float = 50.0
# Universal subtype-stat overrides. These apply one shared value to every
# species currently spawning as super or mega, but only for the specific stat
# whose paired enable flag is turned on.
var all_super_trad_animals_move_speed_px_per_second_override_enabled: bool = false
var all_super_trad_animals_move_speed_px_per_second_override: float = 220.0
var all_super_trad_animals_eat_time_seconds_override_enabled: bool = false
var all_super_trad_animals_eat_time_seconds_override: float = 2.0
var all_super_trad_animals_fudge_capacity_override_enabled: bool = false
var all_super_trad_animals_fudge_capacity_override: int = 15
var all_mega_trad_animals_move_speed_px_per_second_override_enabled: bool = false
var all_mega_trad_animals_move_speed_px_per_second_override: float = 220.0
var all_mega_trad_animals_eat_time_seconds_override_enabled: bool = false
var all_mega_trad_animals_eat_time_seconds_override: float = 2.0
var all_mega_trad_animals_fudge_capacity_override_enabled: bool = false
var all_mega_trad_animals_fudge_capacity_override: int = 75

# Per-trad-species authored tuning.
# Standard values remain the base variant, while super/mega fields below fork
# only the subtype-specific attributes that should diverge later.
#
# NOTE:
# "spawn weight" here means the weight used when a trad-animal spawn event has
# already occurred and we are selecting WHICH species to spawn.
# It does not affect whether a spawn event happens in the first place.
# The *_super_spawn_chance_percent / *_mega_spawn_chance_percent knobs do not
# change species odds. They only run after this species has already won the
# species-weight roll.
var trash_panda_size_width_px: float = 96.0
var trash_panda_size_height_px: float = 48.0
var trash_panda_spawn_weight: int = 50
var trash_panda_move_speed_px_per_second: float = 225.0
var trash_panda_eat_time_seconds: float = 2.0
var trash_panda_fudge_capacity: int = 2
var trash_panda_shiny_objects_min_per_feed: int = 1
var trash_panda_shiny_objects_max_per_feed: int = 2
var trash_panda_resource_variant_id: String = RESOURCE_VARIANT_BASE
var trash_panda_super_enabled: bool = false
var trash_panda_super_spawn_chance_percent: float = 100.0
var trash_panda_super_size_width_px: float = 96.0
var trash_panda_super_size_height_px: float = 48.0
var trash_panda_super_move_speed_px_per_second: float = 175.0
var trash_panda_super_eat_time_seconds: float = 2.0
var trash_panda_super_fudge_capacity: int = 20
var trash_panda_super_drop_min_per_feed: int = 1
var trash_panda_super_drop_max_per_feed: int = 2
var trash_panda_super_resource_variant_id: String = RESOURCE_VARIANT_SUPER
var trash_panda_mega_enabled: bool = false
var trash_panda_mega_spawn_chance_percent: float = 50.0
var trash_panda_mega_size_width_px: float = 96.0
var trash_panda_mega_size_height_px: float = 48.0
var trash_panda_mega_move_speed_px_per_second: float = 175.0
var trash_panda_mega_eat_time_seconds: float = 2.0
var trash_panda_mega_fudge_capacity: int = 100
var trash_panda_mega_drop_min_per_feed: int = 1
var trash_panda_mega_drop_max_per_feed: int = 2
var trash_panda_mega_resource_variant_id: String = RESOURCE_VARIANT_MEGA

var squirrel_size_width_px: float = 72.0
var squirrel_size_height_px: float = 36.0
var squirrel_spawn_weight: int = 25
var squirrel_move_speed_px_per_second: float = 300.0
var squirrel_eat_time_seconds: float = 2.0
var squirrel_fudge_capacity: int = 1
var squirrel_nuts_min_per_feed: int = 1
var squirrel_nuts_max_per_feed: int = 3
var squirrel_resource_variant_id: String = RESOURCE_VARIANT_BASE
var squirrel_super_enabled: bool = false
var squirrel_super_spawn_chance_percent: float = 100.0
var squirrel_super_size_width_px: float = 72.0
var squirrel_super_size_height_px: float = 36.0
var squirrel_super_move_speed_px_per_second: float = 250.0
var squirrel_super_eat_time_seconds: float = 2.0
var squirrel_super_fudge_capacity: int = 5
var squirrel_super_drop_min_per_feed: int = 1
var squirrel_super_drop_max_per_feed: int = 3
var squirrel_super_resource_variant_id: String = RESOURCE_VARIANT_SUPER
var squirrel_mega_enabled: bool = false
var squirrel_mega_spawn_chance_percent: float = 0.0
var squirrel_mega_size_width_px: float = 72.0
var squirrel_mega_size_height_px: float = 36.0
var squirrel_mega_move_speed_px_per_second: float = 250.0
var squirrel_mega_eat_time_seconds: float = 2.0
var squirrel_mega_fudge_capacity: int = 25
var squirrel_mega_drop_min_per_feed: int = 1
var squirrel_mega_drop_max_per_feed: int = 3
var squirrel_mega_resource_variant_id: String = RESOURCE_VARIANT_MEGA

var mutt_size_width_px: float = 96.0
var mutt_size_height_px: float = 48.0
var mutt_spawn_weight: int = 10
var mutt_move_speed_px_per_second: float = 285.0
var mutt_eat_time_seconds: float = 2.0
var mutt_fudge_capacity: int = 3
var mutt_bones_min_per_feed: int = 1
var mutt_bones_max_per_feed: int = 1
var mutt_resource_variant_id: String = RESOURCE_VARIANT_BASE
var mutt_super_enabled: bool = false
var mutt_super_spawn_chance_percent: float = 0.0
var mutt_super_size_width_px: float = 96.0
var mutt_super_size_height_px: float = 48.0
var mutt_super_move_speed_px_per_second: float = 235.0
var mutt_super_eat_time_seconds: float = 2.0
var mutt_super_fudge_capacity: int = 25
var mutt_super_drop_min_per_feed: int = 1
var mutt_super_drop_max_per_feed: int = 1
var mutt_super_resource_variant_id: String = RESOURCE_VARIANT_SUPER
var mutt_mega_enabled: bool = false
var mutt_mega_spawn_chance_percent: float = 0.0
var mutt_mega_size_width_px: float = 96.0
var mutt_mega_size_height_px: float = 48.0
var mutt_mega_move_speed_px_per_second: float = 235.0
var mutt_mega_eat_time_seconds: float = 2.0
var mutt_mega_fudge_capacity: int = 125
var mutt_mega_drop_min_per_feed: int = 1
var mutt_mega_drop_max_per_feed: int = 1
var mutt_mega_resource_variant_id: String = RESOURCE_VARIANT_MEGA

var cat_size_width_px: float = 84.0
var cat_size_height_px: float = 42.0
var cat_spawn_weight: int = 10
var cat_move_speed_px_per_second: float = 225.0
var cat_eat_time_seconds: float = 2.0
var cat_fudge_capacity: int = 1
var cat_cat_nip_min_per_feed: int = 2
var cat_cat_nip_max_per_feed: int = 3
var cat_resource_variant_id: String = RESOURCE_VARIANT_BASE
var cat_super_enabled: bool = false
var cat_super_spawn_chance_percent: float = 0.0
var cat_super_size_width_px: float = 84.0
var cat_super_size_height_px: float = 42.0
var cat_super_move_speed_px_per_second: float = 175.0
var cat_super_eat_time_seconds: float = 2.0
var cat_super_fudge_capacity: int = 10
var cat_super_drop_min_per_feed: int = 2
var cat_super_drop_max_per_feed: int = 3
var cat_super_resource_variant_id: String = RESOURCE_VARIANT_SUPER
var cat_mega_enabled: bool = false
var cat_mega_spawn_chance_percent: float = 0.0
var cat_mega_size_width_px: float = 84.0
var cat_mega_size_height_px: float = 42.0
var cat_mega_move_speed_px_per_second: float = 175.0
var cat_mega_eat_time_seconds: float = 2.0
var cat_mega_fudge_capacity: int = 50
var cat_mega_drop_min_per_feed: int = 2
var cat_mega_drop_max_per_feed: int = 3
var cat_mega_resource_variant_id: String = RESOURCE_VARIANT_MEGA

var skunk_size_width_px: float = 84.0
var skunk_size_height_px: float = 42.0
var skunk_spawn_weight: int = 5
var skunk_move_speed_px_per_second: float = 175.0
var skunk_eat_time_seconds: float = 2.0
var skunk_fudge_capacity: int = 1
var skunk_stink_glands_min_per_feed: int = 1
var skunk_stink_glands_max_per_feed: int = 3
var skunk_resource_variant_id: String = RESOURCE_VARIANT_BASE
var skunk_super_enabled: bool = false
var skunk_super_spawn_chance_percent: float = 0.0
var skunk_super_size_width_px: float = 84.0
var skunk_super_size_height_px: float = 42.0
var skunk_super_move_speed_px_per_second: float = 125.0
var skunk_super_eat_time_seconds: float = 2.0
var skunk_super_fudge_capacity: int = 15
var skunk_super_drop_min_per_feed: int = 1
var skunk_super_drop_max_per_feed: int = 3
var skunk_super_resource_variant_id: String = RESOURCE_VARIANT_SUPER
var skunk_mega_enabled: bool = false
var skunk_mega_spawn_chance_percent: float = 0.0
var skunk_mega_size_width_px: float = 84.0
var skunk_mega_size_height_px: float = 42.0
var skunk_mega_move_speed_px_per_second: float = 125.0
var skunk_mega_eat_time_seconds: float = 2.0
var skunk_mega_fudge_capacity: int = 75
var skunk_mega_drop_min_per_feed: int = 1
var skunk_mega_drop_max_per_feed: int = 3
var skunk_mega_resource_variant_id: String = RESOURCE_VARIANT_MEGA

# Minion pickup timing for loose resource collectibles.
# This is kept in GameState as authored tuning so future upgrades, temporary
# effects, or debug knobs can adjust pickup speed without rewriting callers.
var minion_resource_pickup_duration_seconds: float = 0.2
# Resource-cleanup mode keeps one minion rat sweeping a local pickup pocket for
# a short real-time window so nearby drops do not get abandoned between jobs.
var minion_resource_pickup_cleanup_radius_px: float = 160.0
var minion_resource_pickup_cleanup_duration_seconds: float = 4.0

# Resource-row manual hold-repeat tuning.
# These authored knobs define the cadence for press-and-hold Sell / Feed:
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
# These are compared against the current effective sell/feed values so the UI
# can mark which action is currently the stronger use of a given resource.
var resource_sell_optimal_benchmark_cents: int = 25
var resource_feed_optimal_benchmark: float = 7.5

# Pathogen is a global post-consumption effect shared by all animals.
# Animals contribute 1 pathogen on exit, provided they have eaten at least
# 1 fudge.
var global_pathogen_multiplier: float = 1.0

# Canonical list of getter-backed tuning keys that upgrades are currently
# allowed to target. Keep this list authoritative here in GameState so the
# upgrade registry validates against the same keys gameplay actually exposes.
const SUPPORTED_UPGRADE_TUNING_INT_KEYS: Array[String] = [
	"knocks_per_fudge",
	"fudge_per_trigger",
	"cash_wallet_capacity_cents",
	"crumbs_min",
	"crumbs_max",
	"minion_rat_fa_cap",
	"minion_rat_mutant_cap",
	"minion_rat_king_cap",
	"trad_animal_fa_cap",
	"trad_animal_center_waypoints_min",
	"trad_animal_center_waypoints_max",
	"trash_panda_spawn_weight",
	"trash_panda_fudge_capacity",
	"trash_panda_shiny_objects_min_per_feed",
	"trash_panda_shiny_objects_max_per_feed",
	"squirrel_spawn_weight",
	"squirrel_fudge_capacity",
	"squirrel_nuts_min_per_feed",
	"squirrel_nuts_max_per_feed",
	"mutt_spawn_weight",
	"mutt_fudge_capacity",
	"mutt_bones_min_per_feed",
	"mutt_bones_max_per_feed",
	"cat_spawn_weight",
	"cat_fudge_capacity",
	"cat_cat_nip_min_per_feed",
	"cat_cat_nip_max_per_feed",
	"skunk_spawn_weight",
	"skunk_fudge_capacity",
	"skunk_stink_glands_min_per_feed",
	"skunk_stink_glands_max_per_feed",
	"feeding_area_fudge_cap",
]

const SUPPORTED_UPGRADE_TUNING_FLOAT_KEYS: Array[String] = [
	"knock_bar_fill_speed",
	"fudge_production_time",
	"knock_decay_delay_seconds",
	"resource_collectible_despawn_seconds",
	"fudge_drift_seconds",
	"wild_rat_fudge_spawn_seconds",
	"rat_eat_time_seconds",
	"wild_rat_fudge_quit_seconds",
	"rat_move_speed_px_per_second",
	"minion_rat_mutant_move_speed_px_per_second",
	"minion_rat_mutant_eat_time_seconds",
	"minion_rat_king_move_speed_px_per_second",
	"minion_rat_king_eat_time_seconds",
	"rat_wander_retarget_min_seconds",
	"rat_wander_retarget_max_seconds",
	"trad_animal_spawn_min_seconds",
	"trad_animal_spawn_max_seconds",
	"trad_animal_center_wander_chance",
	"trash_panda_move_speed_px_per_second",
	"trash_panda_eat_time_seconds",
	"squirrel_move_speed_px_per_second",
	"squirrel_eat_time_seconds",
	"mutt_move_speed_px_per_second",
	"mutt_eat_time_seconds",
	"cat_move_speed_px_per_second",
	"cat_eat_time_seconds",
	"skunk_move_speed_px_per_second",
	"skunk_eat_time_seconds",
	"minion_resource_pickup_duration_seconds",
	"minion_resource_pickup_cleanup_radius_px",
	"minion_resource_pickup_cleanup_duration_seconds",
	"global_pathogen_multiplier",
	"auto_knocker_interval_seconds",
	"chum_v2_cooldown_seconds",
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
signal pathogen_changed(new_amount: int, delta: int)
signal upgrade_rank_changed(node_id: String, new_rank: int, old_rank: int)
signal first_unlocked_upgrade_changed(node_id: String)
# Single tracked-upgrade state lives here so the HUD button, upgrade tree view,
# and tooltip prompt can all stay synchronized without owning duplicate state.
signal tracked_upgrade_changed(new_node_id: String, old_node_id: String)
signal minion_rat_cap_changed(new_cap: int, old_cap: int)
signal minion_rat_population_config_changed()
signal trad_animal_cap_changed(new_cap: int, old_cap: int)
signal chum_type_unlocked(chum_type_id: String)
signal active_chum_type_changed(new_chum_type_id: String, old_chum_type_id: String)

enum AutoMode { NONE, FEED, SELL }

const RESOURCE_OPTIMAL_ACTION_NONE := ""
const RESOURCE_OPTIMAL_ACTION_SELL := "sell"
const RESOURCE_OPTIMAL_ACTION_FEED := "feed"
const RESOURCE_OPTIMAL_SCORE_DIFFERENTIAL_THRESHOLD: float = 0.20

const RES_CHEESE_CRUMBS := "cheese_crumbs"
const RES_BONES := "bones"
const RES_SHINY_OBJECTS := "shiny_objects"
const RES_NUTS := "nuts"
const RES_CAT_NIP := "cat_nip"
const RES_STINK_GLANDS := "stink_glands"

# --- Resource definitions (base values only) ---
# This is the single source of truth for resource properties.
# Later upgrades should modify values through getters/modifier dictionaries,
# not by changing these base definitions at runtime.
const RESOURCE_DEFS := {
	RES_CHEESE_CRUMBS: {
		"display_name": "Cheese Crumbs",
		"sell_value_cents": 10,
		"feed_value": 3,
		"wallet_capacity": 20,
	},
	RES_BONES: {
		"display_name": "Bones",
		"sell_value_cents": 285,
		"feed_value": 65,
		"wallet_capacity": 5,
	},
	RES_SHINY_OBJECTS: {
		"display_name": "Shiny Objects",
		"sell_value_cents": 135,
		"feed_value": 30,
		"wallet_capacity": 15,
	},
	RES_NUTS: {
		"display_name": "Nuts",
		"sell_value_cents": 20,
		"feed_value": 8,
		"wallet_capacity": 15,
	},
	RES_CAT_NIP: {
		"display_name": "Cat Nip",
		"sell_value_cents": 35,
		"feed_value": 14,
		"wallet_capacity": 10,
	},
	RES_STINK_GLANDS: {
		"display_name": "Stink Glands",
		"sell_value_cents": 95,
		"feed_value": 28,
		"wallet_capacity": 10,
	},
}

# Defines the fixed top-to-bottom order for resource rows in the resources chart.
# Main builds rows in this order, then simply hides locked rows, so unlocked
# resources keep this relative arrangement rather than reordering by discovery.
# Later this can still become unlock-driven without moving chart-building logic
# out of GameState again.
const RESOURCE_KEYS_FOR_CHART: Array[String] = [
	RES_CHEESE_CRUMBS,
	RES_SHINY_OBJECTS,
	RES_NUTS,
	RES_BONES,
	RES_CAT_NIP,
	RES_STINK_GLANDS,
]

# Satiety tier definitions.
# Each entry is one tier, played in order. "target" is the satiety points
# needed to complete the tier. "reward" describes what the player receives.
# Rewards are cumulative -- earlier tier rewards stay permanently applied.
# To rebalance: change the numbers below; no other code changes needed.
const SATIETY_TIERS: Array[Dictionary] = [
	{ "target": 10,  "reward": { "resource": RES_CHEESE_CRUMBS, "field": "wallet_capacity", "amount": 1 }, "reward_text": "1: +1 CC wallet (TEST)" },
	{ "target": 200, "reward": { "resource": RES_CHEESE_CRUMBS, "field": "wallet_capacity", "amount": 1 }, "reward_text": "2: +1 CC wallet (TEST)" },
	{ "target": 2500, "reward": { "resource": RES_CHEESE_CRUMBS, "field": "wallet_capacity", "amount": 1 }, "reward_text": "3: +1 CC wallet (TEST)" },
	{ "target": 20000, "reward": { "resource": RES_CHEESE_CRUMBS, "field": "wallet_capacity", "amount": 1 }, "reward_text": "4: +1 CC wallet (TEST)" },
	{ "target": 100000, "reward": { "resource": RES_CHEESE_CRUMBS, "field": "wallet_capacity", "amount": 1 }, "reward_text": "5: +1 CC wallet (TEST)" },
	{ "target": 500000, "reward": { "resource": RES_CHEESE_CRUMBS, "field": "wallet_capacity", "amount": 1 }, "reward_text": "6: +1 CC wallet (TEST)" },
]

# --- Resource runtime modifiers ---
# These stay separate from RESOURCE_DEFS so upgrades can change effective
# values later without mutating the base data table.
var _resource_sell_bonus_cents: Dictionary = {}
var _resource_feed_bonus: Dictionary = {}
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
var _resource_feed_bonus_sources: Dictionary = {}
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
# Disabled: satiety is now stable and only changes through feed gains, tier
# claims, or other explicit transactions. This preserved burn code can be
# re-enabled later by setting `satiety_burn_enabled = true`; when enabled, it
# subtracts 1 satiety point every `satiety_burn_rate_seconds` real seconds while
# a tier is being filled and does not advance while the game is closed.
var satiety_burn_enabled: bool = false
var satiety_burn_rate_seconds: float = 1.0
var _satiety_burn_accum: float = 0.0

# Pathogen tooltip bands.
# Each entry defines the inclusive range and player-facing tooltip copy for one
# authored pathogen band so the bar can explain the current severity tier.
var pathogen_tooltip_bands: Array[Dictionary] = [
	{ "min": 1, "max": 24, "text": "threshold 1: this is a test, intended to verify the wrapping feature of these tooltips for long strings." },
	{ "min": 25, "max": 99, "text": "threshold 2" },
	{ "min": 100, "max": 499, "text": "threshold 3" },
	{ "min": 500, "max": 1999, "text": "threshold 4" },
	{ "min": 2000, "max": 9999, "text": "threshold 5" },
	{ "min": 10000, "max": 39999, "text": "threshold 6" },
	{ "min": 40000, "max": 149999, "text": "threshold 7" },
	{ "min": 150000, "max": 749999, "text": "threshold 8" },
	{ "min": 750000, "max": 2999999, "text": "threshold 9" },
]

# Stored as whole-number pathogen points for now.
# The first UI pass will simply display current / target text.
var pathogen_points: int = 0
var pathogen_target_points: int = 3000000
var _has_ever_gained_pathogen: bool = false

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
	RES_CHEESE_CRUMBS: 0,
	RES_BONES: 0,
	RES_SHINY_OBJECTS: 0,
	RES_NUTS: 0,
	RES_CAT_NIP: 0,
	RES_STINK_GLANDS: 0,
}
var _resource_unlocked: Dictionary = {
	RES_CHEESE_CRUMBS: false,
	RES_BONES: false,
	RES_SHINY_OBJECTS: false,
	RES_NUTS: false,
	RES_CAT_NIP: false,
	RES_STINK_GLANDS: false,
}
var _resource_auto_mode: Dictionary = {
	RES_CHEESE_CRUMBS: AutoMode.NONE,
	RES_BONES: AutoMode.NONE,
	RES_SHINY_OBJECTS: AutoMode.NONE,
	RES_NUTS: AutoMode.NONE,
	RES_CAT_NIP: AutoMode.NONE,
	RES_STINK_GLANDS: AutoMode.NONE,
}
# Resources whose auto-feed was force-disabled when a satiety tier locked.
# Captured in _deselect_all_auto_feed and re-applied in claim_satiety_tier_reward
# when a new tier starts, so players don't have to re-toggle auto-feed every tier.
var _auto_feed_restore_on_next_tier: Array[String] = []
var _auto_sell_restore_when_cash_available: Array[String] = []
var _is_pausing_auto_sell_for_cash_cap: bool = false

# Re-entry guard for auto-sell / auto-feed.
# Positive resource gains funnel through add_resource(...), which may
# immediately trigger a bulk sell/feed depending on the resource's auto mode.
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

func get_resource_base_feed_value(resource_key: String) -> int:
	# Base feed value before upgrades/modifiers.
	var d := get_resource_def(resource_key)
	return maxi(0, int(d.get("feed_value", 0)))

func get_resource_feed_value(resource_key: String) -> int:
	# Effective feed value after runtime modifiers.
	return maxi(0, get_resource_base_feed_value(resource_key) + int(_resource_feed_bonus.get(resource_key, 0)))

func normalize_chum_type_id(chum_type_id: String) -> String:
	# Accepts only authored Chum ids so callers can safely handle debug strings,
	# future upgrade payloads, or save data without branching on every id.
	match String(chum_type_id).strip_edges().to_lower():
		CHUM_TYPE_NONE, CHUM_TYPE_SQUIRREL, CHUM_TYPE_MUTT, CHUM_TYPE_CAT, CHUM_TYPE_SKUNK, CHUM_TYPE_BALANCED:
			return String(chum_type_id).strip_edges().to_lower()
		_:
			return ""

func _get_chum_unlock_property_name(chum_type_id: String) -> String:
	match normalize_chum_type_id(chum_type_id):
		CHUM_TYPE_SQUIRREL:
			return "squirrel_chum_unlocked"
		CHUM_TYPE_MUTT:
			return "mutt_chum_unlocked"
		CHUM_TYPE_CAT:
			return "cat_chum_unlocked"
		CHUM_TYPE_SKUNK:
			return "skunk_chum_unlocked"
		CHUM_TYPE_BALANCED:
			return "balanced_chum_unlocked"
		_:
			return ""

func get_chum_type_display_name(chum_type_id: String) -> String:
	var clean_chum: String = normalize_chum_type_id(chum_type_id)
	if clean_chum == "":
		return ""
	return String(CHUM_TYPE_DISPLAY_NAMES.get(clean_chum, clean_chum.capitalize()))

func get_active_chum_type_id() -> String:
	# Sanitizes active_chum_type_id at read time so bad debug/save values fall
	# back to None instead of breaking button text or spawn selection.
	var clean_chum: String = normalize_chum_type_id(active_chum_type_id)
	if clean_chum == "":
		return CHUM_TYPE_NONE
	return clean_chum

func get_active_chum_type_display_name() -> String:
	return get_chum_type_display_name(get_active_chum_type_id())

func get_active_chum_button_display_name() -> String:
	# HUD label helper: add the V2 suffix only when the active chum has its
	# matching V2 toggle enabled.
	var display_name: String = get_active_chum_type_display_name()
	if get_active_chum_v2_species_id() != "":
		display_name += " V2"
	return display_name

func is_chum_type_unlocked(chum_type_id: String) -> bool:
	var clean_chum: String = normalize_chum_type_id(chum_type_id)
	if clean_chum == CHUM_TYPE_NONE:
		return true
	var property_name: String = _get_chum_unlock_property_name(clean_chum)
	if property_name == "":
		return false
	return bool(get(property_name))

func has_any_unlocked_non_none_chum_type() -> bool:
	for chum_type_id in CHUM_TYPE_IDS:
		if chum_type_id == CHUM_TYPE_NONE:
			continue
		if is_chum_type_unlocked(chum_type_id):
			return true
	return false

func are_all_chum_types_unlocked() -> bool:
	for chum_type_id in CHUM_TYPE_IDS:
		if not is_chum_type_unlocked(chum_type_id):
			return false
	return true

func get_unlocked_chum_type_ids() -> Array[String]:
	# Preserves the authored cycling order while filtering out locked chum.
	var out: Array[String] = []
	for chum_type_id in CHUM_TYPE_IDS:
		if is_chum_type_unlocked(chum_type_id):
			out.append(chum_type_id)
	if out.is_empty():
		out.append(CHUM_TYPE_NONE)
	return out

func set_chum_type_unlocked(chum_type_id: String, unlocked: bool) -> bool:
	# Future upgrade nodes can call this to unlock chum while keeping the UI
	# reveal, cycle order, and fallback-to-None rules centralized.
	var clean_chum: String = normalize_chum_type_id(chum_type_id)
	if clean_chum == "" or clean_chum == CHUM_TYPE_NONE:
		return false

	var property_name: String = _get_chum_unlock_property_name(clean_chum)
	if property_name == "":
		return false

	var new_unlocked := bool(unlocked)
	if bool(get(property_name)) == new_unlocked:
		return false

	set(property_name, new_unlocked)
	if new_unlocked:
		chum_type_unlocked.emit(clean_chum)
	elif get_active_chum_type_id() == clean_chum:
		set_active_chum_type_id(CHUM_TYPE_NONE)
	return true

func unlock_chum_type(chum_type_id: String) -> bool:
	return set_chum_type_unlocked(chum_type_id, true)

func unlock_all_chum_types() -> void:
	# Debug and future bulk-unlock helper; None is always unlocked by definition.
	for chum_type_id in CHUM_TYPE_IDS:
		if chum_type_id == CHUM_TYPE_NONE:
			continue
		unlock_chum_type(chum_type_id)

func set_active_chum_type_id(chum_type_id: String) -> bool:
	var clean_chum: String = normalize_chum_type_id(chum_type_id)
	if clean_chum == "" or not is_chum_type_unlocked(clean_chum):
		return false

	var old_chum: String = get_active_chum_type_id()
	if old_chum == clean_chum:
		return false

	active_chum_type_id = clean_chum
	active_chum_type_changed.emit(clean_chum, old_chum)
	return true

func cycle_active_chum_type() -> String:
	# Advances through currently unlocked Chum types in authored order. None
	# stays in the cycle because it is the player's "normal spawn table" option.
	var unlocked_chum_types: Array[String] = get_unlocked_chum_type_ids()
	var current_chum: String = get_active_chum_type_id()
	var current_index: int = unlocked_chum_types.find(current_chum)
	if current_index < 0:
		current_index = 0

	var next_index: int = (current_index + 1) % unlocked_chum_types.size()
	var next_chum: String = unlocked_chum_types[next_index]
	set_active_chum_type_id(next_chum)
	return get_active_chum_type_id()

func get_active_chum_v2_species_id() -> String:
	# Resolves the one trad species currently armed by Chum V2. The V2 effect is
	# species-specific and only runs when the matching chum is the active chum.
	match get_active_chum_type_id():
		CHUM_TYPE_SQUIRREL:
			return CHUM_TYPE_SQUIRREL if squirrel_chum_v2_active else ""
		CHUM_TYPE_MUTT:
			return CHUM_TYPE_MUTT if mutt_chum_v2_active else ""
		CHUM_TYPE_CAT:
			return CHUM_TYPE_CAT if cat_chum_v2_active else ""
		CHUM_TYPE_SKUNK:
			return CHUM_TYPE_SKUNK if skunk_chum_v2_active else ""
		_:
			return ""

func get_chum_v2_cooldown_seconds() -> float:
	return maxf(0.0, chum_v2_cooldown_seconds + get_tuning_float_bonus("chum_v2_cooldown_seconds"))

func get_active_chum_spawn_weight_for_species(species_id: String) -> int:
	# Returns -1 when None is active so callers can preserve normal spawn_weight
	# tuning. Non-None chum tables are fixed weights for future trad spawns.
	var active_chum: String = get_active_chum_type_id()
	if active_chum == CHUM_TYPE_NONE:
		return -1

	var clean_species: String = normalize_trad_animal_species_id(species_id)
	if clean_species == "":
		return -1

	var table: Dictionary = CHUM_SPAWN_WEIGHT_TABLES.get(active_chum, {})
	if table.is_empty() or not table.has(clean_species):
		return -1
	return maxi(0, int(table.get(clean_species, 0)))

func get_resource_sell_optimal_benchmark_cents() -> int:
	# Authored sell benchmark used by the resource tooltip recommendation logic.
	return maxi(0, resource_sell_optimal_benchmark_cents)

func get_resource_feed_optimal_benchmark() -> float:
	# Authored feed benchmark used by the resource tooltip recommendation logic.
	return maxf(0.0, resource_feed_optimal_benchmark)

func normalize_trad_animal_species_id(species_id: String) -> String:
	match String(species_id).strip_edges().to_lower():
		"trash_panda", "squirrel", "mutt", "cat", "skunk":
			return String(species_id).strip_edges().to_lower()
		"mitt":
			return "mutt"
		_:
			return ""

func normalize_trad_animal_variant_id(variant_id: String) -> String:
	match String(variant_id).strip_edges().to_lower():
		TRAD_ANIMAL_VARIANT_SUPER, TRAD_ANIMAL_VARIANT_MEGA:
			return String(variant_id).strip_edges().to_lower()
		_:
			return TRAD_ANIMAL_VARIANT_STANDARD

func normalize_resource_variant_id(variant_id: String) -> String:
	match String(variant_id).strip_edges().to_lower():
		RESOURCE_VARIANT_SUPER, RESOURCE_VARIANT_MEGA:
			return String(variant_id).strip_edges().to_lower()
		_:
			return RESOURCE_VARIANT_BASE

func _get_trad_animal_variant_property_name(species_id: String, variant_id: String, suffix: String) -> String:
	var clean_species: String = normalize_trad_animal_species_id(species_id)
	if clean_species == "":
		return ""
	var clean_variant: String = normalize_trad_animal_variant_id(variant_id)
	if clean_variant == TRAD_ANIMAL_VARIANT_STANDARD:
		return "%s_%s" % [clean_species, suffix]
	return "%s_%s_%s" % [clean_species, clean_variant, suffix]

func _get_universal_trad_animal_variant_property_name(variant_id: String, suffix: String) -> String:
	var clean_variant: String = normalize_trad_animal_variant_id(variant_id)
	match clean_variant:
		TRAD_ANIMAL_VARIANT_SUPER:
			return "all_super_trad_animals_%s" % suffix
		TRAD_ANIMAL_VARIANT_MEGA:
			return "all_mega_trad_animals_%s" % suffix
		_:
			return ""

func _is_universal_trad_animal_variant_override_enabled(variant_id: String, stat_suffix: String) -> bool:
	var property_name: String = _get_universal_trad_animal_variant_property_name(
		variant_id,
		"%s_override_enabled" % stat_suffix
	)
	if property_name == "":
		return false
	return bool(get(property_name))

func get_trad_animal_spawn_weight_for_species(species_id: String) -> int:
	# FIRST spawn roll: choose which species appears.
	# Chum can replace these species weights, but super/mega variant chances do
	# not participate here. Those are handled by roll_trad_animal_variant_for_species().
	var clean_species: String = normalize_trad_animal_species_id(species_id)
	if clean_species == "":
		return 0

	var chum_weight: int = get_active_chum_spawn_weight_for_species(clean_species)
	if chum_weight >= 0:
		return chum_weight

	var property_name := "%s_spawn_weight" % clean_species
	return maxi(0, int(get(property_name)) + get_tuning_int_bonus(property_name))

func _get_supported_trad_variant_tuning_int_keys() -> Array[String]:
	var keys: Array[String] = []
	for species_id in TRAD_ANIMAL_SPECIES_IDS:
		for variant_id in [TRAD_ANIMAL_VARIANT_SUPER, TRAD_ANIMAL_VARIANT_MEGA]:
			var prefix: String = "%s_%s" % [species_id, variant_id]
			keys.append("%s_fudge_capacity" % prefix)
			keys.append("%s_drop_min_per_feed" % prefix)
			keys.append("%s_drop_max_per_feed" % prefix)
	return keys

func _get_supported_trad_variant_tuning_float_keys() -> Array[String]:
	var keys: Array[String] = []
	for species_id in TRAD_ANIMAL_SPECIES_IDS:
		for variant_id in [TRAD_ANIMAL_VARIANT_SUPER, TRAD_ANIMAL_VARIANT_MEGA]:
			var prefix: String = "%s_%s" % [species_id, variant_id]
			keys.append("%s_move_speed_px_per_second" % prefix)
			keys.append("%s_eat_time_seconds" % prefix)
	return keys

func get_trad_animal_resource_key_for_species(species_id: String) -> String:
	match normalize_trad_animal_species_id(species_id):
		"trash_panda":
			return RES_SHINY_OBJECTS
		"squirrel":
			return RES_NUTS
		"mutt":
			return RES_BONES
		"cat":
			return RES_CAT_NIP
		"skunk":
			return RES_STINK_GLANDS
		_:
			return ""

func _is_trad_animal_variant_spawnable_for_species(species_id: String, variant_id: String) -> bool:
	# Variant enable flags only mean "this variant may be selected after this
	# species wins the species roll." When on, global enabled bools make the
	# variant eligible for every species, but they never make the species itself
	# more or less likely to be picked.
	var clean_species: String = normalize_trad_animal_species_id(species_id)
	if clean_species == "":
		return false

	match normalize_trad_animal_variant_id(variant_id):
		TRAD_ANIMAL_VARIANT_MEGA:
			if all_trad_animals_mega_enabled:
				return true
			return bool(get("%s_mega_enabled" % clean_species))
		TRAD_ANIMAL_VARIANT_SUPER:
			if all_trad_animals_super_enabled:
				return true
			return bool(get("%s_super_enabled" % clean_species))
		_:
			return false

func get_trad_animal_variant_spawn_chance_percent_for_species(species_id: String, variant_id: String) -> float:
	# SECOND spawn roll tuning: resolve the active chance for one already-chosen
	# species to appear as this variant. Global chance override bools choose the
	# global percentages when this variant is already spawnable; otherwise each
	# species keeps its own chance.
	var clean_species: String = normalize_trad_animal_species_id(species_id)
	if clean_species == "":
		return 0.0

	var clean_variant: String = normalize_trad_animal_variant_id(variant_id)
	if not _is_trad_animal_variant_spawnable_for_species(clean_species, clean_variant):
		return 0.0

	match clean_variant:
		TRAD_ANIMAL_VARIANT_MEGA:
			if all_trad_animals_mega_spawn_chance_override_enabled:
				return clampf(all_trad_animals_mega_spawn_chance_percent, 0.0, 100.0)
			return clampf(float(get("%s_mega_spawn_chance_percent" % clean_species)), 0.0, 100.0)
		TRAD_ANIMAL_VARIANT_SUPER:
			if all_trad_animals_super_spawn_chance_override_enabled:
				return clampf(all_trad_animals_super_spawn_chance_percent, 0.0, 100.0)
			return clampf(float(get("%s_super_spawn_chance_percent" % clean_species)), 0.0, 100.0)

	return 0.0

func roll_trad_animal_variant_for_species(species_id: String) -> String:
	# SECOND spawn roll: choose standard/super/mega for an already-selected
	# species. This does not affect the species spawn table. Mega claims chance
	# first; super can only claim the remainder; standard receives anything left.
	var clean_species: String = normalize_trad_animal_species_id(species_id)
	if clean_species == "":
		return TRAD_ANIMAL_VARIANT_STANDARD

	var remaining_percent: float = 100.0
	var mega_percent: float = 0.0
	var super_percent: float = 0.0

	if _is_trad_animal_variant_spawnable_for_species(clean_species, TRAD_ANIMAL_VARIANT_MEGA):
		mega_percent = minf(
			remaining_percent,
			get_trad_animal_variant_spawn_chance_percent_for_species(clean_species, TRAD_ANIMAL_VARIANT_MEGA)
		)
		remaining_percent -= mega_percent

	if _is_trad_animal_variant_spawnable_for_species(clean_species, TRAD_ANIMAL_VARIANT_SUPER):
		super_percent = minf(
			remaining_percent,
			get_trad_animal_variant_spawn_chance_percent_for_species(clean_species, TRAD_ANIMAL_VARIANT_SUPER)
		)

	var roll_percent: float = randf() * 100.0
	if roll_percent < mega_percent:
		return TRAD_ANIMAL_VARIANT_MEGA
	if roll_percent < mega_percent + super_percent:
		return TRAD_ANIMAL_VARIANT_SUPER
	return TRAD_ANIMAL_VARIANT_STANDARD

func get_highest_spawnable_trad_animal_variant_for_species(species_id: String) -> String:
	# Tooltip/recommendation scoring uses the highest special variant currently
	# allowed for this species, while actual drops remain per spawned instance.
	var clean_species: String = normalize_trad_animal_species_id(species_id)
	if clean_species == "":
		return TRAD_ANIMAL_VARIANT_STANDARD

	if _is_trad_animal_variant_spawnable_for_species(clean_species, TRAD_ANIMAL_VARIANT_MEGA):
		return TRAD_ANIMAL_VARIANT_MEGA
	if _is_trad_animal_variant_spawnable_for_species(clean_species, TRAD_ANIMAL_VARIANT_SUPER):
		return TRAD_ANIMAL_VARIANT_SUPER
	return TRAD_ANIMAL_VARIANT_STANDARD

func get_active_trad_animal_variant_for_species(species_id: String) -> String:
	# Legacy helper name for callers that need a single calculation variant.
	# Spawn code should use roll_trad_animal_variant_for_species() instead.
	return get_highest_spawnable_trad_animal_variant_for_species(species_id)

func has_any_special_trad_animal_variant_enabled() -> bool:
	# Container compaction keys off this helper so runtime code can detect when
	# any super/mega trad-animal behavior is live without duplicating checks.
	if all_trad_animals_super_enabled or all_trad_animals_mega_enabled:
		return true

	for species_id in TRAD_ANIMAL_SPECIES_IDS:
		if bool(get("%s_super_enabled" % species_id)):
			return true
		if bool(get("%s_mega_enabled" % species_id)):
			return true

	return false

func get_trad_animal_size_for_variant(species_id: String, variant_id: String) -> Vector2:
	var width_property: String = _get_trad_animal_variant_property_name(species_id, variant_id, "size_width_px")
	var height_property: String = _get_trad_animal_variant_property_name(species_id, variant_id, "size_height_px")
	if width_property == "" or height_property == "":
		return Vector2.ZERO

	return Vector2(
		maxf(0.0, float(get(width_property))),
		maxf(0.0, float(get(height_property)))
	)

func get_trad_animal_move_speed_px_per_second_for_variant(species_id: String, variant_id: String) -> float:
	var clean_variant: String = normalize_trad_animal_variant_id(variant_id)
	if _is_universal_trad_animal_variant_override_enabled(clean_variant, "move_speed_px_per_second"):
		var override_property: String = _get_universal_trad_animal_variant_property_name(
			clean_variant,
			"move_speed_px_per_second_override"
		)
		return maxf(0.0, float(get(override_property)))
	var property_name: String = _get_trad_animal_variant_property_name(species_id, variant_id, "move_speed_px_per_second")
	if property_name == "":
		return 0.0
	return maxf(0.0, float(get(property_name)) + get_tuning_float_bonus(property_name))

func get_trad_animal_eat_time_seconds_for_variant(species_id: String, variant_id: String) -> float:
	var clean_variant: String = normalize_trad_animal_variant_id(variant_id)
	if _is_universal_trad_animal_variant_override_enabled(clean_variant, "eat_time_seconds"):
		var override_property: String = _get_universal_trad_animal_variant_property_name(
			clean_variant,
			"eat_time_seconds_override"
		)
		return maxf(0.0, float(get(override_property)))
	var property_name: String = _get_trad_animal_variant_property_name(species_id, variant_id, "eat_time_seconds")
	if property_name == "":
		return 0.0
	return maxf(0.0, float(get(property_name)) + get_tuning_float_bonus(property_name))

func get_trad_animal_fudge_capacity_for_variant(species_id: String, variant_id: String) -> int:
	var clean_variant: String = normalize_trad_animal_variant_id(variant_id)
	if _is_universal_trad_animal_variant_override_enabled(clean_variant, "fudge_capacity"):
		var override_property: String = _get_universal_trad_animal_variant_property_name(
			clean_variant,
			"fudge_capacity_override"
		)
		return maxi(0, int(get(override_property)))
	var property_name: String = _get_trad_animal_variant_property_name(species_id, variant_id, "fudge_capacity")
	if property_name == "":
		return 0
	return maxi(0, int(get(property_name)) + get_tuning_int_bonus(property_name))

func get_trad_animal_bite_value_in_fudges_for_variant(_species_id: String, variant_id: String) -> int:
	# Super and mega trad animals chew more value per bite while keeping their
	# normal eat cadence.
	match normalize_trad_animal_variant_id(variant_id):
		TRAD_ANIMAL_VARIANT_SUPER:
			return get_super_fudge_value_in_fudges()
		TRAD_ANIMAL_VARIANT_MEGA:
			return get_mega_fudge_value_in_fudges()
		_:
			return 1

func get_trad_animal_drop_min_per_feed_for_variant(species_id: String, variant_id: String) -> int:
	var clean_species: String = normalize_trad_animal_species_id(species_id)
	var clean_variant: String = normalize_trad_animal_variant_id(variant_id)
	if clean_variant == TRAD_ANIMAL_VARIANT_STANDARD:
		match clean_species:
			"trash_panda":
				return get_trash_panda_shiny_objects_min_per_feed()
			"squirrel":
				return get_squirrel_nuts_min_per_feed()
			"mutt":
				return get_mutt_bones_min_per_feed()
			"cat":
				return get_cat_cat_nip_min_per_feed()
			"skunk":
				return get_skunk_stink_glands_min_per_feed()
			_:
				return 0

	var property_name: String = _get_trad_animal_variant_property_name(clean_species, clean_variant, "drop_min_per_feed")
	if property_name == "":
		return 0
	return maxi(0, int(get(property_name)) + get_tuning_int_bonus(property_name))

func get_trad_animal_drop_max_per_feed_for_variant(species_id: String, variant_id: String) -> int:
	var clean_species: String = normalize_trad_animal_species_id(species_id)
	var clean_variant: String = normalize_trad_animal_variant_id(variant_id)
	if clean_variant == TRAD_ANIMAL_VARIANT_STANDARD:
		match clean_species:
			"trash_panda":
				return get_trash_panda_shiny_objects_max_per_feed()
			"squirrel":
				return get_squirrel_nuts_max_per_feed()
			"mutt":
				return get_mutt_bones_max_per_feed()
			"cat":
				return get_cat_cat_nip_max_per_feed()
			"skunk":
				return get_skunk_stink_glands_max_per_feed()
			_:
				return 0

	var property_name: String = _get_trad_animal_variant_property_name(clean_species, clean_variant, "drop_max_per_feed")
	if property_name == "":
		return 0
	return maxi(
		get_trad_animal_drop_min_per_feed_for_variant(clean_species, clean_variant),
		int(get(property_name)) + get_tuning_int_bonus(property_name)
	)

func get_trad_animal_resource_variant_id_for_variant(species_id: String, variant_id: String) -> String:
	var property_name: String = _get_trad_animal_variant_property_name(species_id, variant_id, "resource_variant_id")
	if property_name == "":
		return RESOURCE_VARIANT_BASE
	return normalize_resource_variant_id(String(get(property_name)))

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
	var min_drop: int = 0
	var max_drop: int = 0
	var collect_multiplier: int = 1

	match resource_key:
		RES_CHEESE_CRUMBS:
			min_drop = get_crumbs_min()
			max_drop = get_crumbs_max()
		_:
			var species_id: String = ""
			match resource_key:
				RES_SHINY_OBJECTS:
					species_id = "trash_panda"
				RES_NUTS:
					species_id = "squirrel"
				RES_BONES:
					species_id = "mutt"
				RES_CAT_NIP:
					species_id = "cat"
				RES_STINK_GLANDS:
					species_id = "skunk"
				_:
					return 1.0

			var calculation_variant: String = get_highest_spawnable_trad_animal_variant_for_species(species_id)
			min_drop = get_trad_animal_drop_min_per_feed_for_variant(species_id, calculation_variant)
			max_drop = get_trad_animal_drop_max_per_feed_for_variant(species_id, calculation_variant)
			var resource_variant_id: String = get_trad_animal_resource_variant_id_for_variant(species_id, calculation_variant)
			collect_multiplier = get_resource_variant_collect_amount(resource_variant_id)

	return ((float(min_drop) + float(max_drop)) / 2.0) * float(collect_multiplier)

func _get_resource_drop_rate_adjusted_sell_value(resource_key: String) -> float:
	# Sell-side tooltip scoring compares the current effective sell value scaled
	# by the resource's average authored drop amount.
	return float(get_resource_sell_value_cents(resource_key)) * get_resource_average_drop_rate(resource_key)

func _get_resource_drop_rate_adjusted_feed_value(resource_key: String) -> float:
	# Feed-side tooltip scoring compares the current effective feed value scaled
	# by the resource's average authored drop amount.
	return float(get_resource_feed_value(resource_key)) * get_resource_average_drop_rate(resource_key)

func _get_resource_sell_optimal_score(resource_key: String) -> float:
	# Converts the effective sell value into a relative score above/below the
	# authored sell benchmark so sell and feed can be compared fairly after the
	# resource's average drop amount has been factored in.
	var benchmark := float(get_resource_sell_optimal_benchmark_cents())
	if benchmark <= 0.0:
		return -INF
	return (_get_resource_drop_rate_adjusted_sell_value(resource_key) / benchmark) - 1.0

func _get_resource_feed_optimal_score(resource_key: String) -> float:
	# Converts the effective feed value into a relative score above/below the
	# authored feed benchmark so sell and feed can be compared fairly after the
	# resource's average drop amount has been factored in.
	var benchmark := get_resource_feed_optimal_benchmark()
	if benchmark <= 0.0:
		return -INF
	return (_get_resource_drop_rate_adjusted_feed_value(resource_key) / benchmark) - 1.0

func get_resource_optimal_action(resource_key: String) -> String:
	# Returns which action is currently the stronger benchmark-relative use of
	# this resource for tooltip messaging: "sell", "feed", or "" for neither.
	if not resource_exists(resource_key):
		return RESOURCE_OPTIMAL_ACTION_NONE

	var sell_score := _get_resource_sell_optimal_score(resource_key)
	var feed_score := _get_resource_feed_optimal_score(resource_key)
	var winning_action := RESOURCE_OPTIMAL_ACTION_SELL
	var winning_score := sell_score

	if feed_score > sell_score:
		winning_action = RESOURCE_OPTIMAL_ACTION_FEED
		winning_score = feed_score

	if winning_score <= 0.0:
		return RESOURCE_OPTIMAL_ACTION_NONE

	if is_finite(sell_score) and is_finite(feed_score):
		if absf(sell_score - feed_score) < RESOURCE_OPTIMAL_SCORE_DIFFERENTIAL_THRESHOLD:
			return RESOURCE_OPTIMAL_ACTION_NONE

	return winning_action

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
	var old_minion_rat_cap: int = get_minion_rat_cap()
	var old_minion_rat_population_signature: Dictionary = _get_minion_rat_population_config_signature()
	var old_trad_animal_cap: int = get_trad_animal_cap()
	_upgrade_flags.clear()
	_upgrade_flag_sources.clear()
	_tuning_int_bonus.clear()
	_tuning_int_sources.clear()
	_tuning_float_bonus.clear()
	_tuning_float_sources.clear()
	_resource_sell_bonus_cents.clear()
	_resource_feed_bonus.clear()
	_resource_wallet_capacity_bonus.clear()
	_resource_sell_bonus_sources.clear()
	_resource_feed_bonus_sources.clear()
	_resource_wallet_capacity_bonus_sources.clear()
	_emit_minion_rat_cap_changed_if_needed(old_minion_rat_cap)
	_emit_minion_rat_population_config_changed_if_needed(old_minion_rat_population_signature)
	_emit_trad_animal_cap_changed_if_needed(old_trad_animal_cap)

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
	var old_minion_rat_cap: int = get_minion_rat_cap()
	var old_minion_rat_population_signature: Dictionary = _get_minion_rat_population_config_signature()
	var old_trad_animal_cap: int = get_trad_animal_cap()
	if total == 0:
		_tuning_int_bonus.erase(clean_key)
		_tuning_int_sources.erase(clean_key)
	else:
		_tuning_int_bonus[clean_key] = int(total)
		_tuning_int_sources[clean_key] = sources.duplicate(true)
	if clean_key == "minion_rat_fa_cap":
		_emit_minion_rat_cap_changed_if_needed(old_minion_rat_cap)
	if clean_key in ["minion_rat_fa_cap", "minion_rat_mutant_cap", "minion_rat_king_cap"]:
		_emit_minion_rat_population_config_changed_if_needed(old_minion_rat_population_signature)
	if clean_key == "trad_animal_fa_cap":
		_emit_trad_animal_cap_changed_if_needed(old_trad_animal_cap)

func _emit_minion_rat_cap_changed_if_needed(old_cap: int) -> void:
	var new_cap: int = get_minion_rat_cap()
	if new_cap == old_cap:
		return
	minion_rat_cap_changed.emit(new_cap, old_cap)

func _emit_trad_animal_cap_changed_if_needed(old_cap: int) -> void:
	var new_cap: int = get_trad_animal_cap()
	if new_cap == old_cap:
		return
	trad_animal_cap_changed.emit(new_cap, old_cap)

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
		"feed_value":
			if total == 0:
				_resource_feed_bonus.erase(clean_resource)
				_resource_feed_bonus_sources.erase(clean_resource)
			else:
				_resource_feed_bonus[clean_resource] = int(total)
				_resource_feed_bonus_sources[clean_resource] = sources.duplicate(true)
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
		"feed_value":
			var feed_out: Array = _resource_feed_bonus_sources.get(clean_resource, [])
			return feed_out.duplicate(true)
		"wallet_capacity":
			var wallet_out: Array = _resource_wallet_capacity_bonus_sources.get(clean_resource, [])
			return wallet_out.duplicate(true)
	var empty_out: Array = []
	return empty_out

func get_supported_upgrade_tuning_int_keys() -> Array[String]:
	# Returns a duplicated list so validators/callers do not mutate the shared
	# authoritative key list in place.
	var keys := SUPPORTED_UPGRADE_TUNING_INT_KEYS.duplicate()
	keys.append_array(_get_supported_trad_variant_tuning_int_keys())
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
	keys.append_array(_get_supported_trad_variant_tuning_float_keys())
	return keys

func is_supported_upgrade_tuning_int_key(key: String) -> bool:
	return get_supported_upgrade_tuning_int_keys().has(String(key).strip_edges())

func is_supported_upgrade_tuning_float_key(key: String) -> bool:
	return get_supported_upgrade_tuning_float_keys().has(String(key).strip_edges())

func get_knocks_per_fudge() -> int:
	# Effective knock threshold after upgrade-derived tuning modifiers.
	return maxi(1, knocks_per_fudge + get_tuning_int_bonus("knocks_per_fudge"))

func dev_decrement_effective_knocks_per_fudge() -> void:
	# Debug-only helper used by the main-screen test button.
	# Reduces the EFFECTIVE knock threshold by 1 while keeping the result clamped
	# to a minimum of 1, so runtime safeguard testing still behaves sensibly even
	# if upgrade bonuses are added later.
	var current_effective: int = get_knocks_per_fudge()
	var target_effective: int = maxi(1, current_effective - 1)
	var current_bonus: int = get_tuning_int_bonus("knocks_per_fudge")
	knocks_per_fudge = maxi(1, target_effective - current_bonus)

func get_knock_bar_fill_speed() -> float:
	# Effective UI tween duration for the door knock bar fill/drain animation.
	return maxf(0.0, knock_bar_fill_speed + get_tuning_float_bonus("knock_bar_fill_speed"))

func get_fudge_production_time() -> float:
	# Effective time spent producing a fudge after the knock bar reaches full.
	return maxf(0.0, fudge_production_time + get_tuning_float_bonus("fudge_production_time"))

func get_knock_decay_delay_seconds() -> float:
	# Effective idle delay before a door with stored knocks becomes eligible to decay.
	return maxf(0.0, knock_decay_delay_seconds + get_tuning_float_bonus("knock_decay_delay_seconds"))

func get_fudge_per_trigger() -> int:
	# Effective fudge count per completed knock cycle.
	return maxi(0, fudge_per_trigger + get_tuning_int_bonus("fudge_per_trigger"))

func is_super_fudge_enabled() -> bool:
	return super_fudge_enabled

func is_mega_fudge_enabled() -> bool:
	return mega_fudge_enabled

func get_super_fudge_spawn_chance_percent() -> float:
	# Special-fudge spawn chances are authored as percentages so designers can
	# reason about the pool directly. The effective value is clamped to the
	# valid 0-100 range before door production rolls consume it.
	return clampf(super_fudge_spawn_chance_percent, 0.0, 100.0)

func get_mega_fudge_spawn_chance_percent() -> float:
	return clampf(mega_fudge_spawn_chance_percent, 0.0, 100.0)

func get_super_fudge_value_in_fudges() -> int:
	# Large fudge values are expressed in regular-fudge units so container intake
	# and future balance changes can branch on one shared meaning.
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

func roll_produced_fudge_type_id() -> String:
	# Resolves one produced fudge type from the authored pool. Mega claims its
	# share first, Super claims from what remains, and Regular inherits the rest.
	var remaining_percent: float = 100.0
	var mega_percent: float = 0.0
	var super_percent: float = 0.0

	if is_mega_fudge_enabled():
		mega_percent = minf(remaining_percent, get_mega_fudge_spawn_chance_percent())
		remaining_percent -= mega_percent

	if is_super_fudge_enabled():
		super_percent = minf(remaining_percent, get_super_fudge_spawn_chance_percent())
		remaining_percent -= super_percent

	var roll_percent: float = randf() * 100.0
	if roll_percent < mega_percent:
		return FUDGE_TYPE_MEGA
	if roll_percent < mega_percent + super_percent:
		return FUDGE_TYPE_SUPER
	return FUDGE_TYPE_REGULAR

func get_auto_knocker_enabled() -> bool:
	# Simple passthrough so callers go through a single read path in case we
	# later add overrides (upgrades, temporary effects, debug forces).
	return auto_knocker_enabled

func get_auto_knocker_interval_seconds() -> float:
	# Effective auto-knocker interval after upgrade-derived tuning modifiers.
	# Clamped to a small positive floor so bugs/upgrades cannot produce a
	# zero-interval runaway knock loop.
	return maxf(0.05, auto_knocker_interval_seconds + get_tuning_float_bonus("auto_knocker_interval_seconds"))

func get_feeding_area_fudge_cap() -> int:
	# Effective feeding-area fudge cap. Returns -1 as a sentinel for "no cap",
	# so callers can skip the cap check entirely when the feature is off.
	if feeding_area_fudge_cap < 0:
		return -1
	return maxi(0, feeding_area_fudge_cap + get_tuning_int_bonus("feeding_area_fudge_cap"))

func get_crumbs_min() -> int:
	return maxi(0, crumbs_min + get_tuning_int_bonus("crumbs_min"))

func get_crumbs_max() -> int:
	return maxi(get_crumbs_min(), crumbs_max + get_tuning_int_bonus("crumbs_max"))

func get_resource_collectible_despawn_seconds() -> float:
	return maxf(
		0.0,
		resource_collectible_despawn_seconds + get_tuning_float_bonus("resource_collectible_despawn_seconds")
	)

func get_fudge_drift_seconds() -> float:
	return maxf(0.0, fudge_drift_seconds + get_tuning_float_bonus("fudge_drift_seconds"))
 
func get_wild_rat_fudge_spawn_seconds() -> float:
	return maxf(0.0, wild_rat_fudge_spawn_seconds + get_tuning_float_bonus("wild_rat_fudge_spawn_seconds"))

func get_rat_eat_time_seconds() -> float:
	return maxf(0.0, rat_eat_time_seconds + get_tuning_float_bonus("rat_eat_time_seconds"))

func get_wild_rat_fudge_quit_seconds() -> float:
	return maxf(0.0, wild_rat_fudge_quit_seconds + get_tuning_float_bonus("wild_rat_fudge_quit_seconds"))

func get_rat_move_speed_px_per_second() -> float:
	return maxf(0.0, rat_move_speed_px_per_second + get_tuning_float_bonus("rat_move_speed_px_per_second"))

func get_rat_wander_retarget_min_seconds() -> float:
	return maxf(0.0, rat_wander_retarget_min_seconds + get_tuning_float_bonus("rat_wander_retarget_min_seconds"))

func get_rat_wander_retarget_max_seconds() -> float:
	return maxf(
		get_rat_wander_retarget_min_seconds(),
		rat_wander_retarget_max_seconds + get_tuning_float_bonus("rat_wander_retarget_max_seconds")
	)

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

func get_trad_animal_fa_cap() -> int:
	return maxi(0, trad_animal_fa_cap + get_tuning_int_bonus("trad_animal_fa_cap"))

func set_trad_animal_fa_cap(value: int) -> void:
	# Updates the authored trad-animal population cap through one helper so
	# runtime callers emit the same change signal as upgrade tuning bonuses.
	var new_value: int = maxi(0, value)
	if trad_animal_fa_cap == new_value:
		return
	var old_cap: int = get_trad_animal_cap()
	trad_animal_fa_cap = new_value
	_emit_trad_animal_cap_changed_if_needed(old_cap)

func get_trad_animal_spawn_min_seconds() -> float:
	return maxf(0.0, trad_animal_spawn_min_seconds + get_tuning_float_bonus("trad_animal_spawn_min_seconds"))

func get_trad_animal_spawn_max_seconds() -> float:
	return maxf(
		get_trad_animal_spawn_min_seconds(),
		trad_animal_spawn_max_seconds + get_tuning_float_bonus("trad_animal_spawn_max_seconds")
	)

func get_trad_animal_center_wander_chance() -> float:
	return clampf(
		trad_animal_center_wander_chance + get_tuning_float_bonus("trad_animal_center_wander_chance"),
		0.0,
		1.0
	)

func get_trad_animal_center_waypoints_min() -> int:
	return maxi(0, trad_animal_center_waypoints_min + get_tuning_int_bonus("trad_animal_center_waypoints_min"))

func get_trad_animal_center_waypoints_max() -> int:
	return maxi(
		get_trad_animal_center_waypoints_min(),
		trad_animal_center_waypoints_max + get_tuning_int_bonus("trad_animal_center_waypoints_max")
	)

func get_trash_panda_move_speed_px_per_second() -> float:
	return maxf(
		0.0,
		trash_panda_move_speed_px_per_second + get_tuning_float_bonus("trash_panda_move_speed_px_per_second")
	)

func get_trash_panda_eat_time_seconds() -> float:
	return maxf(0.0, trash_panda_eat_time_seconds + get_tuning_float_bonus("trash_panda_eat_time_seconds"))

func get_trash_panda_fudge_capacity() -> int:
	return maxi(0, trash_panda_fudge_capacity + get_tuning_int_bonus("trash_panda_fudge_capacity"))

func get_trash_panda_shiny_objects_min_per_feed() -> int:
	return maxi(
		0,
		trash_panda_shiny_objects_min_per_feed + get_tuning_int_bonus("trash_panda_shiny_objects_min_per_feed")
	)

func get_trash_panda_shiny_objects_max_per_feed() -> int:
	return maxi(
		get_trash_panda_shiny_objects_min_per_feed(),
		trash_panda_shiny_objects_max_per_feed + get_tuning_int_bonus("trash_panda_shiny_objects_max_per_feed")
	)

func get_trash_panda_spawn_weight() -> int:
	return get_trad_animal_spawn_weight_for_species("trash_panda")

func get_squirrel_spawn_weight() -> int:
	return get_trad_animal_spawn_weight_for_species("squirrel")

func get_squirrel_move_speed_px_per_second() -> float:
	return maxf(0.0, squirrel_move_speed_px_per_second + get_tuning_float_bonus("squirrel_move_speed_px_per_second"))

func get_squirrel_eat_time_seconds() -> float:
	return maxf(0.0, squirrel_eat_time_seconds + get_tuning_float_bonus("squirrel_eat_time_seconds"))

func get_squirrel_fudge_capacity() -> int:
	return maxi(0, squirrel_fudge_capacity + get_tuning_int_bonus("squirrel_fudge_capacity"))

func get_squirrel_nuts_min_per_feed() -> int:
	return maxi(0, squirrel_nuts_min_per_feed + get_tuning_int_bonus("squirrel_nuts_min_per_feed"))

func get_squirrel_nuts_max_per_feed() -> int:
	return maxi(
		get_squirrel_nuts_min_per_feed(),
		squirrel_nuts_max_per_feed + get_tuning_int_bonus("squirrel_nuts_max_per_feed")
	)

func get_mutt_spawn_weight() -> int:
	return get_trad_animal_spawn_weight_for_species("mutt")

func get_mutt_move_speed_px_per_second() -> float:
	return maxf(0.0, mutt_move_speed_px_per_second + get_tuning_float_bonus("mutt_move_speed_px_per_second"))

func get_mutt_eat_time_seconds() -> float:
	return maxf(0.0, mutt_eat_time_seconds + get_tuning_float_bonus("mutt_eat_time_seconds"))

func get_mutt_fudge_capacity() -> int:
	return maxi(0, mutt_fudge_capacity + get_tuning_int_bonus("mutt_fudge_capacity"))

func get_mutt_bones_min_per_feed() -> int:
	return maxi(0, mutt_bones_min_per_feed + get_tuning_int_bonus("mutt_bones_min_per_feed"))

func get_mutt_bones_max_per_feed() -> int:
	return maxi(
		get_mutt_bones_min_per_feed(),
		mutt_bones_max_per_feed + get_tuning_int_bonus("mutt_bones_max_per_feed")
	)

func get_cat_spawn_weight() -> int:
	return get_trad_animal_spawn_weight_for_species("cat")

func get_cat_move_speed_px_per_second() -> float:
	return maxf(0.0, cat_move_speed_px_per_second + get_tuning_float_bonus("cat_move_speed_px_per_second"))

func get_cat_eat_time_seconds() -> float:
	return maxf(0.0, cat_eat_time_seconds + get_tuning_float_bonus("cat_eat_time_seconds"))

func get_cat_fudge_capacity() -> int:
	return maxi(0, cat_fudge_capacity + get_tuning_int_bonus("cat_fudge_capacity"))

func get_cat_cat_nip_min_per_feed() -> int:
	return maxi(0, cat_cat_nip_min_per_feed + get_tuning_int_bonus("cat_cat_nip_min_per_feed"))

func get_cat_cat_nip_max_per_feed() -> int:
	return maxi(
		get_cat_cat_nip_min_per_feed(),
		cat_cat_nip_max_per_feed + get_tuning_int_bonus("cat_cat_nip_max_per_feed")
	)

func get_skunk_spawn_weight() -> int:
	return get_trad_animal_spawn_weight_for_species("skunk")

func get_skunk_move_speed_px_per_second() -> float:
	return maxf(0.0, skunk_move_speed_px_per_second + get_tuning_float_bonus("skunk_move_speed_px_per_second"))

func get_skunk_eat_time_seconds() -> float:
	return maxf(0.0, skunk_eat_time_seconds + get_tuning_float_bonus("skunk_eat_time_seconds"))

func get_skunk_fudge_capacity() -> int:
	return maxi(0, skunk_fudge_capacity + get_tuning_int_bonus("skunk_fudge_capacity"))

func get_skunk_stink_glands_min_per_feed() -> int:
	return maxi(0, skunk_stink_glands_min_per_feed + get_tuning_int_bonus("skunk_stink_glands_min_per_feed"))

func get_skunk_stink_glands_max_per_feed() -> int:
	return maxi(
		get_skunk_stink_glands_min_per_feed(),
		skunk_stink_glands_max_per_feed + get_tuning_int_bonus("skunk_stink_glands_max_per_feed")
	)

func get_global_pathogen_multiplier() -> float:
	return maxf(0.0, global_pathogen_multiplier + get_tuning_float_bonus("global_pathogen_multiplier"))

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
	# the wallet. From there, the current auto mode decides whether the wallet
	# contents should be processed by sell/feed rules.
	#
	# Keeping this in GameState ensures the behavior applies uniformly to every
	# valid gain path: player pickup, minion pickup, dev grants, and future
	# scripted rewards.
	#
	# The re-entry guard prevents recursion when the follow-up sell/feed performs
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
	elif mode == AutoMode.FEED:
		feed_all_resource(resource_key)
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

func can_feed_resource(resource_key: String, amount: int = 1) -> bool:
	# Returns true if the requested resource amount can be fed right now.
	# This mirrors can_sell_resource so callers have a consistent API.
	# Feeding is blocked entirely when satiety is inactive (tier full or
	# all tiers complete), which gates manual feed, hold-feed, and auto-feed.
	if amount <= 0:
		return false
	if not satiety_active:
		return false
	if not resource_exists(resource_key):
		return false
	return get_resource_amount(resource_key) >= amount

func feed_resource(resource_key: String, amount: int = 1) -> bool:
	# Feeds the requested amount of a resource using its current effective feed value.
	# Returns true if the transaction succeeded, false if it was invalid.
	if not can_feed_resource(resource_key, amount):
		return false

	var total_feed_value: int = get_resource_feed_value(resource_key) * amount
	add_resource(resource_key, -amount)
	add_satiety_points(total_feed_value)
	return true

func feed_one_resource(resource_key: String) -> bool:
	# Convenience wrapper for manual hold-repeat, which should feed exactly
	# one unit per repeat tick rather than flushing the whole wallet.
	return feed_resource(resource_key, 1)

func feed_all_resource(resource_key: String) -> bool:
	# Bulk-feeds this resource for auto-feed mode, but only up to the amount
	# actually needed to fill the current satiety tier target. Anything beyond
	# that stays in the wallet so the player does not silently waste stock when
	# a tier is close to full. The last fed unit may still slightly overshoot
	# the target; add_satiety_points clamps that so the next tier starts at 0.
	var wallet_amount := get_resource_amount(resource_key)
	if wallet_amount <= 0:
		return false
	if not satiety_active:
		return false
	var feed_value := get_resource_feed_value(resource_key)
	if feed_value <= 0:
		return false
	var needed := get_satiety_target_points() - satiety_points
	if needed <= 0:
		return false
	# Ceil-divide: feed just enough units to reach (or minimally overshoot) the target.
	@warning_ignore("integer_division")
	var units_needed: int = (needed + feed_value - 1) / feed_value
	var amount := mini(wallet_amount, units_needed)
	return feed_resource(resource_key, amount)

func get_resource_auto_mode(resource_key: String) -> int:
	return int(_resource_auto_mode.get(resource_key, AutoMode.NONE))

func set_resource_auto_mode(resource_key: String, new_mode: int) -> void:
	# Sets the persistent auto mode for this resource and immediately syncs the
	# current wallet contents to that mode.
	#
	# Behavior:
	# - NONE: disable automation and leave wallet contents alone
	# - SELL: immediately bulk-sell whatever the cash wallet can currently accept
	# - FEED: immediately bulk-feed whatever is already in wallet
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
	elif mode == AutoMode.FEED:
		# Turning auto-feed on should immediately flush any resource already
		# sitting in the wallet, rather than waiting for the next positive gain.
		feed_all_resource(resource_key)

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
		_deselect_all_auto_feed()
		satiety_tier_state_changed.emit()

func _deselect_all_auto_feed() -> void:
	# Forces every resource currently in auto-feed mode back to NONE.
	# Called when satiety becomes inactive so queued feeds do not silently
	# accumulate while the bar is locked. Also records the affected keys in
	# _auto_feed_restore_on_next_tier so claim_satiety_tier_reward can
	# re-enable them once the next tier begins.
	_auto_feed_restore_on_next_tier.clear()
	for resource_key in _resource_auto_mode.keys():
		if get_resource_auto_mode(resource_key) == AutoMode.FEED:
			_auto_feed_restore_on_next_tier.append(String(resource_key))
			set_resource_auto_mode(resource_key, AutoMode.NONE)

func claim_satiety_tier_reward() -> bool:
	# Called when the player clicks the full satiety bar.
	# Grants the current tier's reward, resets satiety to zero, then either
	# advances to the next tier or marks all tiers complete.
	# Returns true if a reward was actually claimed.
	if satiety_active or satiety_all_complete:
		return false

	# --- Grant the reward ---
	var tier: Dictionary = SATIETY_TIERS[satiety_tier_index]
	var reward: Dictionary = tier["reward"]
	var reward_resource: String = String(reward["resource"])
	var reward_field: String = String(reward["field"])

	# Rewards are cumulative. We compute the running total across all
	# completed tiers (including this one) so that apply_resource_bonus_int,
	# which stores a single aggregated value, stays correct.
	var cumulative_bonus: int = 0
	for i in range(satiety_tier_index + 1):
		var r: Dictionary = SATIETY_TIERS[i]["reward"]
		if String(r["resource"]) == reward_resource and String(r["field"]) == reward_field:
			cumulative_bonus += int(r["amount"])
	apply_resource_bonus_int(reward_resource, reward_field, cumulative_bonus, ["satiety_tier"])

	# --- Reset and advance ---
	satiety_points = 0
	satiety_changed.emit(satiety_points, 0)
	satiety_tier_index += 1

	if satiety_tier_index >= SATIETY_TIERS.size():
		satiety_all_complete = true
		satiety_active = false
		# No further tiers will accept feeds, so drop any pending restores.
		_auto_feed_restore_on_next_tier.clear()
	else:
		satiety_active = true
		# Re-enable auto-feed for every resource that had it on when the
		# previous tier locked out, so the player doesn't have to re-toggle
		# between tiers. Must run after satiety_active = true so the feed
		# flush inside set_resource_auto_mode(FEED) isn't blocked by the gate.
		if not _auto_feed_restore_on_next_tier.is_empty():
			var to_restore: Array[String] = _auto_feed_restore_on_next_tier.duplicate()
			_auto_feed_restore_on_next_tier.clear()
			for resource_key in to_restore:
				set_resource_auto_mode(resource_key, AutoMode.FEED)

	satiety_tier_state_changed.emit()
	return true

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
	# satiety bar tooltip. Empty when all tiers are already complete.
	if satiety_tier_index >= SATIETY_TIERS.size():
		return ""
	var tier: Dictionary = SATIETY_TIERS[satiety_tier_index]
	return str(tier.get("reward_text", ""))

func get_satiety_progress_text() -> String:
	# Returns the bottom-line text for the satiety bar label.
	# Active: "x / y", tier full: "CLICK FOR REWARD", all done: "COMPLETE".
	if satiety_all_complete:
		return "COMPLETE"
	if not satiety_active:
		return "CLICK FOR REWARD"
	return "%d / %d" % [get_satiety_points(), get_satiety_target_points()]

func add_pathogen_points(delta: int) -> void:
	# Adds pathogen points and emits a signal if the value changed.
	# Like satiety, this is currently clamped only at 0 on the low end.
	if delta == 0:
		return
	var old := pathogen_points
	pathogen_points = clampi(
		pathogen_points + delta,
		0,
		get_pathogen_target_points()
	)
	if pathogen_points != old:
		if pathogen_points > old:
			_has_ever_gained_pathogen = true
		pathogen_changed.emit(pathogen_points, pathogen_points - old)

func get_pathogen_points() -> int:
	return pathogen_points

func get_pathogen_target_points() -> int:
	return maxi(1, pathogen_target_points)

func get_pathogen_progress_text() -> String:
	return "%d / %d" % [get_pathogen_points(), get_pathogen_target_points()]

func get_pathogen_tooltip_text() -> String:
	# Returns the authored tooltip copy for the current pathogen band. Empty
	# means the current pathogen amount does not fall into any authored band.
	var points := get_pathogen_points()
	for band_any in pathogen_tooltip_bands:
		if typeof(band_any) != TYPE_DICTIONARY:
			continue

		var band: Dictionary = band_any
		var min_points := maxi(0, int(band.get("min", 0)))
		var max_points := maxi(min_points, int(band.get("max", min_points)))
		if points < min_points or points > max_points:
			continue
		return String(band.get("text", "")).strip_edges()

	return ""

func _get_pathogen_band_index_for_points(points: int) -> int:
	# Resolves which authored pathogen band currently contains the supplied
	# amount. Returns -1 when no authored band matches.
	for i in range(pathogen_tooltip_bands.size()):
		var band_any = pathogen_tooltip_bands[i]
		if typeof(band_any) != TYPE_DICTIONARY:
			continue

		var band: Dictionary = band_any
		var min_points := maxi(0, int(band.get("min", 0)))
		var max_points := maxi(min_points, int(band.get("max", min_points)))
		if points >= min_points and points <= max_points:
			return i

	return -1

func get_debug_pathogen_grant_to_next_threshold_amount() -> int:
	# Returns how much pathogen the dev test button should add to jump to the
	# next pathogen threshold minimum. Once the player is already inside the
	# final band, the helper returns the exact remaining amount to the pathogen
	# cap instead.
	var current_points := get_pathogen_points()
	var pathogen_cap := get_pathogen_target_points()
	if current_points >= pathogen_cap:
		return 0

	if pathogen_tooltip_bands.is_empty():
		return maxi(0, pathogen_cap - current_points)

	if current_points <= 0:
		var first_band: Dictionary = pathogen_tooltip_bands[0]
		return maxi(0, int(first_band.get("min", 0)) - current_points)

	var current_band_index := _get_pathogen_band_index_for_points(current_points)
	if current_band_index < 0:
		return maxi(0, pathogen_cap - current_points)

	var next_band_index := current_band_index + 1
	if next_band_index >= pathogen_tooltip_bands.size():
		return maxi(0, pathogen_cap - current_points)

	var next_band: Dictionary = pathogen_tooltip_bands[next_band_index]
	var next_min := int(next_band.get("min", pathogen_cap))
	return maxi(0, next_min - current_points)

func has_ever_gained_pathogen() -> bool:
	# One-time UI unlock helper: stays true after the first positive pathogen
	# gain so the bar does not disappear if value handling changes later.
	return _has_ever_gained_pathogen or pathogen_points > 0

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

# Array where index = door_id and value = a per-door runtime state dictionary.
var _door_states: Array[Dictionary] = []

func _make_default_door_state() -> Dictionary:
	# Central factory for a clean per-door runtime state bundle.
	# This keeps knock progress, threshold waiting, production, and decay timers
	# in one consistent per-door shape.
	return {
		"knocks": 0,
		"is_waiting_for_production_start": false,
		"is_producing": false,
		"is_decay_active": false,
		"last_knock_time": 0.0,
		"decay_wait_remaining": 0.0,
		"decay_tick_remaining": 0.0,
		"production_remaining": 0.0,
	}

func ensure_door_count(count: int) -> void:
	# Grow the tracked per-door state array to at least `count` elements.
	if _door_states.size() < count:
		var to_add := count - _door_states.size()
		for i in to_add:
			_door_states.append(_make_default_door_state())

func get_door_count() -> int:
	# How many doors we currently track.
	return _door_states.size()

func get_knocks(door_id: int) -> int:
	# Safe access: if you ask for an out-of-range door, just say 0.
	if door_id >= 0 and door_id < _door_states.size():
		return int(_door_states[door_id].get("knocks", 0))
	return 0

func get_door_state(door_id: int) -> Dictionary:
	# Returns a duplicated snapshot of the tracked state for a door.
	# Callers can inspect it without accidentally mutating GameState internals.
	if door_id >= 0 and door_id < _door_states.size():
		return _door_states[door_id].duplicate(true)
	return _make_default_door_state()

func is_door_waiting_for_production_start(door_id: int) -> bool:
	if door_id >= 0 and door_id < _door_states.size():
		return bool(_door_states[door_id].get("is_waiting_for_production_start", false))
	return false

func is_door_producing(door_id: int) -> bool:
	if door_id >= 0 and door_id < _door_states.size():
		return bool(_door_states[door_id].get("is_producing", false))
	return false

func is_door_decay_active(door_id: int) -> bool:
	if door_id >= 0 and door_id < _door_states.size():
		return bool(_door_states[door_id].get("is_decay_active", false))
	return false

func is_feeding_area_fudge_cap_reached(active_fudge_count: int) -> bool:
	# True when the caller's live fudge count has hit the authored cap.
	# Callers own the counting because GameState has no view into scene-tree
	# fudge nodes; main.gd is the single source of truth for live fudges.
	var cap: int = get_feeding_area_fudge_cap()
	if cap < 0:
		return false
	return active_fudge_count >= cap

func can_door_accept_knocks(door_id: int, active_fudge_count: int) -> bool:
	# Central predicate: gates on production state AND the feeding-area fudge
	# cap. Used by both manual player knocks and the auto-knocker so they
	# share exactly one rule for when the door is open to input.
	if is_door_producing(door_id):
		return false
	if is_door_waiting_for_production_start(door_id):
		return false
	if is_feeding_area_fudge_cap_reached(active_fudge_count):
		return false
	return true

func reset_all_door_knocks() -> void:
	# Clears partial knock progress for every tracked door.
	# This is used when the effective knock threshold changes, so previously
	# accumulated progress under the old threshold cannot instantly dump a fudge
	# the moment an upgrade is applied.
	for i in range(_door_states.size()):
		_door_states[i]["knocks"] = 0
		_door_states[i]["is_waiting_for_production_start"] = false
		_door_states[i]["is_producing"] = false
		_door_states[i]["is_decay_active"] = false
		_door_states[i]["last_knock_time"] = 0.0
		_door_states[i]["decay_wait_remaining"] = 0.0
		_door_states[i]["decay_tick_remaining"] = 0.0
		_door_states[i]["production_remaining"] = 0.0

func knock(door_id: int, amount: int = 1, runtime_seconds: float = 0.0, active_fudge_count: int = 0) -> Dictionary:
	# Registers knock input against a door and returns a small result bundle that
	# tells Main what happened. Reaching full
	# no longer spawns immediately; instead we enter a short locked handoff state
	# and let Main start production once the fill tween has visibly completed.
	#
	# active_fudge_count is the caller's live count of fudges that count toward
	# FeedingAreaFudgeCap. It is used as a defensive second gate on top of the
	# can_door_accept_knocks() predicate so any caller that forgets to pre-check
	# still cannot overshoot the cap. Callers that pass the default 0 just skip
	# the cap check unless the cap is set to 0 (meaning "no fudge at all").
	var result := {
		"accepted": false,
		"threshold_reached": false,
	}

	if amount <= 0:
		return result

	# Make sure the array is big enough for this door id.
	ensure_door_count(door_id + 1)

	var door_state: Dictionary = _door_states[door_id]
	if bool(door_state.get("is_waiting_for_production_start", false)):
		return result
	if bool(door_state.get("is_producing", false)):
		return result
	if is_feeding_area_fudge_cap_reached(active_fudge_count):
		return result

	var new_knocks: int = int(door_state.get("knocks", 0)) + amount
	var knock_threshold: int = get_knocks_per_fudge()
	if new_knocks >= knock_threshold:
		new_knocks = knock_threshold
		door_state["is_waiting_for_production_start"] = true
		result["threshold_reached"] = true

	door_state["knocks"] = new_knocks
	door_state["is_decay_active"] = false
	door_state["last_knock_time"] = runtime_seconds
	door_state["decay_wait_remaining"] = get_knock_decay_delay_seconds()
	door_state["decay_tick_remaining"] = 0.0
	result["accepted"] = true
	return result

func begin_door_production(door_id: int) -> bool:
	# Transitions a door from the post-threshold waiting state into production.
	# Returns false if the door is no longer eligible, so delayed callers can
	# safely bail out after re-checking current state.
	if door_id < 0:
		return false

	ensure_door_count(door_id + 1)
	var door_state: Dictionary = _door_states[door_id]
	if not bool(door_state.get("is_waiting_for_production_start", false)):
		return false

	door_state["is_waiting_for_production_start"] = false
	door_state["is_producing"] = true
	door_state["is_decay_active"] = false
	door_state["decay_wait_remaining"] = 0.0
	door_state["decay_tick_remaining"] = 0.0
	door_state["production_remaining"] = get_fudge_production_time()
	return true

func advance_door_production(door_id: int, delta: float) -> bool:
	# Advances a door's active production timer using real elapsed game time.
	# Returns true once production has fully completed this frame.
	if delta <= 0.0:
		return false
	if door_id < 0:
		return false

	ensure_door_count(door_id + 1)
	var door_state: Dictionary = _door_states[door_id]
	if not bool(door_state.get("is_producing", false)):
		return false

	if get_fudge_production_time() <= 0.0:
		door_state["production_remaining"] = 0.0
		return true

	var remaining: float = float(door_state.get("production_remaining", 0.0))
	remaining = maxf(0.0, remaining - delta)
	door_state["production_remaining"] = remaining
	return remaining <= 0.0

func finish_door_production(door_id: int) -> int:
	# Completes a door's production cycle, resets the door to its idle knock state,
	# and returns how many fudge pieces should now be spawned.
	if door_id < 0:
		return 0

	ensure_door_count(door_id + 1)
	var door_state: Dictionary = _door_states[door_id]
	if not bool(door_state.get("is_producing", false)):
		return 0

	door_state["knocks"] = 0
	door_state["is_waiting_for_production_start"] = false
	door_state["is_producing"] = false
	door_state["is_decay_active"] = false
	door_state["last_knock_time"] = 0.0
	door_state["decay_wait_remaining"] = 0.0
	door_state["decay_tick_remaining"] = 0.0
	door_state["production_remaining"] = 0.0
	return get_fudge_per_trigger()

func advance_door_decay_wait(door_id: int, delta: float) -> bool:
	# Advances only the idle wait before decay may begin.
	# Once the wait reaches zero, the door is flagged as decay-active and its
	# 1-second decay tick timer is initialized. The actual knock removal is
	# handled separately by advance_door_decay().
	if delta <= 0.0:
		return false
	if door_id < 0:
		return false

	ensure_door_count(door_id + 1)
	var door_state: Dictionary = _door_states[door_id]

	if bool(door_state.get("is_producing", false)):
		return false
	if bool(door_state.get("is_waiting_for_production_start", false)):
		return false
	if int(door_state.get("knocks", 0)) <= 0:
		door_state["is_decay_active"] = false
		door_state["decay_wait_remaining"] = 0.0
		return false
	if bool(door_state.get("is_decay_active", false)):
		return true

	var remaining: float = float(door_state.get("decay_wait_remaining", 0.0))
	if remaining <= 0.0:
		remaining = get_knock_decay_delay_seconds()

	remaining = maxf(0.0, remaining - delta)
	door_state["decay_wait_remaining"] = remaining

	if remaining <= 0.0:
		door_state["is_decay_active"] = true
		door_state["decay_tick_remaining"] = 1.0
		return true

	return false

func advance_door_decay(door_id: int, delta: float) -> bool:
	# Advances active knock decay using real elapsed game time.
	# Returns true if the visible knock count changed this frame.
	if delta <= 0.0:
		return false
	if door_id < 0:
		return false

	ensure_door_count(door_id + 1)
	var door_state: Dictionary = _door_states[door_id]

	if bool(door_state.get("is_producing", false)):
		return false
	if bool(door_state.get("is_waiting_for_production_start", false)):
		return false
	if not bool(door_state.get("is_decay_active", false)):
		return false

	var knocks: int = int(door_state.get("knocks", 0))
	if knocks <= 0:
		door_state["knocks"] = 0
		door_state["is_decay_active"] = false
		door_state["decay_wait_remaining"] = 0.0
		door_state["decay_tick_remaining"] = 0.0
		return false

	var tick_remaining: float = float(door_state.get("decay_tick_remaining", 0.0))
	if tick_remaining <= 0.0:
		tick_remaining = 1.0

	tick_remaining -= delta
	var changed: bool = false

	while tick_remaining <= 0.0 and knocks > 0:
		knocks -= 1
		changed = true
		if knocks > 0:
			tick_remaining += 1.0
		else:
			tick_remaining = 0.0
			break

	door_state["knocks"] = knocks

	if knocks <= 0:
		door_state["knocks"] = 0
		door_state["is_decay_active"] = false
		door_state["last_knock_time"] = 0.0
		door_state["decay_wait_remaining"] = 0.0
		door_state["decay_tick_remaining"] = 0.0
	else:
		door_state["decay_tick_remaining"] = tick_remaining

	return changed
