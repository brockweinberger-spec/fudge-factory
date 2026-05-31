extends Control
class_name CropField

# Owns the temporary field loop: seed-button output, loose draggable seeds,
# passive seed placement avoidance, 16 plot states, crop growth, crop capacity
# reservations for prey, and crop capacity tooltips.

# Loose-seed handoffs for the bone slave seed-planting task. Main relays these to
# BoneSlaveDirector so a collecting slave can target landed seeds (and ignore ones
# still mid-flight or being dragged). Removal is handled director-side via the
# seed's tree_exiting, with loose_seed_removed covering the player-plant case where
# the seed lingers during growth before it is freed.
signal loose_seed_spawned(seed: Control)
signal loose_seed_motion_changed(seed: Control, is_in_motion: bool)
signal loose_seed_removed(seed: Control)

@export var seed_scene: PackedScene
@export var crop_scene: PackedScene
@export var seed_button_path: NodePath
@export var seed_layer_path: NodePath
@export var creature_path: NodePath
# The full grid is always built; GameState's crop_field_plot_count gates which
# plots are currently visible/active. Authored elsewhere so the unlock order
# in CROP_PLOT_UNLOCK_ORDER stays meaningful.
var plot_count: int = GameState.CROP_FIELD_MAX_PLOTS
var columns: int = GameState.CROP_FIELD_COLUMNS

const CROP_TOOLTIP_FONT_SIZE: int = 13
const CROP_TOOLTIP_MARGIN_X: int = 8
const CROP_TOOLTIP_MARGIN_Y: int = 6
const CROP_TOOLTIP_CURSOR_OFFSET: Vector2 = Vector2(18.0, 18.0)
const PASSIVE_AVOIDANCE_CLEARANCE_BUFFER_PX: float = 0.0
# Fallback creature-area shape used when the live creature reference is missing
# so the seed area still resolves to a sensible band. Mirrors bone_slave_director.
const CREATURE_AREA_FALLBACK_WIDTH_FRACTION: float = (2.0 / 3.0) - 0.05
const CREATURE_AREA_FALLBACK_HEIGHT_FRACTION: float = 0.50

var _seed_button: Button = null
var _seed_layer: Control = null
var _creature: Control = null
var _background: ColorRect = null
var _plots: Array[Control] = []
var _plot_state: Dictionary = {}
# Plot -> int: position in GameState.CROP_PLOT_UNLOCK_ORDER. Plots with index
# >= current unlocked count are hidden and reject seeds.
var _plot_unlock_priority: Dictionary = {}
var _next_seed_type_index: int = 0
var _rng := RandomNumberGenerator.new()
var _loose_seeds: Array[Control] = []
var _seed_landing_reservations: Dictionary = {}
var _seed_settle_tweens: Dictionary = {}
var _crop_tooltip_popup: Control = null
var _crop_tooltip_plot: Control = null

func _ready() -> void:
	_rng.randomize()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seed_button = get_node_or_null(seed_button_path) as Button
	_seed_layer = get_node_or_null(seed_layer_path) as Control
	_creature = get_node_or_null(creature_path) as Control
	_build_plots()
	_wire_seed_button()
	_refresh_seed_button_label()
	_sync_layout()
	# Re-sync once layout has settled so the seed-button placement (which depends on
	# the creature's settled horizontal extent) lands correctly on the first frame.
	call_deferred("_sync_layout")
	_refresh_plot_unlock_visibility()

	var parent_control := get_parent() as Control
	if parent_control != null and not parent_control.resized.is_connected(_sync_layout):
		parent_control.resized.connect(_sync_layout)
	if not get_viewport().size_changed.is_connected(_sync_layout):
		get_viewport().size_changed.connect(_sync_layout)
	if not GameState.crop_field_plot_count_changed.is_connected(_on_crop_field_plot_count_changed):
		GameState.crop_field_plot_count_changed.connect(_on_crop_field_plot_count_changed)

func _process(_delta: float) -> void:
	if _crop_tooltip_popup != null and is_instance_valid(_crop_tooltip_popup):
		_update_crop_tooltip_position()

func _wire_seed_button() -> void:
	if _seed_button == null:
		push_warning("CropField: seed button is missing.")
		return
	if not _seed_button.pressed.is_connected(_on_seed_button_pressed):
		_seed_button.pressed.connect(_on_seed_button_pressed)

func _build_plots() -> void:
	_background = ColorRect.new()
	_background.name = "CropFieldBackground"
	_background.color = Color(0.18, 0.25, 0.14, 0.28)
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background)

	_plots.clear()
	_plot_state.clear()
	_plot_unlock_priority.clear()
	var column_count: int = maxi(1, columns)
	for i in range(maxi(0, plot_count)):
		var plot := ColorRect.new()
		plot.name = "CropPlot%02d" % [i + 1]
		plot.color = Color(0.34, 0.46, 0.24, 0.78)
		plot.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(plot)
		plot.mouse_entered.connect(_on_plot_mouse_entered.bind(plot))
		plot.mouse_exited.connect(_on_plot_mouse_exited.bind(plot))
		_plots.append(plot)
		# Store 1-based (col, row) grid pos so the unlock-priority lookup
		# matches the authored CROP_PLOT_UNLOCK_ORDER coordinate system.
		var col: int = (i % column_count) + 1
		var row: int = int(floor(float(i) / float(column_count))) + 1
		_plot_unlock_priority[plot] = GameState.get_crop_plot_unlock_priority(Vector2i(col, row))
		_set_plot_empty(plot)

