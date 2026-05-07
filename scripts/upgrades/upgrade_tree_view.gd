extends Control
class_name UpgradeTreeView

signal node_pressed(node_id: String)
signal node_track_requested(node_id: String)
signal node_hovered(node_id: String)

const UpgradeDefsData = preload("res://scripts/upgrades/upgrade_defs.gd")
const DEFAULT_NODE_FACE_LOCKED: Color = Color(0.45, 0.45, 0.45, 1.0)
const DEFAULT_NODE_FACE_UNLOCKED: Color = Color(1.0, 1.0, 1.0, 1.0)
# Delay before untracked, unaffordable "Right click to track" prompts resume
# their looping breadcrumb after the player clears or loses a tracked upgrade.
const TRACK_PROMPT_JIGGLE_INTERVAL_SECONDS: float = 90.0

@export var node_fill_ratio: Vector2 = Vector2(0.60, 0.60)
@export var node_hover_fill_ratio: Vector2 = Vector2(1.00, 1.00)
@export var node_hover_overshoot_fill_ratio: Vector2 = Vector2(1.10, 1.10)
@export var content_padding: Vector2 = Vector2(35, 35)
@export var path_locked_color: Color = Color(0.45, 0.45, 0.45, 1.0)
@export var path_unaffordable_color: Color = Color(0.92, 0.78, 0.20, 1.0)
@export var path_affordable_color: Color = Color(0.20, 0.85, 0.35, 1.0)
@export var path_unlocked_color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var line_width: float = 3.0

var _registry: UpgradeRegistry = null
var _service: UpgradeService = null
var _visible_node_ids: Array[String] = []
var _node_widgets_by_id: Dictionary = {}
var _untracked_prompt_jiggle_elapsed_seconds: float = 0.0
# Starts armed so the first eligible prompt can jiggle immediately on first
# tooltip view. Tracking any node disarms this until the 90s timer completes.
var _track_prompt_jiggle_armed: bool = true

func _ready() -> void:
	# This control is the rendered upgrade-tree surface that lives inside the
	# overlay's UpgradesTreeContent area.
	#
	# Responsibilities here are intentionally narrow:
	# - ask the upgrade backend which nodes are currently visible
	# - place placeholder widgets at deterministic positions from authored grid
	# - draw prerequisite connection lines behind those widgets
	# - emit clicked node IDs upward so Main/UpgradeService can decide what to do
	#
	# This file should stay presentation-oriented. Unlock rules, affordability,
	# effects, visibility logic, and persistence all live in the backend layer.
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)

func _process(_delta: float) -> void:
	_update_track_prompt_jiggle_arm_state(_delta)
	_update_tracked_node_face_pulse()

func setup(in_registry: UpgradeRegistry, in_service: UpgradeService) -> void:
	# Attaches the live authored-data registry and runtime upgrade service, then
	# performs a full visual refresh from current state.
	_registry = in_registry
	_service = in_service
	refresh_tree()

func clear_tree() -> void:
	# Clears all rendered widgets and line data from the view. This is used when
	# the backend is not available or when we want to fully reset the tree view.
	for widget_any in _node_widgets_by_id.values():
		var widget := widget_any as UpgradeTreeNodeWidget
		if widget != null and is_instance_valid(widget):
			widget.queue_free()

	_node_widgets_by_id.clear()
	_visible_node_ids.clear()
	queue_redraw()

