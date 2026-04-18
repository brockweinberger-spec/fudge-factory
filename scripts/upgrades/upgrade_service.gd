extends RefCounted
class_name UpgradeService

# Runtime helper for upgrade-tree logic.
# Owns no save data itself; it reads player progress from GameState and static
# authored structure from UpgradeRegistry.
#
# This phase intentionally excludes:
# - effect dispatch
# - UI spawning/drawing
#
# It currently answers:
# - current rank / max rank
# - whether prereqs are satisfied
# - affordability against the current GameState wallet/resources
# - whether a node can currently be unlocked
# - unlock-attempt execution (without applying any effects yet)
# - visibility state using:
#   * self prerequisite-satisfied
#   * radius from first unlocked node
#   * adjacency to a prerequisite-satisfied neighboring node

const VIS_HIDDEN := "hidden"
const VIS_LOCKED := "visible_locked"
const VIS_READY := "visible_ready"
const VIS_UNLOCKED := "unlocked"

var _registry: UpgradeRegistry = null

func setup(in_registry: UpgradeRegistry) -> void:
	_registry = in_registry
	rebuild_effect_state()

func has_registry() -> bool:
	return _registry != null and not _registry.has_errors()

func get_max_unlocks(node_id: String) -> int:
	if not has_registry() or not _registry.has_node(node_id):
		return 1
	var node_def: Dictionary = _registry.get_node(node_id)
	return maxi(1, int(node_def.get("max_unlocks", 1)))

func get_rank(node_id: String) -> int:
	return GameState.get_upgrade_rank(node_id)

func is_unlocked(node_id: String) -> bool:
	return get_rank(node_id) > 0

func is_maxed(node_id: String) -> bool:
	return get_rank(node_id) >= get_max_unlocks(node_id)

func get_prereq_report(node_id: String) -> Dictionary:
	# Returns a structured breakdown of what is and is not satisfied for a node.
	# This is useful for future debug output and UI tooltips.
	# Optional prereqs are treated as a flat OR list:
	# if any optional prereqs exist, at least one must be unlocked.
	var report := {
		"is_valid_node": false,
		"required_missing": [],
		"optional_parent_ids": [],
		"optional_any_satisfied": false,
		"is_satisfied": false,
	}

	if not has_registry() or not _registry.has_node(node_id):
		return report

	report["is_valid_node"] = true

	var node_def: Dictionary = _registry.get_node(node_id)
	var prereqs: Array = node_def.get("prereqs", [])

	if prereqs.is_empty():
		report["is_satisfied"] = true
		return report

	var required_missing: Array[String] = []
	var optional_parent_ids: Array[String] = []
	var optional_any_satisfied: bool = false

	for edge_any in prereqs:
		if typeof(edge_any) != TYPE_DICTIONARY:
			continue

		var edge: Dictionary = edge_any
		var from_id := String(edge.get("from", "")).strip_edges()
		var mode := String(edge.get("mode", "")).strip_edges().to_lower()

		if from_id == "":
			continue

		if mode == "required":
			if not GameState.is_upgrade_unlocked(from_id):
				required_missing.append(from_id)
		elif mode == "optional":
			optional_parent_ids.append(from_id)
			if GameState.is_upgrade_unlocked(from_id):
				optional_any_satisfied = true

	required_missing.sort()
	optional_parent_ids.sort()

	report["required_missing"] = required_missing
	report["optional_parent_ids"] = optional_parent_ids
	report["optional_any_satisfied"] = optional_any_satisfied
	report["is_satisfied"] = required_missing.is_empty() and (optional_parent_ids.is_empty() or optional_any_satisfied)
	return report

func are_prereqs_met(node_id: String) -> bool:
	var report: Dictionary = get_prereq_report(node_id)
	return bool(report.get("is_satisfied", false))

func is_prereq_ready(node_id: String) -> bool:
	# "Ready" here means:
	# - node exists
	# - node is not already maxed out
	# - node's prerequisite rules are satisfied
	if not has_registry() or not _registry.has_node(node_id):
		return false
	if is_maxed(node_id):
		return false
	return are_prereqs_met(node_id)