func _sync_layout() -> void:
	# The prototype crop field occupies the lower-middle screen band. Plots are
	# laid out from this control's size so viewport changes keep spacing stable.
	var parent_control := get_parent() as Control
	if parent_control == null:
		return

	var parent_size: Vector2 = parent_control.size
	var margin: float = float(GameState.UI_MARGIN_PX)
	var field_size := Vector2(parent_size.x * 0.20, parent_size.y * 0.30)
	position = Vector2((parent_size.x - field_size.x) * 0.5, parent_size.y - margin - field_size.y)
	size = field_size

	if _background != null:
		_background.position = Vector2.ZERO
		_background.size = field_size

	_layout_plots()
	_position_seed_button()

func _position_seed_button() -> void:
	# Center the seed button on the seed area's x and sit it astride the area's top
	# edge -- half the button above the edge, half below -- so its bottom dips
	# halfway into the area. Driven from _sync_layout so it tracks creature/canvas
	# layout changes. Uses global_position so the SafeMargin/LayoutCanvas offsets
	# are handled for us.
	if _seed_button == null or not is_instance_valid(_seed_button):
		return
	var seed_area := _get_seed_area_rect()
	var button_size := _get_control_size(_seed_button)
	_seed_button.global_position = Vector2(
		seed_area.position.x + (seed_area.size.x - button_size.x) * 0.5,
		seed_area.position.y - button_size.y * 0.5
	)

func _layout_plots() -> void:
	if _plots.is_empty():
		return
	var column_count: int = maxi(1, columns)
	var row_count: int = ceili(float(_plots.size()) / float(column_count))
	var cell_size := Vector2(size.x / float(column_count), size.y / float(row_count))
	var plot_edge: float = minf(48.0, minf(cell_size.x, cell_size.y) * 0.52)
	var plot_size := Vector2(plot_edge, plot_edge)

	for i in range(_plots.size()):
		var plot := _plots[i]
		if plot == null or not is_instance_valid(plot):
			continue
		var col: int = i % column_count
		var row: int = int(floor(float(i) / float(column_count)))
		var cell_origin := Vector2(float(col) * cell_size.x, float(row) * cell_size.y)
		plot.position = cell_origin + (cell_size - plot_size) * 0.5
		plot.size = plot_size
		_center_crop_on_plot(plot)

func _is_plot_unlocked(plot: Control) -> bool:
	# Plots outside the currently unlocked count are hidden and reject seeds.
	# Falls back to "not unlocked" if a plot is somehow missing its priority,
	# so unknown plots never accidentally accept gameplay interactions.
	if plot == null:
		return false
	var priority: int = int(_plot_unlock_priority.get(plot, GameState.CROP_FIELD_MAX_PLOTS))
	return GameState.is_crop_plot_unlocked_for_priority(priority)

func _refresh_plot_unlock_visibility() -> void:
	# Pushes the current unlock state to every plot: unlocked plots show their
	# green square, locked plots vanish and any crop/growing content on them
	# is cleared so future growth/feeding logic does not touch a hidden plot.
	for plot in _plots:
		if plot == null or not is_instance_valid(plot):
			continue
		var unlocked: bool = _is_plot_unlocked(plot)
		if not unlocked:
			var state: Dictionary = _plot_state.get(plot, {})
			var state_name: String = String(state.get("state", "empty"))
			if state_name == "crop":
				_clear_crop_plot(plot)
			elif state_name == "growing":
				_set_plot_empty(plot)
		plot.visible = unlocked

func _on_crop_field_plot_count_changed(_new_count: int, _old_count: int) -> void:
	_refresh_plot_unlock_visibility()

func _on_seed_button_pressed() -> void:
	if seed_scene == null:
		push_warning("CropField: seed scene is missing.")
		return
	if _seed_layer == null or not is_instance_valid(_seed_layer):
		push_warning("CropField: seed layer is missing.")
		return

	var seed_type_id := _get_next_seed_type_id()
	for i in range(GameState.get_seed_output_count()):
		_spawn_seed(seed_type_id)

	_next_seed_type_index = (_next_seed_type_index + 1) % maxi(1, GameState.SEED_TYPE_IDS.size())
	_refresh_seed_button_label()

