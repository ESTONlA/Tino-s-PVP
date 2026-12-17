extends RefCounted

# Street-level candidates distributed across Brookhatten. The collision
# checks below choose a walkable surface and leave room for a standing player.
const SITES := [
	Vector2(9, 56), Vector2(26, 53), Vector2(-32, 54), Vector2(56, 49),
	Vector2(-72, 10), Vector2(10, -22), Vector2(65, -12), Vector2(118, 8),
	Vector2(-115, 59), Vector2(-50, 105), Vector2(5, 120), Vector2(63, 107),
	Vector2(124, 84), Vector2(-77, -56), Vector2(2, -74), Vector2(69, -76),
	Vector2(-99, 125), Vector2(30, 180), Vector2(101, 144), Vector2(145, -45),
]
const NEARBY := [Vector2.ZERO, Vector2(5, 0), Vector2(0, 5), Vector2(-5, 0), Vector2(0, -5)]
const FLOOR_MASK := 1
const OBSTACLE_MASK := 0xffffffff
const PLAYER_CLEARANCE := 3.0
const PREFERRED_DISTANCE := 30.0

var last_spawn: Dictionary = {}


func choose(world: WorldRuntime, peer: int) -> Dictionary:
	var space := world.get_world_3d().direct_space_state
	var others: Array[Vector3] = []
	var excluded: Array[RID] = []
	for node: Node in world.get_tree().get_nodes_in_group(&"player"):
		var player := node as Player
		if player == null:
			continue
		if player.peer_id == peer:
			excluded.append(player.get_rid())
		elif not player.is_dead():
			others.append(player.global_position)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.48
	capsule.height = 1.85
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.shape = capsule
	clearance.exclude = excluded
	clearance.collision_mask = OBSTACLE_MASK
	var best := {}
	var best_rating := -INF
	var previous: Vector3 = last_spawn.get(peer, Vector3.INF)
	var order := SITES.duplicate()
	order.shuffle()
	for site: Vector2 in order:
		for offset: Vector2 in NEARBY:
			var at := site + offset
			var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, 3.8, at.y), Vector3(at.x, -0.5, at.y), FLOOR_MASK)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or hit.normal.y < 0.78:
				continue
			var pos: Vector3 = hit.position
			clearance.transform.origin = pos + Vector3.UP * 1.02
			if not space.intersect_shape(clearance, 1).is_empty():
				continue
			var distance := INF
			for other: Vector3 in others:
				distance = minf(distance, pos.distance_to(other))
			if distance < PLAYER_CLEARANCE:
				continue
			var rating := minf(distance, PREFERRED_DISTANCE)
			if pos.distance_to(previous) < 14.0:
				rating -= 12.0
			if rating > best_rating:
				best_rating = rating
				best = {"pos": pos + Vector3.UP * 0.18, "yaw": randf_range(-PI, PI), "why": &"arena"}
			break
	if not best.is_empty():
		last_spawn[peer] = best.pos
	return best
