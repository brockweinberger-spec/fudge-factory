extends "res://scripts/resource_collectible.gd"

# Viscera uses the shared collectible-resource pickup, wallet, and despawn rules.
func _ready() -> void:
	resource_key = GameState.RES_VISCERA
	super._ready()

func _get_effective_despawn_seconds() -> float:
	if despawn_seconds >= 0.0:
		return despawn_seconds
	return GameState.get_resource_collectible_despawn_seconds()
