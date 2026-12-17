extends SubViewport

var _id: StringName


func show_item(id: StringName) -> bool:
	var mount := $Mount as Node3D
	if id == _id:
		return mount.get_child_count() > 0
	_id = id
	for child in mount.get_children():
		mount.remove_child(child)
		child.queue_free()

	var item := ItemDB.get_item(id)
	if item == null:
		return false
	var model := Placeholder.meshes_of(item.hand_scene)
	if model == null:
		model = Placeholder.meshes_of(item.world_scene)
	if model == null:
		return false

	var bounds := Placeholder.mesh_bounds(model)
	mount.rotation_degrees = Vector3(8, -15, 7)
	if bounds.size.z > bounds.size.x:
		mount.rotation_degrees.y += 90
	model.position = -bounds.get_center()
	mount.add_child(model)

	var framed := mount.transform * AABB(-bounds.size * 0.5, bounds.size)
	var camera := $Camera3D as Camera3D
	var aspect := float(size.x) / float(size.y)
	camera.size = maxf(framed.size.y, framed.size.x / aspect) * 1.16
	camera.position.z = maxf(2.0, framed.size.length() * 2.0)
	render_target_update_mode = SubViewport.UPDATE_ONCE
	return true