func get_prereq_ready_node_ids() -> Array[String]:
	var out: Array[String] = []
	if not has_registry():
		return out

	for node_id in _registry.get_all_node_ids():
		if is_prereq_ready(node_id):
			out.append(node_id)

	out.sort()
	return out
	
func get_node_costs(node_id: String) -> Dictionary:
	if not has_registry() or not _registry.has_node(node_id):
		return {}
	var node_def: Dictionary = _registry.get_node(node_id)
	return Dictionary(node_def.get("costs", {}))

func get_affordability_report(node_id: String) -> Dictionary:
	# Returns a structured cost report for the node.
	# We keep this separate from prereq logic so future UI can explain
	# "you meet prereqs, but you still cannot afford it" cleanly.
	var report := {
		"is_valid_node": false,
		"costs": {},
		"missing": [],
		"unknown_cost_keys": [],
		"is_affordable": false,
	}

	if not has_registry() or not _registry.has_node(node_id):
		return report

	report["is_valid_node"] = true
	var costs: Dictionary = get_node_costs(node_id)
	report["costs"] = costs.duplicate(true)

	var missing: Array[Dictionary] = []
	var unknown_cost_keys: Array[String] = []
	var cost_keys: Array[String] = []
	for key_any in costs.keys():
		cost_keys.append(String(key_any).strip_edges())
	cost_keys.sort()

	for cost_key in cost_keys:
		if cost_key == "":
			continue

		var required: int = int(costs.get(cost_key, 0))
		if required <= 0:
			continue

		if not _is_known_cost_key(cost_key):
			unknown_cost_keys.append(cost_key)
			continue

		var owned: int = _get_owned_amount_for_cost_key(cost_key)
		if owned < required:
			missing.append({
				"key": cost_key,
				"required": required,
				"owned": owned,
				"missing": required - owned,
			})

	report["missing"] = missing
	report["unknown_cost_keys"] = unknown_cost_keys
	report["is_affordable"] = missing.is_empty() and unknown_cost_keys.is_empty()
	return report

func is_affordable(node_id: String) -> bool:
	var report: Dictionary = get_affordability_report(node_id)
	return bool(report.get("is_affordable", false))

func get_unlock_report(node_id: String) -> Dictionary:
	# Centralized "may I unlock this right now?" report.
	# This keeps UI, debug tools, and future click handlers all reading the same
	# truth instead of recomputing conditions in multiple places.
	var prereq_report: Dictionary = get_prereq_report(node_id)
	var affordability_report: Dictionary = get_affordability_report(node_id)
	var max_unlocks: int = get_max_unlocks(node_id)
	var current_rank: int = get_rank(node_id)
	var maxed: bool = false
	if bool(prereq_report.get("is_valid_node", false)):
		maxed = current_rank >= max_unlocks

	return {
		"is_valid_node": bool(prereq_report.get("is_valid_node", false)),
		"current_rank": current_rank,
		"max_unlocks": max_unlocks,
		"is_maxed": maxed,
		"prereqs_met": bool(prereq_report.get("is_satisfied", false)),
		"is_affordable": bool(affordability_report.get("is_affordable", false)),
		"can_unlock": bool(prereq_report.get("is_valid_node", false)) and (not maxed) and bool(prereq_report.get("is_satisfied", false)) and bool(affordability_report.get("is_affordable", false)),
		"prereq_report": prereq_report,
		"affordability_report": affordability_report,
	}

func can_unlock(node_id: String) -> bool:
	var report: Dictionary = get_unlock_report(node_id)
	return bool(report.get("can_unlock", false))

func get_unlockable_node_ids() -> Array[String]:
	var out: Array[String] = []
	if not has_registry():
		return out

	for node_id in _registry.get_all_node_ids():
		if can_unlock(node_id):
			out.append(node_id)

	out.sort()
	return out

func unlock(node_id: String) -> Dictionary:
	# Attempts to buy exactly one rank of the node.
	# On success this:
	# - spends the node's costs atomically
	# - increments the node's rank by one
	# - rebuilds persistent upgrade-derived effect state immediately
	var unlock_report: Dictionary = get_unlock_report(node_id)
	var result := {
		"success": false,
		"reason": _get_unlock_failure_reason(unlock_report),
		"new_rank": get_rank(node_id),
		"unlock_report": unlock_report,
	}

	if not bool(unlock_report.get("can_unlock", false)):
		return result

	var costs: Dictionary = get_node_costs(node_id)
	if not GameState.spend_costs(costs):
		result["reason"] = "spend_failed"
		return result

	GameState.add_upgrade_rank(node_id, 1)
	rebuild_effect_state()
	result["success"] = true
	result["reason"] = "ok"
	result["new_rank"] = get_rank(node_id)
	result["unlock_report"] = get_unlock_report(node_id)
	return result