func refresh_tree() -> void:
	# Central refresh entry point for the rendered tree.
	#
	# The upgrade backend decides which nodes are visible; this view simply mirrors
	# that state. Refreshing means:
	# 1) fetch the latest visible node IDs from UpgradeService
	# 2) remove widgets for nodes no longer visible
	# 3) create any newly-visible node widgets
	# 4) reconfigure existing widgets for current visual state/colors
	# 5) relayout widgets and redraw connection lines
	#
	# Keeping all of that in one function makes later tree-state changes easier to
	# reason about; callers do not need to know whether a given change affects
	# nodes, lines, colors, or all three.
	if not _has_valid_backend():
		clear_tree()
		return

	var next_visible_ids: Array[String] = _service.get_visible_node_ids()
	var next_visible_lookup: Dictionary = {}
	for node_id in next_visible_ids:
		next_visible_lookup[node_id] = true

	# Remove widgets for nodes that are no longer visible.
	var stale_ids: Array[String] = []
	for existing_id_any in _node_widgets_by_id.keys():
		var existing_id := String(existing_id_any)
		if not next_visible_lookup.has(existing_id):
			stale_ids.append(existing_id)

	for stale_id in stale_ids:
		var stale_widget := _node_widgets_by_id.get(stale_id) as UpgradeTreeNodeWidget
		if stale_widget != null and is_instance_valid(stale_widget):
			stale_widget.queue_free()
		_node_widgets_by_id.erase(stale_id)

	# Create/update widgets for visible nodes.
	for node_id in next_visible_ids:
		var widget := _node_widgets_by_id.get(node_id) as UpgradeTreeNodeWidget
		if widget == null or not is_instance_valid(widget):
			widget = UpgradeTreeNodeWidget.new()
			if not widget.node_pressed.is_connected(_on_node_widget_pressed):
				widget.node_pressed.connect(_on_node_widget_pressed)
			if not widget.node_track_requested.is_connected(_on_node_widget_track_requested):
				widget.node_track_requested.connect(_on_node_widget_track_requested)
			if not widget.node_hovered.is_connected(_on_node_widget_hovered):
				widget.node_hovered.connect(_on_node_widget_hovered)
			add_child(widget)
			_node_widgets_by_id[node_id] = widget

		_configure_widget(widget, node_id)

	_visible_node_ids = next_visible_ids
	_relayout_node_widgets()
	queue_redraw()

func _reconfigure_visible_widgets_for_current_size() -> void:
	# Re-applies widget config when the tree view size changes.
	# This is important because node size is derived from the current rendered
	# grid spacing. If we only move widgets on resize, nodes created before the
	# control reached final size can remain stuck at tiny startup dimensions.
	if not _has_valid_backend():
		return

	for node_id_any in _node_widgets_by_id.keys():
		var node_id := String(node_id_any)
		var widget := _node_widgets_by_id.get(node_id) as UpgradeTreeNodeWidget
		if widget == null or not is_instance_valid(widget):
			continue
		_configure_widget(widget, node_id)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		# If the content area changes size, the tree must be relaid out because
		# authored grid positions are mapped into local pixels based on current
		# control size and padding.
		_reconfigure_visible_widgets_for_current_size()
		_relayout_node_widgets()
		queue_redraw()

func _draw() -> void:
	if not _has_valid_backend():
		return

	# We only draw lines between nodes that are currently visible.
	#
	# This mirrors the intended UX:
	# - hidden nodes are absent from view
	# - lines to/from hidden nodes are also absent
	#
	# The backend owns visibility rules; the renderer just enforces that hidden
	# endpoints do not leak structure onto the screen.
	#
	# Connector lines now use the child node's path-state color so incoming lines
	# visually match that node's outline state.
	var visible_lookup: Dictionary = {}
	for node_id in _visible_node_ids:
		visible_lookup[node_id] = true

	for child_id in _visible_node_ids:
		var child_def: Dictionary = _registry.get_node(child_id)
		var child_pos: Vector2 = _grid_anchor_to_local(_registry.get_grid_pos(child_id))
		var child_visual_state: String = _service.get_visual_state(child_id)
		var line_color: Color = _get_node_path_state_color(child_id, child_visual_state)
		var prereqs: Array = child_def.get("prereqs", [])

		for edge_any in prereqs:
			if typeof(edge_any) != TYPE_DICTIONARY:
				continue

			var edge: Dictionary = edge_any
			var parent_id := String(edge.get("from", "")).strip_edges()
			if parent_id == "":
				continue
			if not visible_lookup.has(parent_id):
				continue

			var parent_pos: Vector2 = _grid_anchor_to_local(_registry.get_grid_pos(parent_id))
			draw_line(parent_pos, child_pos, line_color, line_width, true)

