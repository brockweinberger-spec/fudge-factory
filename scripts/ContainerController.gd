extends ColorRect
class_name ContainerController

var capacity: int = 0
var held_count: int = 0

@onready var count_label: Label = $CountLabel

func _ready() -> void:
	# This container is not meant to eat mouse input; drag/drop logic will query its rect.
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Keep the overlaid x/y count readable even when contained fudge is drawn
	# above the container body. We use an absolute z-index so this label stays
	# on top regardless of the container's own z_index or child-relative draw order.
	count_label.z_as_relative = false
	count_label.z_index = 100

	# Give the count text a small outline + shadow so it remains readable over
	# both the container body and any fudge pieces beneath it.
	count_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	count_label.add_theme_constant_override("outline_size", 2)
	count_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	count_label.add_theme_constant_override("shadow_offset_x", 1)
	count_label.add_theme_constant_override("shadow_offset_y", 1)

	_apply_active_def()
	set_held_count(held_count)
	
func refresh_from_state() -> void:
	size = custom_minimum_size
	set_held_count(held_count)

func _apply_active_def() -> void:
	# The old container gameplay loop is disconnected. Keep this legacy script
	# self-contained so archived scenes can still load without GameState data.
	capacity = 0

func _update_label() -> void:
	count_label.text = str(held_count) + "/" + str(capacity)

# We'll call this later when fudges get added/removed.
func set_held_count(new_count: int) -> void:
	held_count = max(0, new_count)
	_update_label()

# Small helper so outside systems don't need to know the internal field names.
func get_capacity() -> int:
	return capacity

# Real-state query used by Main when deciding whether a fudge can be accepted.
func can_accept_more() -> bool:
	return held_count < capacity