func _spawn_seed(seed_type_id: String) -> void:
	# Seeds visually emit from the button, then settle under it through the same
	# passive placement rules used for future loose objects.
	var seed_ctrl := seed_scene.instantiate() as Control
	if seed_ctrl == null:
		push_warning("CropField: seed scene did not instantiate as Control.")
		return
	if seed_ctrl.has_method("set_seed_type_id"):
		seed_ctrl.call("set_seed_type_id", seed_type_id)
	elif seed_ctrl.get("seed_type_id") != null:
		seed_ctrl.set("seed_type_id", seed_type_id)

	_seed_layer.add_child(seed_ctrl)
	seed_ctrl.global_position = _get_seed_button_spawn_position(seed_ctrl)
	_register_loose_seed(seed_ctrl)
	if seed_ctrl.has_signal("drag_released"):
		seed_ctrl.connect("drag_released", Callable(self, "_on_seed_drag_released"))
	if seed_ctrl.has_signal("drag_started"):
		seed_ctrl.connect("drag_started", Callable(self, "_on_seed_drag_started"))
	_settle_loose_seed(seed_ctrl, _get_seed_spawn_position(seed_ctrl))

func _get_next_seed_type_id() -> String:
	if GameState.SEED_TYPE_IDS.is_empty():
		return GameState.SEED_TYPE_WHEAT
	return GameState.SEED_TYPE_IDS[_next_seed_type_index % GameState.SEED_TYPE_IDS.size()]

func _refresh_seed_button_label() -> void:
	if _seed_button == null or not is_instance_valid(_seed_button):
		return
	_seed_button.text = "SEED: %s" % _get_next_seed_type_id().to_upper()

func _get_seed_spawn_position(seed_ctrl: Control) -> Vector2:
	var seed_size := _get_control_size(seed_ctrl)
	if _seed_button != null and is_instance_valid(_seed_button):
		return _seed_button.get_global_rect().get_center() - seed_size * 0.5 + Vector2(0.0, 42.0)
	return global_position

func _get_seed_button_spawn_position(seed_ctrl: Control) -> Vector2:
	var seed_size := _get_control_size(seed_ctrl)
	if _seed_button != null and is_instance_valid(_seed_button):
		return _seed_button.get_global_rect().get_center() - seed_size * 0.5
	return global_position

func _on_seed_drag_released(seed_ctrl: Control) -> void:
	# Drops that miss an empty plot settle through the same passive landing path
	# used by fresh seed emission. In-area drops keep their drop position as the
	# preferred target; out-of-area drops fall back to the standard seed spawn
	# location so the generic avoidance step picks the same legal spot a
	# freshly emitted seed would land on, in one direct tween.
	if try_accept_seed(seed_ctrl):
		return
	var preferred_position := seed_ctrl.global_position
	if not _is_seed_inside_area(seed_ctrl, preferred_position, _get_seed_area_rect()):
		preferred_position = _get_seed_spawn_position(seed_ctrl)
	_settle_loose_seed(seed_ctrl, preferred_position)

func _on_seed_drag_started(seed_ctrl: Control) -> void:
	if seed_ctrl == null:
		return
	_seed_landing_reservations.erase(seed_ctrl)
	_kill_seed_settle_tween(seed_ctrl)
	# Player grabbed it: mark in motion so no slave targets a seed mid-drag.
	loose_seed_motion_changed.emit(seed_ctrl, true)

func try_accept_seed(seed_ctrl: Control) -> bool:
	# A seed is consumed only when its center is released over an empty plot.
	# Failed drops remain loose and settle through passive avoidance.
	if seed_ctrl == null or not is_instance_valid(seed_ctrl):
		return false
	var plot := _find_empty_plot_under_seed(seed_ctrl)
	if plot == null:
		return false
	_unregister_loose_seed(seed_ctrl)
	_grow_seed_on_plot(seed_ctrl, plot)
	return true

func _register_loose_seed(seed_ctrl: Control) -> void:
	if seed_ctrl == null or not is_instance_valid(seed_ctrl):
		return
	if not _loose_seeds.has(seed_ctrl):
		_loose_seeds.append(seed_ctrl)
		# Announce the new loose seed so the director can track it as a collection
		# target; it starts in motion and is marked landed when its settle finishes.
		loose_seed_spawned.emit(seed_ctrl)
		seed_ctrl.tree_exited.connect(func():
			_loose_seeds.erase(seed_ctrl)
			_seed_landing_reservations.erase(seed_ctrl)
			_seed_settle_tweens.erase(seed_ctrl)
		)

func _unregister_loose_seed(seed_ctrl: Control) -> void:
	_loose_seeds.erase(seed_ctrl)
	_seed_landing_reservations.erase(seed_ctrl)
	_kill_seed_settle_tween(seed_ctrl)
	# Drop the director's claim immediately: when the player plants this seed it
	# lingers during the growth move/timer, so a slave must stop targeting it now.
	loose_seed_removed.emit(seed_ctrl)

