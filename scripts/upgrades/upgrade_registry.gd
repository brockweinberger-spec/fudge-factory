extends RefCounted
class_name UpgradeRegistry

# Parsed/indexed upgrade tree data + validation helpers.
# This registry owns only static/authored tree data. It does NOT own runtime
# unlock state, affordability, or effect application.

const VALID_EFFECT_TYPES: Array[String] = [
	"set_flag",
	"add_tuning_int",
	"add_tuning_float",
	"add_resource_bonus_int",
]

const VALID_RESOURCE_BONUS_INT_FIELDS: Array[String] = [
	"sell_value_cents",
	"feed_value",
	"wallet_capacity",
]

var nodes_by_id: Dictionary = {}
var grid_pos_by_id: Dictionary = {}
var parents_by_id: Dictionary = {}
var children_by_id: Dictionary = {}
var neighbors_by_id: Dictionary = {}
var node_id_by_grid_key: Dictionary = {}

var validation_errors: Array[String] = []
var validation_warnings: Array[String] = []

func rebuild_from_defs(node_defs: Array) -> bool:
	# Clears prior data, ingests authored node defs, derives graph maps,
	# and validates the resulting structure.
	_clear_all()

	_ingest_node_defs(node_defs)
	_derive_relationship_maps()
	_validate_effects()
	_validate_no_cycles()

	return validation_errors.is_empty()

func has_errors() -> bool:
	return not validation_errors.is_empty()

func get_validation_errors() -> Array[String]:
	return validation_errors.duplicate()

func get_validation_warnings() -> Array[String]:
	return validation_warnings.duplicate()

func get_all_node_ids() -> Array[String]:
	var out: Array[String] = []
	for id_any in nodes_by_id.keys():
		out.append(String(id_any))
	out.sort()
	return out

func has_node(node_id: String) -> bool:
	return nodes_by_id.has(node_id)

func get_node(node_id: String) -> Dictionary:
	return Dictionary(nodes_by_id.get(node_id, {}))

func get_grid_pos(node_id: String) -> Vector2i:
	return grid_pos_by_id.get(node_id, Vector2i(-1, -1)) as Vector2i

func get_parents(node_id: String) -> Array[String]:
	return _duplicate_string_array(parents_by_id.get(node_id, []))

func get_children(node_id: String) -> Array[String]:
	return _duplicate_string_array(children_by_id.get(node_id, []))

func get_neighbors(node_id: String) -> Array[String]:
	return _duplicate_string_array(neighbors_by_id.get(node_id, []))

func parse_grid_coord(grid_text: String) -> Vector2i:
	# Parses authored coords like "22-J" into internal 1-based numeric coords.
	# Returns (-1, -1) on failure.
	var text := String(grid_text).strip_edges().to_upper()
	var parts := text.split("-", false)
	if parts.size() != 2:
		return Vector2i(-1, -1)

	var x_text := String(parts[0]).strip_edges()
	var y_text := String(parts[1]).strip_edges()

	if not x_text.is_valid_int():
		return Vector2i(-1, -1)
	if y_text.length() != 1:
		return Vector2i(-1, -1)

	var x_val := int(x_text)
	var y_val := _grid_letter_to_index(y_text)

	if x_val < 1 or x_val > UpgradeDefs.GRID_WIDTH:
		return Vector2i(-1, -1)
	if y_val < 1 or y_val > UpgradeDefs.GRID_HEIGHT:
		return Vector2i(-1, -1)

	return Vector2i(x_val, y_val)

func grid_pos_to_key(grid_pos: Vector2i) -> String:
	return "%d:%d" % [grid_pos.x, grid_pos.y]

func grid_index_to_letter(y_index: int) -> String:
	if y_index < 1 or y_index > UpgradeDefs.GRID_HEIGHT:
		return ""
	return char("A".unicode_at(0) + y_index - 1)

func _clear_all() -> void:
	nodes_by_id.clear()
	grid_pos_by_id.clear()
	parents_by_id.clear()
	children_by_id.clear()
	neighbors_by_id.clear()
	node_id_by_grid_key.clear()
	validation_errors.clear()
	validation_warnings.clear()

