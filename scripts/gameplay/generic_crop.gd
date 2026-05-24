extends ColorRect
class_name GenericCrop

@export var capacity: int = 5

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(14.0, 58.0)
	if size == Vector2.ZERO:
		size = custom_minimum_size