func _settle_loose_seed(seed_ctrl: Control, preferred_position: Vector2) -> void:
	if seed_ctrl == null or not is_instance_valid(seed_ctrl):
		return
	_register_loose_seed(seed_ctrl)
	_kill_seed_settle_tween(seed_ctrl)
	# In motion while the settle tween runs so the director skips it until landed.
	loose_seed_motion_changed.emit(seed_ctrl, true)
	var target_position := _find_non_overlapping_seed_position(seed_ctrl, preferred_position)
	_seed_landing_reservations[seed_ctrl] = Rect2(target_position, _get_control_size(seed_ctrl))
	var tween := create_tween()
	_seed_settle_tweens[seed_ctrl] = tween
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(seed_ctrl, "global_position", target_position, 0.18)
	tween.finished.connect(func():
		if seed_ctrl != null and is_instance_valid(seed_ctrl):
			seed_ctrl.global_position = target_position
		_seed_landing_reservations.erase(seed_ctrl)
		if _seed_settle_tweens.get(seed_ctrl, null) == tween:
			_seed_settle_tweens.erase(seed_ctrl)
		# Landed: now collectable by a seed-planting slave.
		loose_seed_motion_changed.emit(seed_ctrl, false)
	)

func _kill_seed_settle_tween(seed_ctrl: Control) -> void:
	if seed_ctrl == null:
		return
	var tween: Variant = _seed_settle_tweens.get(seed_ctrl, null)
	if tween is Tween and is_instance_valid(tween):
		tween.kill()
	_seed_settle_tweens.erase(seed_ctrl)

func _find_non_overlapping_seed_position(seed_ctrl: Control, preferred_position: Vector2) -> Vector2:
	# Uses the same passive-object landing search used by resource drops: try the
	# desired spot first, then check random placements at expanding radii and use
	# the valid candidate nearest to the original target. Passive avoidance uses
	# a uniform 0px clearance buffer: objects may touch edges, but not overlap.
	if _is_seed_position_clear(seed_ctrl, preferred_position):
		return preferred_position

	var radii := [40.0, 80.0, 200.0, 400.0]
	var attempts_per_radius := 12
	for radius in radii:
		var best_valid_candidate: Variant = null
		var best_valid_distance: float = INF
		for _i in range(attempts_per_radius):
			var angle: float = _rng.randf_range(0.0, TAU)
			var distance: float = _rng.randf_range(0.0, radius)
			var raw_candidate := preferred_position + Vector2(cos(angle), sin(angle)) * distance
			var candidate := _nearest_valid_seed_position(seed_ctrl, raw_candidate)
			if _is_seed_position_clear(seed_ctrl, candidate):
				var candidate_distance: float = candidate.distance_to(preferred_position)
				if candidate_distance < best_valid_distance:
					best_valid_distance = candidate_distance
					best_valid_candidate = candidate
		if best_valid_candidate != null:
			return best_valid_candidate
	return preferred_position

func _nearest_valid_seed_position(seed_ctrl: Control, desired_position: Vector2) -> Vector2:
	# Avoidance candidates are clamped to the seed area so loose seeds settle in
	# a single visible band rather than spilling toward staging or the resource area.
	return _nearest_position_in_seed_area(seed_ctrl, desired_position, _get_seed_area_rect())

func _nearest_position_in_seed_area(seed_ctrl: Control, desired_position: Vector2, seed_area: Rect2) -> Vector2:
	var seed_size := _get_control_size(seed_ctrl)
	var max_x: float = seed_area.position.x + maxf(0.0, seed_area.size.x - seed_size.x)
	var max_y: float = seed_area.position.y + maxf(0.0, seed_area.size.y - seed_size.y)
	return Vector2(
		clampf(desired_position.x, seed_area.position.x, max_x),
		clampf(desired_position.y, seed_area.position.y, max_y)
	)

func _is_seed_inside_area(seed_ctrl: Control, top_left_position: Vector2, seed_area: Rect2) -> bool:
	# Whole-seed containment test so a partially overhanging drop still counts as
	# outside the seed area and is pulled back in.
	var seed_size := _get_control_size(seed_ctrl)
	return seed_area.encloses(Rect2(top_left_position, seed_size))

func _get_seed_area_rect() -> Rect2:
	# Seed area: a left-column band aligned with the creature-area top, above the
	# staging area, left of the creature, out to the canvas left margin. Mirrors
	# the band defined by bone_slave_director._get_seed_area_rect. The seed button
	# straddles this top edge (see _position_seed_button), so the top is taken from
	# the canvas rather than the button to avoid a circular dependency.
	var margin: float = float(GameState.UI_MARGIN_PX)
	var canvas_rect := _get_canvas_rect()
	var creature_rect := _get_creature_area_rect(canvas_rect)
	var top: float = canvas_rect.position.y + margin
	var bottom: float = creature_rect.position.y + creature_rect.size.y
	var left: float = canvas_rect.position.x + margin
	var right: float = creature_rect.position.x - margin
	return Rect2(
		Vector2(left, top),
		Vector2(maxf(1.0, right - left), maxf(1.0, bottom - top))
	)

