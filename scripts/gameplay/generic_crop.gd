extends ColorRect
class_name GenericCrop

# Temporary crop visual. Capacity and prey reservations are tracked by
# CropField plot state; this actor only reflects the crop type color.

@export var capacity: int = 5
@export var crop_type_id: String = GameState.CROP_TYPE_WHEAT

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(14.0, 58.0)
	if size == Vector2.ZERO:
		size = custom_minimum_size
	_apply_crop_type_visual()

func set_crop_type_id(new_crop_type_id: String) -> void:
	crop_type_id = GameState.normalize_crop_type_id(new_crop_type_id)
	_apply_crop_type_visual()

func get_crop_type_id() -> String:
	return GameState.normalize_crop_type_id(crop_type_id)

func _apply_crop_type_visual() -> void:
	color = GameState.get_crop_color(crop_type_id)
