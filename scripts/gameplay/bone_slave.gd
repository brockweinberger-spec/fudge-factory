extends ColorRect
class_name BoneSlave

# Local visual/state shell for one bone slave. BoneSlaveDirector owns routing,
# assignment, and resource pickup policy so this actor stays simple.

@onready var body_sprite: TextureRect = get_node_or_null("BodySprite") as TextureRect
@onready var state_label: Label = get_node_or_null("StateLabel") as Label

# Director-read state. Keeping these simple properties on the actor makes the
# movement/pickup loop inspectable in the scene tree without moving policy here.
var state: String = "idle"
var pickup_elapsed_seconds: float = 0.0
var wander_retarget_remaining_seconds: float = 0.0
var route_waypoints: Array[Vector2] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update_state_label()

func set_state(new_state: String) -> void:
	var clean_state := String(new_state).strip_edges().to_lower()
	if clean_state == "":
		clean_state = "idle"
	if state == clean_state:
		return
	state = clean_state
	_update_state_label()

func set_route_waypoints(waypoints: Array[Vector2]) -> void:
	route_waypoints = waypoints.duplicate()

func clear_route_waypoints() -> void:
	route_waypoints.clear()

func has_route_waypoints() -> bool:
	return not route_waypoints.is_empty()

func peek_route_waypoint() -> Vector2:
	if route_waypoints.is_empty():
		return global_position
	return route_waypoints[0]

func pop_route_waypoint() -> void:
	if route_waypoints.is_empty():
		return
	route_waypoints.remove_at(0)

func reset_pickup_elapsed() -> void:
	pickup_elapsed_seconds = 0.0

func add_pickup_elapsed(delta: float) -> void:
	pickup_elapsed_seconds += maxf(0.0, delta)

func update_facing_from_motion(motion: Vector2) -> void:
	if body_sprite == null or not is_instance_valid(body_sprite):
		return
	if absf(motion.x) <= 0.001:
		return
	# The copied worker silhouette faces left by default.
	body_sprite.flip_h = motion.x > 0.0

func _update_state_label() -> void:
	if state_label == null or not is_instance_valid(state_label):
		return
	state_label.text = "BONE SLAVE\n%s" % state.to_upper()