func _get_canvas_rect() -> Rect2:
	# CropField is parented directly under LayoutCanvas, so the parent rect is
	# the canvas in normal scene setups. Falls back to the viewport rect if the
	# parent is missing or not a Control.
	var parent_control := get_parent() as Control
	if parent_control != null and is_instance_valid(parent_control):
		return parent_control.get_global_rect()
	return Rect2(Vector2.ZERO, get_viewport_rect().size)

func _get_creature_area_rect(canvas_rect: Rect2) -> Rect2:
	if _creature != null and is_instance_valid(_creature) and _creature.has_method("get_creature_area_rect"):
		var rect: Variant = _creature.call("get_creature_area_rect")
		if rect is Rect2:
			return rect
	var margin: float = float(GameState.UI_MARGIN_PX)
	var area_size := Vector2(
		canvas_rect.size.x * CREATURE_AREA_FALLBACK_WIDTH_FRACTION,
		canvas_rect.size.y * CREATURE_AREA_FALLBACK_HEIGHT_FRACTION
	)
	var area_position := canvas_rect.position + Vector2((canvas_rect.size.x - area_size.x) * 0.5, margin)
	return Rect2(area_position, area_size)

func _is_seed_position_clear(seed_ctrl: Control, position_to_test: Vector2) -> bool:
	var seed_size := _get_control_size(seed_ctrl)
	var candidate_rect := Rect2(position_to_test, seed_size)
	for other_seed in _loose_seeds:
		if other_seed == null or not is_instance_valid(other_seed):
			continue
		if other_seed == seed_ctrl:
			continue
		if other_seed.has_method("is_dragging") and bool(other_seed.call("is_dragging")):
			continue
		var other_rect: Rect2
		if _seed_landing_reservations.has(other_seed):
			other_rect = _seed_landing_reservations[other_seed]
		else:
			other_rect = other_seed.get_global_rect()
		if candidate_rect.intersects(other_rect.grow(PASSIVE_AVOIDANCE_CLEARANCE_BUFFER_PX)):
			return false
	return true

func reserve_crop_for_prey(prey_ctrl: Control, prey_type_id: String, amount: int) -> Dictionary:
	# Reserves matching crop capacity for one prey animal. If the crop cannot
	# fully satisfy the animal, the partial feed still counts and the director
	# gives that animal first claim on later assignment passes.
	if prey_ctrl == null or not is_instance_valid(prey_ctrl):
		return {}
	var needed: int = maxi(1, amount)
	var crop_type_id: String = GameState.get_crop_type_for_prey(prey_type_id)
	var best_plot: Control = null
	var best_distance: float = INF
	var prey_center := prey_ctrl.get_global_rect().get_center()

	for plot in _plots:
		if plot == null or not is_instance_valid(plot):
			continue
		var state: Dictionary = _plot_state.get(plot, {})
		if String(state.get("state", "empty")) != "crop":
			continue
		if String(state.get("crop_type_id", "")) != crop_type_id:
			continue
		var available: int = int(state.get("remaining_capacity", 0)) - int(state.get("reserved_capacity", 0))
		if available <= 0:
			continue
		var distance: float = prey_center.distance_to(plot.get_global_rect().get_center())
		if distance < best_distance:
			best_distance = distance
			best_plot = plot

	if best_plot == null:
		return {}

	var best_state: Dictionary = _plot_state.get(best_plot, {})
	var available_capacity: int = int(best_state.get("remaining_capacity", 0)) - int(best_state.get("reserved_capacity", 0))
	var reserved_amount: int = mini(needed, maxi(0, available_capacity))
	var reservations: Dictionary = best_state.get("reservations", {})
	reservations[prey_ctrl] = reserved_amount
	best_state["reservations"] = reservations
	best_state["reserved_capacity"] = int(best_state.get("reserved_capacity", 0)) + reserved_amount
	_plot_state[best_plot] = best_state

	return {
		"plot": best_plot,
		"crop": best_state.get("crop", null),
		"amount": reserved_amount,
		"target_position": best_plot.get_global_rect().get_center(),
	}

func release_crop_reservation(prey_ctrl: Control) -> void:
	if prey_ctrl == null:
		return
	for plot in _plots:
		if plot == null or not is_instance_valid(plot):
			continue
		var state: Dictionary = _plot_state.get(plot, {})
		var reservations: Dictionary = state.get("reservations", {})
		if not reservations.has(prey_ctrl):
			continue
		var amount: int = int(reservations[prey_ctrl])
		reservations.erase(prey_ctrl)
		state["reservations"] = reservations
		state["reserved_capacity"] = maxi(0, int(state.get("reserved_capacity", 0)) - amount)
		_plot_state[plot] = state
		return

