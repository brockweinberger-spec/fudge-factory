extends ColorRect

signal drag_started(fudge: Control)
signal drag_released(fudge: Control)

const TEMP_FUDGE_TEXTURE_DIR := "res://assets/fudge"
const TEMP_FUDGE_TEXTURE_CHILD := "FudgeTexture"
const SUPPORTED_TEMP_FUDGE_EXTENSIONS := ["png", "webp", "jpg", "jpeg"]

# Authored typed-fudge metadata.
# Main reads these fields through the helpers below so gameplay can branch on:
# - which variant this node represents
# - how many regular-fudge units it is worth
# - which animal systems may interact with it directly
@export var fudge_type_id: String = GameState.FUDGE_TYPE_REGULAR
@export var fudge_value_in_fudges: int = 1
@export var allow_wild_rat_target: bool = true
@export var allow_minion_transport: bool = true
@export var allow_minion_eat: bool = true

var _is_dragging: bool = false
var _drag_offset: Vector2 = Vector2.ZERO
var _is_contained: bool = false
var _is_carried: bool = false
var _carrier: Control = null
var _carry_anchor_offset: Vector2 = Vector2.ZERO
var _fallback_color: Color = Color.WHITE

# Drag gating: require a short hold (and/or small movement) before we "pick up"
const HOLD_TO_DRAG_SECONDS: float = 0.18
const MOVE_TO_DRAG_PX: float = 6.0
var _pending_drag: bool = false
var _pending_started_ms: int = 0
var _press_mouse_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	# We need to receive mouse input for dragging.
	mouse_filter = Control.MOUSE_FILTER_STOP
	_fallback_color = color
	_apply_temp_test_texture()
	set_process(false) # only process while pending/dragging

func _apply_temp_test_texture() -> void:
	# Reuses the first temp art file in res://assets/fudge for every fudge subtype
	# so regular/super/mega can all share one quick test graphic.
	var texture: Texture2D = _load_temp_test_texture()
	if texture == null:
		color = _fallback_color
		return

	var texture_rect := get_node_or_null(TEMP_FUDGE_TEXTURE_CHILD) as TextureRect
	if texture_rect == null:
		texture_rect = TextureRect.new()
		texture_rect.name = TEMP_FUDGE_TEXTURE_CHILD
		texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_rect.anchors_preset = Control.PRESET_FULL_RECT
		texture_rect.offset_left = 0.0
		texture_rect.offset_top = 0.0
		texture_rect.offset_right = 0.0
		texture_rect.offset_bottom = 0.0
		texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture_rect.stretch_mode = TextureRect.STRETCH_SCALE
		add_child(texture_rect)

	texture_rect.texture = texture
	color = Color(1, 1, 1, 0)

func _load_temp_test_texture() -> Texture2D:
	var directory := DirAccess.open(TEMP_FUDGE_TEXTURE_DIR)
	if directory == null:
		return null

	var image_files: Array[String] = []
	for file_name in directory.get_files():
		var extension := file_name.get_extension().to_lower()
		if SUPPORTED_TEMP_FUDGE_EXTENSIONS.has(extension):
			image_files.append(file_name)
	if image_files.is_empty():
		return null

	image_files.sort()
	var texture_path := "%s/%s" % [TEMP_FUDGE_TEXTURE_DIR, image_files[0]]
	return load(texture_path) as Texture2D
	
func _gui_input(event: InputEvent) -> void:
	if _is_contained or _is_carried:
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_pending_drag()
		else:
			# Release might not arrive here if the mouse leaves the Control,
			# but if it does, handle it.
			_finish_if_needed()