func _ingest_node_defs(node_defs: Array) -> void:
	for i in range(node_defs.size()):
		var raw_any = node_defs[i]
		var node_index: int = i + 1

		if typeof(raw_any) != TYPE_DICTIONARY:
			_add_error("Upgrade node entry #%d is not a Dictionary." % node_index)
			continue

		var raw: Dictionary = raw_any
		var node_id := String(raw.get("id", "")).strip_edges()

		if node_id == "":
			_add_error("Upgrade node entry #%d is missing a valid non-empty id." % node_index)
			continue

		if nodes_by_id.has(node_id):
			_add_error("Duplicate upgrade node id found: '%s'." % node_id)
			continue

		var normalized := _normalize_node_def(raw)
		nodes_by_id[node_id] = normalized

		parents_by_id[node_id] = []
		children_by_id[node_id] = []
		neighbors_by_id[node_id] = []

		var grid_text := String(normalized.get("grid", ""))
		var grid_pos := parse_grid_coord(grid_text)
		if grid_pos == Vector2i(-1, -1):
			_add_error("Upgrade node '%s' has invalid grid coord '%s'." % [node_id, grid_text])
		else:
			grid_pos_by_id[node_id] = grid_pos
			var grid_key := grid_pos_to_key(grid_pos)
			if node_id_by_grid_key.has(grid_key):
				var other_id := String(node_id_by_grid_key[grid_key])
				_add_error("Upgrade nodes '%s' and '%s' occupy the same grid coord '%s'." % [other_id, node_id, grid_text])
			else:
				node_id_by_grid_key[grid_key] = node_id

		_validate_basic_node_fields(raw, normalized)

func _normalize_node_def(raw: Dictionary) -> Dictionary:
	var ui_raw: Dictionary = {}
	if typeof(raw.get("ui", {})) == TYPE_DICTIONARY:
		ui_raw = raw.get("ui", {})

	var normalized_ui := {
		"color_locked": ui_raw.get("color_locked", null),
		"color_ready": ui_raw.get("color_ready", null),
		"color_unlocked": ui_raw.get("color_unlocked", null),
	}

	var normalized := {
		"id": String(raw.get("id", "")).strip_edges(),
		"title": String(raw.get("title", "")).strip_edges(),
		"desc": String(raw.get("desc", "")).strip_edges(),
		"grid": String(raw.get("grid", "")).strip_edges().to_upper(),
		"max_unlocks": int(raw.get("max_unlocks", 1)),
		"costs": _safe_duplicate_dictionary(raw.get("costs", {})),
		"prereqs": _safe_duplicate_array(raw.get("prereqs", [])),
		"effects": _safe_duplicate_array(raw.get("effects", [])),
		"ui": normalized_ui,
	}

	return normalized

func _validate_basic_node_fields(raw_node_def: Dictionary, node_def: Dictionary) -> void:
	var node_id := String(node_def.get("id", ""))
	var title := String(node_def.get("title", ""))
	var desc := String(node_def.get("desc", ""))
	var max_unlocks := int(node_def.get("max_unlocks", 1))
	var prereqs_any = node_def.get("prereqs", [])

	if raw_node_def.has("costs") and typeof(raw_node_def.get("costs")) != TYPE_DICTIONARY:
		_add_error("Upgrade node '%s' has a non-dictionary costs field." % node_id)
	if raw_node_def.has("prereqs") and typeof(raw_node_def.get("prereqs")) != TYPE_ARRAY:
		_add_error("Upgrade node '%s' has a non-array prereqs field." % node_id)
	if raw_node_def.has("effects") and typeof(raw_node_def.get("effects")) != TYPE_ARRAY:
		_add_error("Upgrade node '%s' has a non-array effects field." % node_id)
	if raw_node_def.has("ui") and typeof(raw_node_def.get("ui")) != TYPE_DICTIONARY:
		_add_error("Upgrade node '%s' has a non-dictionary ui field." % node_id)

	if title == "":
		_add_warning("Upgrade node '%s' has no title." % node_id)
	if desc == "":
		_add_warning("Upgrade node '%s' has no desc." % node_id)
	if max_unlocks < 1:
		_add_error("Upgrade node '%s' has invalid max_unlocks %d. Minimum is 1." % [node_id, max_unlocks])

	if typeof(prereqs_any) != TYPE_ARRAY:
		_add_error("Upgrade node '%s' has a non-array prereqs field." % node_id)
		return

	var prereqs: Array = prereqs_any
	for edge_index in range(prereqs.size()):
		var edge_any = prereqs[edge_index]
		if typeof(edge_any) != TYPE_DICTIONARY:
			_add_error("Upgrade node '%s' has a prereq entry at index %d that is not a Dictionary." % [node_id, edge_index])
			continue

		var edge: Dictionary = edge_any
		var from_id := String(edge.get("from", "")).strip_edges()
		var mode := String(edge.get("mode", "")).strip_edges().to_lower()

		if from_id == "":
			_add_error("Upgrade node '%s' has a prereq entry at index %d with no valid 'from' id." % [node_id, edge_index])
			continue

		if from_id == node_id:
			_add_error("Upgrade node '%s' cannot list itself as a prereq." % node_id)

		if not _is_valid_prereq_mode(mode):
			_add_error("Upgrade node '%s' has prereq from '%s' with invalid mode '%s'." % [node_id, from_id, mode])
			continue

	var ui_def: Dictionary = node_def.get("ui", {})
	_validate_optional_color_override(node_id, "color_locked", ui_def.get("color_locked", null))
	_validate_optional_color_override(node_id, "color_ready", ui_def.get("color_ready", null))
	_validate_optional_color_override(node_id, "color_unlocked", ui_def.get("color_unlocked", null))