func _configure_widget(widget: UpgradeTreeNodeWidget, node_id: String) -> void:
	# Applies the current backend-driven state to a single node widget.
	# Face color is intentionally simpler than the backend visual state:
	# - tracked => purple reminder styling
	# - locked or prereq-ready => locked-face styling
	# - unlocked => unlocked-face styling
	#
	# Outline and connector colors both use the node's current path-state color.
	var node_def: Dictionary = _registry.get_node(node_id)
	var title := String(node_def.get("title", node_id))
	var visual_state: String = _service.get_visual_state(node_id)
	var track_prompt_state: String = _get_track_prompt_state(node_id)
	var fill_color: Color = _get_node_fill_color(node_def, visual_state)
	if track_prompt_state == UpgradeTreeNodeWidget.TRACK_PROMPT_TRACKED:
		fill_color = _get_tracked_node_face_color(node_id)
	var border_color: Color = _get_node_path_state_color(node_id, visual_state)
	var player_tooltip_text: String = _build_player_tooltip_text(node_id, node_def)
	var dev_tooltip_text: String = _build_dev_tooltip_text(node_id, visual_state)
	var should_jiggle_track_prompt := _should_jiggle_track_prompt(node_id, track_prompt_state)

	widget.configure(
		node_id,
		title,
		fill_color,
		border_color,
		_get_effective_node_size(),
		node_fill_ratio,
		node_hover_fill_ratio,
		node_hover_overshoot_fill_ratio,
		player_tooltip_text,
		dev_tooltip_text,
		track_prompt_state,
		should_jiggle_track_prompt
	)

func _get_track_prompt_state(node_id: String) -> String:
	# Mirrors GameState's single tracked id into tooltip-only presentation state.
	if not _is_node_trackable(node_id):
		return UpgradeTreeNodeWidget.TRACK_PROMPT_NONE
	var tracked_id := GameState.get_tracked_upgrade_id()
	if tracked_id == node_id:
		return UpgradeTreeNodeWidget.TRACK_PROMPT_TRACKED
	if tracked_id == "":
		return UpgradeTreeNodeWidget.TRACK_PROMPT_AVAILABLE
	return UpgradeTreeNodeWidget.TRACK_PROMPT_UNAVAILABLE

func _get_tracked_node_face_color(node_id: String) -> Color:
	# Tracked nodes use the shared reminder purple, pulsing only when the node is
	# currently affordable and prerequisite-ready.
	if _service != null and _service.can_unlock(node_id):
		return GameState.get_tracked_upgrade_pulse_color()
	return GameState.tracked_upgrade_purple_color

func _update_tracked_node_face_pulse() -> void:
	# Updates the tracked node's face color every frame without rebuilding the
	# tree, so the affordability pulse stays smooth.
	if not _has_valid_backend():
		return
	var tracked_id := GameState.get_tracked_upgrade_id()
	if tracked_id == "":
		return
	var widget := _node_widgets_by_id.get(tracked_id) as UpgradeTreeNodeWidget
	if widget == null or not is_instance_valid(widget):
		return
	widget.set_face_color(_get_tracked_node_face_color(tracked_id))

func _should_jiggle_track_prompt(node_id: String, track_prompt_state: String) -> bool:
	# The prompt cue only runs on available "Right click to track" prompts for
	# nodes that are not buyable right now. The widget owns the actual looping
	# helper; this view only decides whether the helper should be attached.
	if not _track_prompt_jiggle_armed:
		return false
	if track_prompt_state != UpgradeTreeNodeWidget.TRACK_PROMPT_AVAILABLE:
		return false
	if _service == null:
		return false
	return not _service.can_unlock(node_id)

