extends Control
class_name BoneSlaveAreaDebugOverlay

# Debug-only visualization: strokes a thin red outline around the perimeter of
# every area a bone slave can currently route to. The rects come live from
# BoneSlaveDirector.get_routable_area_rects() (seed, staging, resource, exit,
# crop -- the creature area is excluded since slaves route around it), so the
# outlines track any layout change. Only shown in debug builds; never eats input.

@export var bone_slave_director_path: NodePath

const OUTLINE_COLOR: Color = Color(1.0, 0.0, 0.0, 1.0)
const OUTLINE_WIDTH_PX: float = 1.0

var _bone_slave_director: Node = null

func _ready() -> void:
	_bone_slave_director = get_node_or_null(bone_slave_director_path)
	# Dev aid only: stay invisible and inert in exported release builds.
	visible = OS.is_debug_build()
	# Paint-only overlay: let clicks pass through to the play area beneath it.
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	# Area rects derive from live layout (seed button / crop field / canvas), so
	# repaint each frame to follow any movement.
	if visible:
		queue_redraw()

func _draw() -> void:
	if _bone_slave_director == null or not is_instance_valid(_bone_slave_director):
		return
	if not _bone_slave_director.has_method("get_routable_area_rects"):
		return
	var rects: Variant = _bone_slave_director.call("get_routable_area_rects")
	if not (rects is Array):
		return
	# Convert each area's global rect into this overlay's local space, then stroke
	# its perimeter as an unfilled rectangle.
	var to_local := get_global_transform().affine_inverse()
	for rect in rects:
		if not (rect is Rect2):
			continue
		var local_rect := Rect2(to_local * rect.position, rect.size)
		draw_rect(local_rect, OUTLINE_COLOR, false, OUTLINE_WIDTH_PX)