func rebuild_effect_state() -> Dictionary:
	# Rebuilds all persistent upgrade-derived effects from current unlocked ranks.
	# This intentionally supports only the initial agreed batch of effect types:
	# - set_flag
	# - add_tuning_int
	# - add_tuning_float
	# - add_resource_bonus_int
	#
	# Per-rank semantics:
	# additive effects are applied once per current rank. A node at rank 3 with
	# amount 2 contributes 6 total.
	var summary := {
		"flags": {},
		"tuning_int": {},
		"tuning_float": {},
		"resource_bonus_int": {},
		"unknown_effect_types": [],
		"invalid_resource_bonus_targets": [],
	}
	
	# Some effective gameplay values have stateful consequences outside the
	# upgrade system. We snapshot them before clearing/reapplying so we can
	# perform any needed follow-up once the new totals are known.
	var old_knocks_per_fudge: int = GameState.get_knocks_per_fudge()

	GameState.clear_upgrade_effect_state()

	if not has_registry():
		return summary

	var flag_sources: Dictionary = {}
	var tuning_int_totals: Dictionary = {}
	var tuning_int_sources: Dictionary = {}
	var tuning_float_totals: Dictionary = {}
	var tuning_float_sources: Dictionary = {}
	var resource_bonus_totals: Dictionary = {}
	var resource_bonus_sources: Dictionary = {}
	var unknown_effect_types: Array[String] = []
	var invalid_resource_bonus_targets: Array[String] = []

	for node_id in _registry.get_all_node_ids():
		var rank: int = get_rank(node_id)
		if rank <= 0:
			continue

		var node_def: Dictionary = _registry.get_node(node_id)
		var effects: Array = node_def.get("effects", [])

		for effect_any in effects:
			if typeof(effect_any) != TYPE_DICTIONARY:
				continue

			var effect: Dictionary = effect_any
			var effect_type := String(effect.get("type", "")).strip_edges().to_lower()

			match effect_type:
				"set_flag":
					var flag_name := String(effect.get("flag", "")).strip_edges()
					if flag_name == "":
						continue
					var flag_entries: Array = []
					if flag_sources.has(flag_name):
						flag_entries = flag_sources[flag_name]
					flag_entries.append({
						"upgrade_id": node_id,
						"rank": rank,
					})
					flag_sources[flag_name] = flag_entries

				"add_tuning_int":
					var tuning_int_key := String(effect.get("key", "")).strip_edges()
					var amount_int: int = int(effect.get("amount", 0))
					if tuning_int_key == "" or amount_int == 0:
						continue
					var applied_int: int = amount_int * rank
					tuning_int_totals[tuning_int_key] = int(tuning_int_totals.get(tuning_int_key, 0)) + applied_int
					var tuning_int_entries: Array = []
					if tuning_int_sources.has(tuning_int_key):
						tuning_int_entries = tuning_int_sources[tuning_int_key]
					tuning_int_entries.append({
						"upgrade_id": node_id,
						"rank": rank,
						"amount_per_rank": amount_int,
						"applied_amount": applied_int,
					})
					tuning_int_sources[tuning_int_key] = tuning_int_entries

				"add_tuning_float":
					var tuning_float_key := String(effect.get("key", "")).strip_edges()
					var amount_float: float = float(effect.get("amount", 0.0))
					if tuning_float_key == "" or is_zero_approx(amount_float):
						continue
					var applied_float: float = amount_float * float(rank)
					tuning_float_totals[tuning_float_key] = float(tuning_float_totals.get(tuning_float_key, 0.0)) + applied_float
					var tuning_float_entries: Array = []
					if tuning_float_sources.has(tuning_float_key):
						tuning_float_entries = tuning_float_sources[tuning_float_key]
					tuning_float_entries.append({
						"upgrade_id": node_id,
						"rank": rank,
						"amount_per_rank": amount_float,
						"applied_amount": applied_float,
					})
					tuning_float_sources[tuning_float_key] = tuning_float_entries

				"add_resource_bonus_int":
					var resource_id := String(effect.get("resource_id", "")).strip_edges()
					var field := String(effect.get("field", "")).strip_edges()
					var amount_resource: int = int(effect.get("amount", 0))
					if resource_id == "" or field == "" or amount_resource == 0:
						continue
					var resource_bonus_key := _make_resource_field_key(resource_id, field)
					var applied_resource_amount: int = amount_resource * rank
					resource_bonus_totals[resource_bonus_key] = int(resource_bonus_totals.get(resource_bonus_key, 0)) + applied_resource_amount
					var resource_bonus_entries: Array = []
					if resource_bonus_sources.has(resource_bonus_key):
						resource_bonus_entries = resource_bonus_sources[resource_bonus_key]
					resource_bonus_entries.append({
						"upgrade_id": node_id,
						"rank": rank,
						"resource_id": resource_id,
						"field": field,
						"amount_per_rank": amount_resource,
						"applied_amount": applied_resource_amount,
					})
					resource_bonus_sources[resource_bonus_key] = resource_bonus_entries

				_:
					if effect_type != "" and not unknown_effect_types.has(effect_type):
						unknown_effect_types.append(effect_type)

	var flag_names: Array[String] = []
	for flag_any in flag_sources.keys():
		flag_names.append(String(flag_any))
	flag_names.sort()
	for flag_name in flag_names:
		var flag_entries: Array = []
		if flag_sources.has(flag_name):
			flag_entries = flag_sources[flag_name]
		GameState.set_upgrade_flag(flag_name, true, flag_entries)

	var tuning_int_keys: Array[String] = []
	for key_any in tuning_int_totals.keys():
		tuning_int_keys.append(String(key_any))
	tuning_int_keys.sort()
	for tuning_key in tuning_int_keys:
		GameState.set_tuning_int_bonus(
			tuning_key,
			int(tuning_int_totals.get(tuning_key, 0)),
			tuning_int_sources.get(tuning_key, [])
		)

	var tuning_float_keys: Array[String] = []
	for key_any in tuning_float_totals.keys():
		tuning_float_keys.append(String(key_any))
	tuning_float_keys.sort()
	for tuning_key in tuning_float_keys:
		GameState.set_tuning_float_bonus(
			tuning_key,
			float(tuning_float_totals.get(tuning_key, 0.0)),
			tuning_float_sources.get(tuning_key, [])
		)

	var resource_bonus_keys: Array[String] = []
	for key_any in resource_bonus_totals.keys():
		resource_bonus_keys.append(String(key_any))
	resource_bonus_keys.sort()
	for resource_bonus_key in resource_bonus_keys:
		var split := resource_bonus_key.split("|")
		if split.size() != 2:
			continue
		var resource_id := split[0]
		var field := split[1]
		var applied_ok: bool = GameState.apply_resource_bonus_int(
			resource_id,
			field,
			int(resource_bonus_totals.get(resource_bonus_key, 0)),
			resource_bonus_sources.get(resource_bonus_key, [])
		)
		if not applied_ok:
			invalid_resource_bonus_targets.append(resource_bonus_key)

	summary["flags"] = _sorted_dictionary_copy(flag_sources)
	summary["tuning_int"] = _sorted_dictionary_copy(tuning_int_totals)
	summary["tuning_float"] = _sorted_dictionary_copy(tuning_float_totals)
	summary["resource_bonus_int"] = _sorted_dictionary_copy(resource_bonus_totals)
	unknown_effect_types.sort()
	invalid_resource_bonus_targets.sort()
	summary["unknown_effect_types"] = unknown_effect_types
	summary["invalid_resource_bonus_targets"] = invalid_resource_bonus_targets
	
	# If the effective knock threshold changed, wipe all partial knock progress.
	# This prevents a threshold reduction from accidentally producing an immediate
	# free fudge from progress that was accumulated under the old threshold.
	var new_knocks_per_fudge: int = GameState.get_knocks_per_fudge()
	if new_knocks_per_fudge != old_knocks_per_fudge:
		GameState.reset_all_door_knocks()
	
	return summary

