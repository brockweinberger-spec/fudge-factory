extends "res://scripts/resource_collectible.gd"

# Cheese Crumbs are one specific use of the shared collectible-resource logic.
# This script stays thin on purpose: it sets crumb-specific defaults/fallbacks
# while the reusable collection behavior lives in resource_collectible.gd.
func _ready() -> void:
	resource_key = GameState.RES_CHEESE_CRUMBS
	super._ready()

func _get_effective_despawn_seconds() -> float:
	# For Cheese Crumbs, -1 means "use the shared resource-collectible despawn
	# tuning value" from GameState.
	if despawn_seconds >= 0.0:
		return despawn_seconds
	return GameState.get_resource_collectible_despawn_seconds()