func _update_track_prompt_jiggle_arm_state(delta: float) -> void:
	# Keeps track-prompt breadcrumbs quiet while an upgrade is tracked. Once the
	# tracked id becomes empty, the timer starts from 0 and re-arms prompts after
	# 90 real seconds. Refreshing the tree rebuilds any open tooltip so the
	# visible not-button can attach its looping jiggle helper immediately.
	if not _has_valid_backend():
		_untracked_prompt_jiggle_elapsed_seconds = 0.0
		return
	if GameState.get_tracked_upgrade_id() != "":
		_untracked_prompt_jiggle_elapsed_seconds = 0.0
		_track_prompt_jiggle_armed = false
		return
	if _track_prompt_jiggle_armed:
		return
	if delta <= 0.0:
		return

	_untracked_prompt_jiggle_elapsed_seconds += delta
	if _untracked_prompt_jiggle_elapsed_seconds < TRACK_PROMPT_JIGGLE_INTERVAL_SECONDS:
		return

	_untracked_prompt_jiggle_elapsed_seconds = fposmod(
		_untracked_prompt_jiggle_elapsed_seconds,
		TRACK_PROMPT_JIGGLE_INTERVAL_SECONDS
	)
	_track_prompt_jiggle_armed = true
	refresh_tree()

func _build_player_tooltip_text(node_id: String, node_def: Dictionary) -> String:
	# Builds the player-facing tooltip body.
	# Order is intentionally:
	# 1) desc
	# 2) cost
	# 3) ranks (only for ranked nodes)
	var lines: Array[String] = []

	var desc := String(node_def.get("desc", "")).strip_edges()
	if desc == "":
		desc = "(No description yet.)"
	lines.append(desc)

	var cost_lines: Array[String] = _build_player_cost_lines(node_id)
	lines.append("")
	if cost_lines.is_empty():
		lines.append("- Free")
	else:
		for cost_line in cost_lines:
			lines.append("- %s" % cost_line)

	var max_unlocks: int = _service.get_max_unlocks(node_id)
	if max_unlocks > 1:
		lines.append("Ranks: %d/%d" % [_service.get_rank(node_id), max_unlocks])

	return "\n".join(lines)

func _build_player_cost_lines(node_id: String) -> Array[String]:
	# Formats the cost block in a player-facing way, using currency formatting
	# for cash and display names for resources.
	var out: Array[String] = []
	var costs: Dictionary = _service.get_node_costs(node_id)

	var cash_cost: int = int(costs.get("cash_cents", 0))
	if cash_cost > 0:
		out.append(GameState.format_money_from_cents(cash_cost))

	var resource_keys: Array[String] = []
	for key_any in costs.keys():
		var cost_key := String(key_any).strip_edges()
		if cost_key == "" or cost_key == "cash_cents":
			continue
		if int(costs.get(cost_key, 0)) <= 0:
			continue
		resource_keys.append(cost_key)
	resource_keys.sort()

	for resource_id in resource_keys:
		var amount: int = int(costs.get(resource_id, 0))
		var display_name: String = resource_id
		if GameState.resource_exists(resource_id):
			display_name = GameState.get_resource_display_name(resource_id)
		out.append("%s x%d" % [display_name, amount])

	return out

func _build_dev_tooltip_text(node_id: String, visual_state: String) -> String:
	# Dev-only tooltip block:
	# - includes raw id
	# - includes authored grid coord in 23-J form
	# - keeps state
	# - intentionally excludes title and desc
	var lines: Array[String] = []
	lines.append("ID: %s" % node_id)
	lines.append("Grid: %s" % _format_grid_coord(node_id))
	lines.append("State: %s" % _pretty_visual_state_name(visual_state))
	return "\n".join(lines)

func _format_grid_coord(node_id: String) -> String:
	var grid_pos: Vector2i = _registry.get_grid_pos(node_id)
	if grid_pos.x < 1 or grid_pos.y < 1:
		return "?"
	var y_letter: String = _registry.grid_index_to_letter(grid_pos.y)
	if y_letter == "":
		return "?"
	return "%d-%s" % [grid_pos.x, y_letter]

func _get_node_title_for_tooltip(node_id: String) -> String:
	if not _registry.has_node(node_id):
		return node_id
	var node_def: Dictionary = _registry.get_node(node_id)
	var title := String(node_def.get("title", "")).strip_edges()
	return title if title != "" else node_id

func _sorted_string_array(source: Array) -> Array[String]:
	var out: Array[String] = []
	for item in source:
		out.append(String(item))
	out.sort()
	return out