func consume_crop_reservation(prey_ctrl: Control) -> int:
	if prey_ctrl == null:
		return 0
	for plot in _plots:
		if plot == null or not is_instance_valid(plot):
			continue
		var state: Dictionary = _plot_state.get(plot, {})
		var reservations: Dictionary = state.get("reservations", {})
		if not reservations.has(prey_ctrl):
			continue

		var amount: int = int(reservations[prey_ctrl])
		reservations.erase(prey_ctrl)
		var remaining_capacity: int = maxi(0, int(state.get("remaining_capacity", 0)) - amount)
		state["reservations"] = reservations
		state["reserved_capacity"] = maxi(0, int(state.get("reserved_capacity", 0)) - amount)
		state["remaining_capacity"] = remaining_capacity
		_plot_state[plot] = state
		_refresh_crop_tooltip_if_visible()

		if remaining_capacity <= 0:
			_clear_crop_plot(plot)
		return amount
	return 0

# Read-only snapshot of unreserved crop capacity grouped by crop type. Feeds the
# intelligent prey-spawn selector so it can compare crop demand against the
# eat-capacity supplied by current prey. Only plots in the "crop" state with at
# least one unit of unreserved capacity contribute.
func get_unreserved_capacity_by_crop_type() -> Dictionary:
	var totals: Dictionary = {}
	for plot in _plots:
		if plot == null or not is_instance_valid(plot):
			continue
		var state: Dictionary = _plot_state.get(plot, {})
		if String(state.get("state", "empty")) != "crop":
			continue
		var unreserved: int = int(state.get("remaining_capacity", 0)) - int(state.get("reserved_capacity", 0))
		if unreserved <= 0:
			continue
		var crop_type_id: String = String(state.get("crop_type_id", ""))
		if crop_type_id.is_empty():
			continue
		totals[crop_type_id] = int(totals.get(crop_type_id, 0)) + unreserved
	return totals

func _find_empty_plot_under_seed(seed_ctrl: Control) -> Control:
	var seed_center := seed_ctrl.get_global_rect().get_center()
	for plot in _plots:
		if plot == null or not is_instance_valid(plot):
			continue
		# Locked plots are invisible and must not capture dropped seeds; drops
		# over them fall through to the standard out-of-bounds tween-back path.
		if not _is_plot_unlocked(plot):
			continue
		var state: Dictionary = _plot_state.get(plot, {})
		if String(state.get("state", "empty")) != "empty":
			continue
		if plot.get_global_rect().has_point(seed_center):
			return plot
	return null

func _grow_seed_on_plot(seed_ctrl: Control, plot: Control) -> void:
	# Player drop path: reserve the plot, center the dropped seed on it, wait the
	# authored growth duration with the seed visible, free the seed, then spawn the
	# crop through the shared growth tail.
	var seed_type_id := _get_seed_type_id(seed_ctrl)
	var crop_type_id := GameState.get_crop_type_for_seed(seed_type_id)
	_set_plot_growing(plot, crop_type_id)
	if seed_ctrl.has_method("set_drag_enabled"):
		seed_ctrl.call("set_drag_enabled", false)

	var seed_size := _get_control_size(seed_ctrl)
	var target_pos := plot.get_global_rect().get_center() - seed_size * 0.5
	var tween := create_tween()
	tween.tween_property(seed_ctrl, "global_position", target_pos, 0.18)
	await tween.finished

	var delay_seconds: float = GameState.get_generic_seed_growth_seconds()
	if delay_seconds > 0.0:
		await get_tree().create_timer(delay_seconds).timeout

	if seed_ctrl != null and is_instance_valid(seed_ctrl):
		seed_ctrl.queue_free()
	_finish_plot_growth(plot, crop_type_id)

func is_plot_plantable(plot: Control) -> bool:
	# A plot a bone slave (or player) may plant in right now: visible/unlocked and
	# currently empty (not growing or already cropped).
	if plot == null or not is_instance_valid(plot):
		return false
	if not _is_plot_unlocked(plot):
		return false
	var state: Dictionary = _plot_state.get(plot, {})
	return String(state.get("state", "empty")) == "empty"

func get_plantable_plots() -> Array[Control]:
	# Snapshot of plots a seed-planting slave can target this pass. The director
	# adds its own one-slave-per-plot ownership on top of this.
	var result: Array[Control] = []
	for plot in _plots:
		if is_plot_plantable(plot):
			result.append(plot)
	return result

func plant_seed_in_plot(plot: Control, seed_type_id: String) -> bool:
	# Bone-slave planting entry point. Returns false if the plot is no longer
	# plantable (e.g. the player just claimed it) so the slave keeps its carried
	# seed and retargets. On success the plot grows the crop for this seed type
	# with no loose-seed visual (the slave carries an abstract seed).
	if not is_plot_plantable(plot):
		return false
	var crop_type_id := GameState.get_crop_type_for_seed(seed_type_id)
	_set_plot_growing(plot, crop_type_id)
	_grow_planted_plot(plot, crop_type_id)
	return true