func _process(_delta: float) -> void:
	# Global release detection (works even if mouse is no longer over the Control)
	var left_down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if (_pending_drag or _is_dragging) and not left_down:
		_finish_if_needed()
		return

	if _pending_drag:
		var now_ms := Time.get_ticks_msec()
		var held_s := float(now_ms - _pending_started_ms) / 1000.0
		var moved := get_global_mouse_position().distance_to(_press_mouse_pos)
		if held_s >= HOLD_TO_DRAG_SECONDS or moved >= MOVE_TO_DRAG_PX:
			_start_drag()
		return

	if _is_dragging:
		global_position = get_global_mouse_position() - _drag_offset

func _begin_pending_drag() -> void:
	if _is_dragging or _is_carried:
		return
	_pending_drag = true
	_pending_started_ms = Time.get_ticks_msec()
	_press_mouse_pos = get_global_mouse_position()
	_drag_offset = _press_mouse_pos - global_position
	set_process(true)

func _start_drag() -> void:
	if _is_contained or _is_carried:
		_pending_drag = false
		set_process(false)
		return
	_pending_drag = false
	_is_dragging = true
	drag_started.emit(self)

func _finish_if_needed() -> void:
	# Called when mouse is released (either via _gui_input or global check)
	if _is_dragging:
		_is_dragging = false
		set_process(false)
		drag_released.emit(self)
	elif _pending_drag:
		# Released before hold/move threshold: treat as a click (no pickup)
		_pending_drag = false
		set_process(false)

# Called by Main when this fudge is accepted into the container.
# This removes normal feeding-area interaction for the contained instance:
# - no dragging
# - no mouse interaction
func mark_as_contained() -> void:
	_is_contained = true
	_is_carried = false
	_carrier = null
	_carry_anchor_offset = Vector2.ZERO
	_pending_drag = false
	_is_dragging = false
	set_process(false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	
# Called by Main when a contained fudge is spilled back out of the container
# and should behave like normal feeding-area fudge again.
func release_from_container_to_feeding_area() -> void:
	_is_contained = false
	_pending_drag = false
	_is_dragging = false
	set_process(false)
	mouse_filter = Control.MOUSE_FILTER_STOP

# Called by Main when an animal begins carrying this fudge.
# Carried is a distinct state from:
# - dragging (player-controlled)
# - contained (container-owned)
#
# While carried:
# - player drag input is disabled
# - the current carrier reference is stored
# - the captured carry-anchor offset is stored for later positioning
# - Main will treat this fudge as non-landed world state
#   (not a normal feeding-area occupant, not a passive self-bounce target)
# - the fudge may later either:
#   - be released back into the feeding area, or
#   - be accepted into the active container
func mark_as_carried(carrier: Control, carry_anchor_offset: Vector2) -> void:
	_is_carried = true
	_carrier = carrier
	_carry_anchor_offset = carry_anchor_offset
	_pending_drag = false
	_is_dragging = false
	set_process(false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

# Called by Main when this fudge stops being carried and returns to normal
# feeding-area ownership.
func release_from_carrier() -> void:
	_is_carried = false
	_carrier = null
	_carry_anchor_offset = Vector2.ZERO
	_pending_drag = false
	_is_dragging = false
	set_process(false)
	mouse_filter = Control.MOUSE_FILTER_STOP

# Simple query helper so Main can branch contained-vs-loose behavior without guessing.
func is_contained() -> bool:
	return _is_contained

func is_carried() -> bool:
	return _is_carried

func get_carrier() -> Control:
	return _carrier

func get_carry_anchor_offset() -> Vector2:
	return _carry_anchor_offset

func get_fudge_type_id() -> String:
	# Exposes the authored runtime fudge category so gameplay systems can branch
	# on behavior without inferring rules from scene names or size.
	return String(fudge_type_id).strip_edges().to_lower()

func get_fudge_value_in_fudges() -> int:
	# Returns how many regular-fudge units this node currently represents.
	return maxi(1, fudge_value_in_fudges)

func can_wild_rat_target() -> bool:
	return allow_wild_rat_target

func can_minion_transport() -> bool:
	return allow_minion_transport

func can_minion_eat() -> bool:
	return allow_minion_eat