func _pretty_visual_state_name(visual_state: String) -> String:
	match visual_state:
		UpgradeService.VIS_UNLOCKED:
			return "Unlocked"
		UpgradeService.VIS_READY:
			return "Prereq Ready"
		UpgradeService.VIS_LOCKED:
			return "Visible Locked"
		_:
			return "Hidden"

func _relayout_node_widgets() -> void:
	# Positions each visible node widget so its center sits on the mapped grid
	# anchor. Widget size is handled separately from line drawing so we can:
	# - draw lines from exact authored anchor points
	# - place buttons centered around those anchors
	#
	# This keeps node-to-line alignment consistent even if widget size changes.
	if not _has_valid_backend():
		return

	var effective_node_size: Vector2 = _get_effective_node_size()

	for node_id_any in _node_widgets_by_id.keys():
		var node_id := String(node_id_any)
		var widget := _node_widgets_by_id.get(node_id) as UpgradeTreeNodeWidget
		if widget == null or not is_instance_valid(widget):
			continue

		widget.custom_minimum_size = effective_node_size
		widget.size = effective_node_size
		var anchor_pos: Vector2 = _grid_anchor_to_local(_registry.get_grid_pos(node_id))
		widget.position = anchor_pos - (effective_node_size * 0.5)

func _grid_anchor_to_local(grid_pos: Vector2i) -> Vector2:
	# Converts authored upgrade-grid coordinates into local pixel positions.
	#
	# Important authored-grid conventions:
	# - the tree is authored on a 42 x 23 logical grid
	# - X is 1-based
	# - Y is A-based in authored data, then parsed to 1-based integer rows
	#
	# The overlay does not pan or zoom. Instead, the entire authored grid is
	# scaled to fit inside this control's current size, with content_padding
	# reserving some breathing room around the edges.
	#
	# Example:
	# - grid (1, 1) maps to the padded top-left anchor
	# - grid (42, 23) maps to the padded bottom-right anchor
	#
	# Node widgets are then centered on these anchor points in _relayout_node_widgets().
	var usable_width: float = size.x - (content_padding.x * 2.0)
	var usable_height: float = size.y - (content_padding.y * 2.0)
	if usable_width < 1.0:
		usable_width = 1.0
	if usable_height < 1.0:
		usable_height = 1.0

	var x_steps: int = maxi(1, UpgradeDefsData.GRID_WIDTH - 1)
	var y_steps: int = maxi(1, UpgradeDefsData.GRID_HEIGHT - 1)

	var step_x: float = usable_width / float(x_steps)
	var step_y: float = usable_height / float(y_steps)

	return Vector2(
		content_padding.x + (float(grid_pos.x - 1) * step_x),
		content_padding.y + (float(grid_pos.y - 1) * step_y)
	)

func _get_effective_node_size() -> Vector2:
	# Computes node size from the actual rendered grid spacing so each node fills
	# most of its authored coordinate region without spilling into adjacent ones.
	#
	# Nodes intentionally occupy 80% of the available x/y step, per current UI
	# direction. This keeps the tree compatible with dense layouts where the old
	# wide text buttons were too large for the grid.
	var usable_width: float = size.x - (content_padding.x * 2.0)
	var usable_height: float = size.y - (content_padding.y * 2.0)
	if usable_width < 1.0:
		usable_width = 1.0
	if usable_height < 1.0:
		usable_height = 1.0

	var x_steps: int = maxi(1, UpgradeDefsData.GRID_WIDTH - 1)
	var y_steps: int = maxi(1, UpgradeDefsData.GRID_HEIGHT - 1)

	var step_x: float = usable_width / float(x_steps)
	var step_y: float = usable_height / float(y_steps)

	var fill_x: float = clampf(node_fill_ratio.x, 0.05, 1.0)
	var fill_y: float = clampf(node_fill_ratio.y, 0.05, 1.0)

	var node_w: float = step_x * fill_x
	var node_h: float = step_y * fill_y

	# Safety floor so startup/layout-order weirdness cannot collapse nodes into
	# sub-pixel dust before the control reaches final size.
	node_w = maxf(node_w, 18.0)
	node_h = maxf(node_h, 18.0)

	return Vector2(node_w, node_h)

