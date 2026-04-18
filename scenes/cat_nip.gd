extends "res://scripts/resource_collectible.gd"

# Cat Nip uses the shared collectible-resource logic, just like crumbs/shiny objects.
# This script stays thin on purpose:
# - sets the resource key
# - provides the shared despawn fallback
func _ready() -> void:
	resource_key = GameState.RES_CAT_NIP
	super._ready()

func _get_effective_despawn_seconds() -> float:
	# Reuse the shared resource-collectible despawn tuning so cat nip behaves
	# like the other loose resource pickups by default.
	if despawn_seconds >= 0.0:
		return despawn_seconds
	return GameState.get_resource_collectible_despawn_seconds()
