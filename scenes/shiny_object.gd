extends "res://scripts/resource_collectible.gd"

# Shiny Objects use the shared collectible-resource logic, just like crumbs.
# This script stays thin on purpose:
# - sets the resource key
# - provides a sensible runtime despawn fallback
func _ready() -> void:
	resource_key = GameState.RES_SHINY_OBJECTS
	super._ready()

func _get_effective_despawn_seconds() -> float:
	# Reuse the shared resource-collectible despawn tuning so shiny objects and
	# other future animal-drop pickups can all use the same authored timer.
	if despawn_seconds >= 0.0:
		return despawn_seconds
	return GameState.get_resource_collectible_despawn_seconds()
