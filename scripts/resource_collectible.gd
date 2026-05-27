extends ColorRect

# Generic collectible settings:
# - resource_key: which resource this pickup grants when collected
# - collect_amount: how many units are granted per successful collection
# - despawn_seconds: override timer duration; -1 asks the subclass/base fallback
@export var resource_key: String = ""
@export var collect_amount: int = 1
@export var despawn_seconds: float = -1.0

@onready var despawn_timer: Timer = $DespawnTimer

var _collected: bool = false
var _shake_tween: Tween = null

func _ready() -> void:
	# Ensure this Control actually receives mouse input.
	mouse_filter = Control.MOUSE_FILTER_STOP

	var seconds := _get_effective_despawn_seconds()

	despawn_timer.one_shot = true
	despawn_timer.wait_time = seconds
	despawn_timer.timeout.connect(_on_despawn_timeout)
	despawn_timer.start()

func _gui_input(event: InputEvent) -> void:
	if _collected:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			try_collect()

func _on_despawn_timeout() -> void:
	queue_free()

func _get_effective_despawn_seconds() -> float:
	# Returns the live despawn duration this collectible should use.
	# Subclasses can override this if they want a resource-specific fallback.
	if despawn_seconds >= 0.0:
		return despawn_seconds
	return 1.0

func can_collect() -> bool:
	# Returns true if this collectible can currently be picked up.
	# This is kept separate so click-collection and bone-slave collection can
	# ask the same question without duplicating wallet-cap logic.
	if _collected:
		return false
	if collect_amount <= 0:
		return false
	if resource_key == "":
		return false
	if not GameState.resource_exists(resource_key):
		return false
	return GameState.can_add_resource_amount(resource_key, collect_amount)

func try_collect() -> bool:
	# Attempts to collect this pickup into the appropriate resource wallet.
	# Returns true on success, false on rejection/failure.
	#
	# Bone slaves call this same path so wallet caps, auto-sell, and UI signals
	# stay centralized with click collection.
	if _collected:
		return false
	if collect_amount <= 0:
		return false
	if resource_key == "":
		return false
	if not GameState.resource_exists(resource_key):
		return false
	if not GameState.can_add_resource_amount(resource_key, collect_amount):
		_play_wallet_full_shake()
		return false

	_collected = true
	GameState.add_resource(resource_key, collect_amount)
	queue_free()
	return true

func _play_wallet_full_shake() -> void:
	# Small feedback shake used when the player clicks a collectible but the
	# resource wallet is already full, so collection is rejected.
	if _shake_tween != null:
		_shake_tween.kill()

	var start_pos := position
	_shake_tween = create_tween()
	_shake_tween.tween_property(self, "position", start_pos + Vector2(-4, 0), 0.04)
	_shake_tween.tween_property(self, "position", start_pos + Vector2(4, 0), 0.04)
	_shake_tween.tween_property(self, "position", start_pos + Vector2(-3, 0), 0.03)
	_shake_tween.tween_property(self, "position", start_pos, 0.03)
