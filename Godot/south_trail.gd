extends RefCounted

static func clear_lane(land:Node3D)->void:
	for node:MeshInstance3D in land.find_children("*","MeshInstance3D",true,false):
		var p:=node.global_position
		if p.z<90.2 or p.z>102.55 or p.x< -8.8 or p.x> -4.:continue
		if node.name.begins_with("Stream | tumbled") or node.name.begins_with("Valley | far") or node.name.begins_with("Understory"):
			# Retire the obstructing instance before the forest is packed into batches.
			node.get_parent().remove_child(node)
			node.queue_free()
