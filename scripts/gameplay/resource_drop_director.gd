extends RefCounted
class_name ResourceDropDirector

var _collectible_scenes_by_resource: Dictionary = {}

func clear() -> void:
	_collectible_scenes_by_resource.clear()

func register_resource_variant_scene(resource_key: String, resource_variant_id: String, scene: PackedScene) -> void:
	# Records which collectible scene represents one resource/variant pairing.
	# Main still owns world placement and registration; this director owns the
	# resource-drop catalog so creature/prey/crop systems can share one lookup.
	if resource_key == "":
		return
	var clean_variant: String = GameState.normalize_resource_variant_id(resource_variant_id)
	if not _collectible_scenes_by_resource.has(resource_key):
		_collectible_scenes_by_resource[resource_key] = {}
	(_collectible_scenes_by_resource[resource_key] as Dictionary)[clean_variant] = scene

func get_collectible_scene(resource_key: String, resource_variant_id: String = GameState.RESOURCE_VARIANT_BASE) -> PackedScene:
	var resource_scenes: Variant = _collectible_scenes_by_resource.get(resource_key, {})
	if not (resource_scenes is Dictionary):
		return null

	var variant_scenes: Dictionary = resource_scenes
	var clean_variant: String = GameState.normalize_resource_variant_id(resource_variant_id)
	var scene_to_spawn := variant_scenes.get(clean_variant, null) as PackedScene
	if scene_to_spawn != null:
		return scene_to_spawn
	return variant_scenes.get(GameState.RESOURCE_VARIANT_BASE, null) as PackedScene

func instantiate_collectible(resource_key: String, resource_variant_id: String = GameState.RESOURCE_VARIANT_BASE) -> Control:
	var scene_to_spawn := get_collectible_scene(resource_key, resource_variant_id)
	if scene_to_spawn == null:
		return null
	var collectible_ctrl := scene_to_spawn.instantiate() as Control
	if collectible_ctrl == null:
		return null
	configure_collectible_instance(collectible_ctrl, resource_key, resource_variant_id)
	return collectible_ctrl

func configure_collectible_instance(
	collectible_ctrl: Control,
	resource_key: String,
	resource_variant_id: String
) -> void:
	if collectible_ctrl == null or not is_instance_valid(collectible_ctrl):
		return
	if collectible_ctrl.get("resource_key") != null:
		collectible_ctrl.set("resource_key", resource_key)
	if collectible_ctrl.get("collect_amount") != null:
		collectible_ctrl.set("collect_amount", GameState.get_resource_variant_collect_amount(resource_variant_id))

func get_collectible_size(resource_key: String, resource_variant_id: String = GameState.RESOURCE_VARIANT_BASE) -> Vector2:
	# Instances one preview control long enough to read its authored footprint.
	# Resource-drop spawners use this before creating a row or grouped burst.
	var preview := instantiate_collectible(resource_key, resource_variant_id)
	if preview == null:
		return Vector2(18.0, 18.0)

	var collectible_size: Vector2 = Vector2(18.0, 18.0)
	if preview.size != Vector2.ZERO:
		collectible_size = preview.size
	elif preview.custom_minimum_size != Vector2.ZERO:
		collectible_size = preview.custom_minimum_size
	preview.queue_free()
	return collectible_size