func get_effect_sources_for_resource_field(resource_id: String, field: String) -> Array:
	var out: Array = GameState.get_resource_bonus_sources(resource_id, field)
	return out

func get_effect_sources_for_tuning_int(key: String) -> Array:
	var out: Array = GameState.get_tuning_int_sources(key)
	return out

func get_effect_sources_for_tuning_float(key: String) -> Array:
	var out: Array = GameState.get_tuning_float_sources(key)
	return out

func get_effect_sources_for_flag(flag_name: String) -> Array:
	var out: Array = GameState.get_upgrade_flag_sources(flag_name)
	return out

func get_current_visibility_radius() -> int:
	# Radius grows from the first unlocked node in the save to the farthest
	# currently unlocked node, using Chebyshev distance.
	var first_id: String = GameState.get_first_unlocked_upgrade_id()
	if first_id == "":
		return -1
	if not has_registry() or not _registry.has_node(first_id):
		return -1
	if not GameState.is_upgrade_unlocked(first_id):
		return -1

	var origin := _registry.get_grid_pos(first_id)
	var max_dist: int = 0

	for node_id in _registry.get_all_node_ids():
		if not GameState.is_upgrade_unlocked(node_id):
			continue
		var pos := _registry.get_grid_pos(node_id)
		max_dist = maxi(max_dist, _chebyshev_distance(origin, pos))

	return max_dist