func _grow_planted_plot(plot: Control, crop_type_id: String) -> void:
	# Async growth for a slave-planted plot: wait the authored growth duration,
	# then spawn the crop through the shared tail.
	var delay_seconds: float = GameState.get_generic_seed_growth_seconds()
	if delay_seconds > 0.0:
		await get_tree().create_timer(delay_seconds).timeout
	_finish_plot_growth(plot, crop_type_id)

func _set_plot_growing(plot: Control, crop_type_id: String) -> void:
	# Reserve a plot for growth so it stops accepting new seeds while it grows.
	_plot_state[plot] = {
		"state": "growing",
		"crop": null,
		"crop_type_id": crop_type_id,
		"remaining_capacity": 0,
		"reserved_capacity": 0,
		"reservations": {},
	}

func _finish_plot_growth(plot: Control, crop_type_id: String) -> void:
	# Shared growth tail for player drops and slave planting. Defensive: if the
	# plot was locked (or its state otherwise reset) while the growth timer ran,
	# skip the crop spawn so hidden/reset plots stay empty.
	var current_state: Dictionary = _plot_state.get(plot, {})
	if String(current_state.get("state", "empty")) != "growing":
		return
	if not _is_plot_unlocked(plot):
		_set_plot_empty(plot)
		return
	_spawn_crop_on_plot(plot, crop_type_id)

func _spawn_crop_on_plot(plot: Control, crop_type_id: String) -> void:
	# Crop capacity lives in the plot state so prey reservations can survive
	# visual refreshes and the crop actor can stay a simple colored rectangle.
	if crop_scene == null:
		push_warning("CropField: crop scene is missing.")
		_set_plot_empty(plot)
		return

	var crop := crop_scene.instantiate() as Control
	if crop == null:
		push_warning("CropField: crop scene did not instantiate as Control.")
		_set_plot_empty(plot)
		return
	if crop.has_method("set_crop_type_id"):
		crop.call("set_crop_type_id", crop_type_id)
	elif crop.get("crop_type_id") != null:
		crop.set("crop_type_id", crop_type_id)
	if crop.get("capacity") != null:
		crop.set("capacity", GameState.get_generic_crop_capacity())

	add_child(crop)
	crop.mouse_filter = Control.MOUSE_FILTER_STOP
	crop.mouse_entered.connect(_on_crop_mouse_entered.bind(crop))
	crop.mouse_exited.connect(_on_crop_mouse_exited.bind(crop))
	var crop_capacity := GameState.get_generic_crop_capacity()
	_plot_state[plot] = {
		"state": "crop",
		"crop": crop,
		"crop_type_id": crop_type_id,
		"remaining_capacity": crop_capacity,
		"max_capacity": crop_capacity,
		"reserved_capacity": 0,
		"reservations": {},
	}
	_center_crop_on_plot(plot)

func _clear_crop_plot(plot: Control) -> void:
	var state: Dictionary = _plot_state.get(plot, {})
	var crop := state.get("crop", null) as Control
	if _crop_tooltip_plot == plot:
		_hide_crop_tooltip()
	if crop != null and is_instance_valid(crop):
		crop.queue_free()
	_set_plot_empty(plot)

func _set_plot_empty(plot: Control) -> void:
	_plot_state[plot] = {
		"state": "empty",
		"crop": null,
		"crop_type_id": "",
		"remaining_capacity": 0,
		"max_capacity": 0,
		"reserved_capacity": 0,
		"reservations": {},
	}

func _center_crop_on_plot(plot: Control) -> void:
	# Crops are horizontally centered, with their bottom placed one third up from
	# the plot's lower edge so the stem sits visually inside the plot.
	var state: Dictionary = _plot_state.get(plot, {})
	var crop := state.get("crop", null) as Control
	if crop == null or not is_instance_valid(crop):
		return
	var crop_size := _get_control_size(crop)
	var plot_rect := plot.get_global_rect()
	crop.global_position = Vector2(
		plot_rect.position.x + (plot_rect.size.x - crop_size.x) * 0.5,
		plot_rect.position.y + plot_rect.size.y * 0.67 - crop_size.y
	)

func _on_plot_mouse_entered(plot: Control) -> void:
	_show_crop_tooltip_for_plot(plot)

func _on_plot_mouse_exited(plot: Control) -> void:
	if _crop_tooltip_plot == plot:
		_hide_crop_tooltip_if_mouse_left.call_deferred(plot)

func _on_crop_mouse_entered(crop: Control) -> void:
	var plot := _get_plot_for_crop(crop)
	if plot != null:
		_show_crop_tooltip_for_plot(plot)

func _on_crop_mouse_exited(crop: Control) -> void:
	var plot := _get_plot_for_crop(crop)
	if plot != null and _crop_tooltip_plot == plot:
		_hide_crop_tooltip_if_mouse_left.call_deferred(plot)

func _hide_crop_tooltip_if_mouse_left(plot: Control) -> void:
	if _crop_tooltip_plot != plot:
		return
	if _is_mouse_over_crop_or_plot(plot):
		return
	_hide_crop_tooltip()