func _derive_relationship_maps() -> void:
	for node_id_any in nodes_by_id.keys():
		var child_id := String(node_id_any)
		var node_def: Dictionary = nodes_by_id[child_id]
		var prereqs: Array = node_def.get("prereqs", [])

		for edge_any in prereqs:
			if typeof(edge_any) != TYPE_DICTIONARY:
				continue

			var edge: Dictionary = edge_any
			var parent_id := String(edge.get("from", "")).strip_edges()
			if parent_id == "":
				continue

			if not nodes_by_id.has(parent_id):
				_add_error("Upgrade node '%s' references missing prereq node '%s'." % [child_id, parent_id])
				continue

			_append_unique_string(parents_by_id[child_id], parent_id)
			_append_unique_string(children_by_id[parent_id], child_id)
			_append_unique_string(neighbors_by_id[child_id], parent_id)
			_append_unique_string(neighbors_by_id[parent_id], child_id)

func _validate_effects() -> void:
	for node_id_any in nodes_by_id.keys():
		var node_id := String(node_id_any)
		var node_def: Dictionary = nodes_by_id[node_id]
		var effects: Array = node_def.get("effects", [])
		for effect_index in range(effects.size()):
			var effect_any = effects[effect_index]
			if typeof(effect_any) != TYPE_DICTIONARY:
				_add_error("Upgrade node '%s' has an effect entry at index %d that is not a Dictionary." % [node_id, effect_index])
				continue

			var effect: Dictionary = effect_any
			var effect_type := String(effect.get("type", "")).strip_edges().to_lower()
			if effect_type == "":
				_add_error("Upgrade node '%s' has an effect entry at index %d with no valid 'type'." % [node_id, effect_index])
				continue

			if not VALID_EFFECT_TYPES.has(effect_type):
				_add_error(
					"Upgrade node '%s' has effect type '%s' at index %d, but that type is not supported by the current dispatcher."
					% [node_id, effect_type, effect_index]
				)
				continue

			match effect_type:
				"set_flag":
					var flag_name := String(effect.get("flag", "")).strip_edges()
					if flag_name == "":
						_add_error("Upgrade node '%s' has set_flag effect at index %d missing a non-empty 'flag'." % [node_id, effect_index])

				"add_tuning_int":
					var int_key := String(effect.get("key", "")).strip_edges()
					if int_key == "":
						_add_error("Upgrade node '%s' has add_tuning_int effect at index %d missing a non-empty 'key'." % [node_id, effect_index])
					elif not GameState.is_supported_upgrade_tuning_int_key(int_key):
						_add_error(
							"Upgrade node '%s' has add_tuning_int effect at index %d targeting unsupported key '%s'."
							% [node_id, effect_index, int_key]
						)

					if not effect.has("amount") or typeof(effect.get("amount")) != TYPE_INT:
						_add_error("Upgrade node '%s' has add_tuning_int effect at index %d with non-integer 'amount'." % [node_id, effect_index])

				"add_tuning_float":
					var float_key := String(effect.get("key", "")).strip_edges()
					if float_key == "":
						_add_error("Upgrade node '%s' has add_tuning_float effect at index %d missing a non-empty 'key'." % [node_id, effect_index])
					elif not GameState.is_supported_upgrade_tuning_float_key(float_key):
						_add_error(
							"Upgrade node '%s' has add_tuning_float effect at index %d targeting unsupported key '%s'."
							% [node_id, effect_index, float_key]
						)

					if not effect.has("amount"):
						_add_error("Upgrade node '%s' has add_tuning_float effect at index %d missing 'amount'." % [node_id, effect_index])
					else:
						var amount_type := typeof(effect.get("amount"))
						if amount_type != TYPE_FLOAT and amount_type != TYPE_INT:
							_add_error("Upgrade node '%s' has add_tuning_float effect at index %d with non-numeric 'amount'." % [node_id, effect_index])

				"add_resource_bonus_int":
					var resource_id := String(effect.get("resource_id", "")).strip_edges()
					var field := String(effect.get("field", "")).strip_edges()

					if resource_id == "":
						_add_error("Upgrade node '%s' has add_resource_bonus_int effect at index %d missing a non-empty 'resource_id'." % [node_id, effect_index])
					elif not GameState.resource_exists(resource_id):
						_add_error(
							"Upgrade node '%s' has add_resource_bonus_int effect at index %d targeting unknown resource '%s'."
							% [node_id, effect_index, resource_id]
						)

					if field == "":
						_add_error("Upgrade node '%s' has add_resource_bonus_int effect at index %d missing a non-empty 'field'." % [node_id, effect_index])
					elif not VALID_RESOURCE_BONUS_INT_FIELDS.has(field):
						_add_error(
							"Upgrade node '%s' has add_resource_bonus_int effect at index %d targeting unsupported field '%s'."
							% [node_id, effect_index, field]
						)

					if not effect.has("amount") or typeof(effect.get("amount")) != TYPE_INT:
						_add_error("Upgrade node '%s' has add_resource_bonus_int effect at index %d with non-integer 'amount'." % [node_id, effect_index])