func is_visible(node_id: String) -> bool:
	if not has_registry() or not _registry.has_node(node_id):
		return false

	if is_unlocked(node_id):
		return true

	if is_prereq_ready(node_id):
		return true

	if _is_visible_by_radius(node_id):
		return true

	if _is_visible_by_adjacent_ready_neighbor(node_id):
		return true

	return false

func get_visible_node_ids() -> Array[String]:
	var out: Array[String] = []
	if not has_registry():
		return out

	for node_id in _registry.get_all_node_ids():
		if is_visible(node_id):
			out.append(node_id)

	out.sort()
	return out

func get_visual_state(node_id: String) -> String:
	if not is_visible(node_id):
		return VIS_HIDDEN
	if is_unlocked(node_id):
		return VIS_UNLOCKED
	if is_prereq_ready(node_id):
		return VIS_READY
	return VIS_LOCKED

func _is_visible_by_radius(node_id: String) -> bool:
	var radius := get_current_visibility_radius()
	if radius < 0:
		return false

	var first_id: String = GameState.get_first_unlocked_upgrade_id()
	if first_id == "":
		return false
	if not _registry.has_node(first_id):
		return false

	var origin := _registry.get_grid_pos(first_id)
	var pos := _registry.get_grid_pos(node_id)
	return _chebyshev_distance(origin, pos) <= radius

func _is_visible_by_adjacent_ready_neighbor(node_id: String) -> bool:
	# Direct graph adjacency only, in either direction.
	for neighbor_id in _registry.get_neighbors(node_id):
		if are_prereqs_met(neighbor_id):
			return true
	return false

func _is_known_cost_key(cost_key: String) -> bool:
	if cost_key == "cash_cents":
		return true
	return GameState.resource_exists(cost_key)

func _get_owned_amount_for_cost_key(cost_key: String) -> int:
	if cost_key == "cash_cents":
		return GameState.get_money_cents()
	if GameState.resource_exists(cost_key):
		return GameState.get_resource_amount(cost_key)
	return 0

func _get_unlock_failure_reason(unlock_report: Dictionary) -> String:
	if not bool(unlock_report.get("is_valid_node", false)):
		return "invalid_node"
	if bool(unlock_report.get("is_maxed", false)):
		return "maxed"
	if not bool(unlock_report.get("prereqs_met", false)):
		return "prereqs_not_met"
	if not bool(unlock_report.get("is_affordable", false)):
		return "not_affordable"
	return "unknown"

func _make_resource_field_key(resource_id: String, field: String) -> String:
	return "%s|%s" % [resource_id, field]

func _sorted_dictionary_copy(source: Dictionary) -> Dictionary:
	var out := {}
	var keys: Array[String] = []
	for key_any in source.keys():
		keys.append(String(key_any))
	keys.sort()
	for key in keys:
		out[key] = source.get(key)
	return out

func _chebyshev_distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))