func _show_crop_tooltip_for_plot(plot: Control) -> void:
	# Plot and crop hover both resolve to the plot state so the tooltip follows
	# current capacity even as reservations and feeding deplete the crop.
	if plot == null or not is_instance_valid(plot):
		return
	var state: Dictionary = _plot_state.get(plot, {})
	if String(state.get("state", "empty")) != "crop":
		return
	_hide_crop_tooltip()
	_crop_tooltip_plot = plot
	_crop_tooltip_popup = _build_crop_tooltip_popup(_get_crop_capacity_tooltip_text_for_plot(plot))
	get_tree().root.add_child(_crop_tooltip_popup)
	_crop_tooltip_popup.reset_size()
	_update_crop_tooltip_position()

func _is_mouse_over_crop_or_plot(plot: Control) -> bool:
	if plot == null or not is_instance_valid(plot):
		return false
	var mouse_pos := get_viewport().get_mouse_position()
	if plot.get_global_rect().has_point(mouse_pos):
		return true
	var state: Dictionary = _plot_state.get(plot, {})
	var crop := state.get("crop", null) as Control
	return crop != null and is_instance_valid(crop) and crop.get_global_rect().has_point(mouse_pos)

func _get_plot_for_crop(crop: Control) -> Control:
	if crop == null or not is_instance_valid(crop):
		return null
	for plot in _plots:
		var state: Dictionary = _plot_state.get(plot, {})
		if state.get("crop", null) == crop:
			return plot
	return null

func _hide_crop_tooltip() -> void:
	if _crop_tooltip_popup != null and is_instance_valid(_crop_tooltip_popup):
		_crop_tooltip_popup.queue_free()
	_crop_tooltip_popup = null
	_crop_tooltip_plot = null

func _refresh_crop_tooltip_if_visible() -> void:
	if _crop_tooltip_popup == null or not is_instance_valid(_crop_tooltip_popup):
		return
	if _crop_tooltip_plot == null or not is_instance_valid(_crop_tooltip_plot):
		_hide_crop_tooltip()
		return
	_show_crop_tooltip_for_plot(_crop_tooltip_plot)

func _build_crop_tooltip_popup(capacity_text: String) -> Control:
	var panel := PanelContainer.new()
	panel.top_level = true
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.055, 0.05, 0.94)
	style.border_color = Color(1.0, 1.0, 1.0, 0.72)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.content_margin_left = CROP_TOOLTIP_MARGIN_X
	style.content_margin_top = CROP_TOOLTIP_MARGIN_Y
	style.content_margin_right = CROP_TOOLTIP_MARGIN_X
	style.content_margin_bottom = CROP_TOOLTIP_MARGIN_Y
	panel.add_theme_stylebox_override("panel", style)

	var label := Label.new()
	label.text = capacity_text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_font_size_override("font_size", CROP_TOOLTIP_FONT_SIZE)
	panel.add_child(label)
	return panel

func _update_crop_tooltip_position() -> void:
	if _crop_tooltip_popup == null or not is_instance_valid(_crop_tooltip_popup):
		return
	var viewport_size := get_viewport_rect().size
	var desired := get_viewport().get_mouse_position() + CROP_TOOLTIP_CURSOR_OFFSET
	var tooltip_size := _crop_tooltip_popup.size
	if tooltip_size == Vector2.ZERO:
		tooltip_size = _crop_tooltip_popup.get_combined_minimum_size()
	desired.x = clampf(desired.x, 0.0, maxf(0.0, viewport_size.x - tooltip_size.x - 4.0))
	desired.y = clampf(desired.y, 0.0, maxf(0.0, viewport_size.y - tooltip_size.y - 4.0))
	_crop_tooltip_popup.position = desired

func _get_crop_capacity_tooltip_text_for_plot(plot: Control) -> String:
	if plot != null:
		var state: Dictionary = _plot_state.get(plot, {})
		if String(state.get("state", "empty")) == "crop":
			return "%d/%d crop capacity" % [
				int(state.get("remaining_capacity", 0)),
				int(state.get("max_capacity", 0)),
			]
	return "0/0 crop capacity"

func _get_seed_type_id(seed_ctrl: Control) -> String:
	if seed_ctrl != null and seed_ctrl.has_method("get_seed_type_id"):
		return GameState.normalize_seed_type_id(String(seed_ctrl.call("get_seed_type_id")))
	if seed_ctrl != null and seed_ctrl.get("seed_type_id") != null:
		return GameState.normalize_seed_type_id(String(seed_ctrl.get("seed_type_id")))
	return GameState.SEED_TYPE_WHEAT

func _get_control_size(ctrl: Control) -> Vector2:
	if ctrl == null:
		return Vector2.ZERO
	if ctrl.size != Vector2.ZERO:
		return ctrl.size
	if ctrl.custom_minimum_size != Vector2.ZERO:
		return ctrl.custom_minimum_size
	return Vector2(18.0, 18.0)