func _validate_no_cycles() -> void:
	var visit_state: Dictionary = {}
	var path_stack: Array[String] = []

	for node_id_any in nodes_by_id.keys():
		var node_id := String(node_id_any)
		visit_state[node_id] = 0

	for node_id in get_all_node_ids():
		if int(visit_state.get(node_id, 0)) == 0:
			_dfs_cycle_check(node_id, visit_state, path_stack)

func _dfs_cycle_check(node_id: String, visit_state: Dictionary, path_stack: Array[String]) -> void:
	visit_state[node_id] = 1
	path_stack.append(node_id)

	for child_id in get_children(node_id):
		var child_state := int(visit_state.get(child_id, 0))

		if child_state == 0:
			_dfs_cycle_check(child_id, visit_state, path_stack)
		elif child_state == 1:
			var cycle_start := path_stack.find(child_id)
			var cycle_slice: Array[String] = []
			if cycle_start >= 0:
				for i in range(cycle_start, path_stack.size()):
					cycle_slice.append(path_stack[i])
			cycle_slice.append(child_id)
			_add_error("Upgrade graph contains a cycle: %s" % " -> ".join(cycle_slice))

	path_stack.pop_back()
	visit_state[node_id] = 2

func _grid_letter_to_index(letter_text: String) -> int:
	var letter := String(letter_text).strip_edges().to_upper()
	if letter.length() != 1:
		return -1

	var code := letter.unicode_at(0)
	var a_code := "A".unicode_at(0)
	var z_code := "Z".unicode_at(0)

	if code < a_code or code > z_code:
		return -1

	return code - a_code + 1

func _is_valid_prereq_mode(mode: String) -> bool:
	return mode == "required" or mode == "optional"

func _validate_optional_color_override(node_id: String, field_name: String, value) -> void:
	if value == null:
		return
	if typeof(value) != TYPE_COLOR:
		_add_error(
			"Upgrade node '%s' has ui.%s override that is not a Color."
			% [node_id, field_name]
		)

func _safe_duplicate_dictionary(value) -> Dictionary:
	if typeof(value) == TYPE_DICTIONARY:
		return (value as Dictionary).duplicate(true)
	return {}

func _safe_duplicate_array(value) -> Array:
	if typeof(value) == TYPE_ARRAY:
		return (value as Array).duplicate(true)
	return []

func _duplicate_string_array(value) -> Array[String]:
	var out: Array[String] = []
	if typeof(value) != TYPE_ARRAY:
		return out
	for item in value:
		out.append(String(item))
	return out

func _append_unique_string(arr: Array, value: String) -> void:
	for existing in arr:
		if String(existing) == value:
			return
	arr.append(value)

func _add_error(text: String) -> void:
	if not validation_errors.has(text):
		validation_errors.append(text)

func _add_warning(text: String) -> void:
	if not validation_warnings.has(text):
		validation_warnings.append(text)