func _get_node_fill_color(node_def: Dictionary, visual_state: String) -> Color:
	# Node face color now communicates only one thing:
	# - locked / prereq-ready => grey by default
	# - unlocked => white by default
	#
	# Existing authored overrides are still respected if present.
	var ui: Dictionary = node_def.get("ui", {})

	if visual_state == UpgradeService.VIS_UNLOCKED:
		return _color_override_or(ui.get("color_unlocked", null), DEFAULT_NODE_FACE_UNLOCKED)

	if visual_state == UpgradeService.VIS_READY and typeof(ui.get("color_ready", null)) == TYPE_COLOR:
		return ui.get("color_ready", null)

	return _color_override_or(ui.get("color_locked", null), DEFAULT_NODE_FACE_LOCKED)

func _get_node_path_state_color(node_id: String, visual_state: String) -> Color:
	# Shared state-color helper for a later pass where node outlines and incoming
	# connector lines will communicate unlock path state.
	#
	# Rules:
	# - unlocked => white
	# - no prereqs => affordability decides yellow vs green
	# - optional prereqs present but none unlocked => grey
	# - optional prereqs satisfied => affordability decides yellow vs green
	# - required prereqs (if ever used later): missing => grey, met => affordability color
	if visual_state == UpgradeService.VIS_UNLOCKED:
		return path_unlocked_color

	var prereq_report: Dictionary = _service.get_prereq_report(node_id)
	var required_missing: Array = prereq_report.get("required_missing", [])
	var optional_parent_ids: Array = prereq_report.get("optional_parent_ids", [])
	var optional_any_satisfied: bool = bool(prereq_report.get("optional_any_satisfied", false))

	if required_missing.size() > 0:
		return path_locked_color

	if optional_parent_ids.is_empty():
		return path_affordable_color if _service.is_affordable(node_id) else path_unaffordable_color

	if not optional_any_satisfied:
		return path_locked_color

	return path_affordable_color if _service.is_affordable(node_id) else path_unaffordable_color

func _color_override_or(value, fallback: Color) -> Color:
	if typeof(value) == TYPE_COLOR:
		return value
	return fallback

func _has_valid_backend() -> bool:
	return _registry != null and _service != null and _service.has_registry()

func is_node_trackable(node_id: String) -> bool:
	return _is_node_trackable(node_id)

func start_tracked_node_jiggle(node_id: String) -> void:
	# Presentation bridge used by main.gd: the view owns node widgets, while
	# Main owns the affordability/reminder rules that decide when to jiggle.
	var widget := _node_widgets_by_id.get(node_id) as UpgradeTreeNodeWidget
	if widget == null or not is_instance_valid(widget):
		return
	widget.start_tracking_jiggle()

func stop_tracked_node_jiggle(node_id: String) -> void:
	var widget := _node_widgets_by_id.get(node_id) as UpgradeTreeNodeWidget
	if widget == null or not is_instance_valid(widget):
		return
	widget.stop_tracking_jiggle()

func stop_all_tracked_node_jiggles() -> void:
	for widget_any in _node_widgets_by_id.values():
		var widget := widget_any as UpgradeTreeNodeWidget
		if widget != null and is_instance_valid(widget):
			widget.stop_tracking_jiggle()

func _is_node_trackable(node_id: String) -> bool:
	# Tracking is only offered for visible upgrade nodes that can still receive
	# another rank. Costs and prereqs may be incomplete; tracking is the reminder.
	if not _has_valid_backend():
		return false
	if not _visible_node_ids.has(node_id):
		return false
	if not _registry.has_node(node_id):
		return false
	return not _service.is_maxed(node_id)

func _on_node_widget_pressed(node_id: String) -> void:
	# Bubble the click upward. This view does not decide unlock outcomes; Main
	# forwards the node ID into UpgradeService and then asks the view to refresh.
	emit_signal("node_pressed", node_id)

func _on_node_widget_track_requested(node_id: String) -> void:
	if not _is_node_trackable(node_id):
		return
	emit_signal("node_track_requested", node_id)

func _on_node_widget_hovered(node_id: String) -> void:
	emit_signal("node_hovered", node_id)
