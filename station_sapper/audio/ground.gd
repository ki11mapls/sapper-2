extends RefCounted

# physics.gd builds Watershed from this mesh's faces in surface/index order.
var terrain: MeshInstance3D
var faces := PackedInt32Array()
var vertices := PackedVector3Array()
var colors := PackedColorArray()

func _init(level):
	terrain = level.get_node("Environment/Terrain").find_children("*","MeshInstance3D",true,false)[0]
	for s in terrain.mesh.get_surface_count():
		var arrays := terrain.mesh.surface_get_arrays(s)
		var base := vertices.size()
		vertices.append_array(arrays[Mesh.ARRAY_VERTEX])
		colors.append_array(arrays[Mesh.ARRAY_COLOR])
		if arrays[Mesh.ARRAY_INDEX] == null:
			for i in range(base,vertices.size()):
				faces.append(i)
		elif base == 0:
			faces = arrays[Mesh.ARRAY_INDEX]
		else:
			for i in arrays[Mesh.ARRAY_INDEX]:
				faces.append(base+i)

func classify(hit: Dictionary) -> String:
	if hit.is_empty():
		return ""
	var body: StaticBody3D = hit.collider
	var shape := body.shape_owner_get_owner(body.shape_find_owner(hit.shape))
	var label := str(shape.name)
	if label.begins_with("Outcrops"):
		return "gravel"
	if label != "Watershed":
		return "concrete"
	var p: Vector3 = hit.position
	# River.glb is at -0.52. Bank colliders normally keep the player on shore.
	if p.y <= -.52 and p.x >= 98 and p.z >= -63:
		return "water"
	if p.y < .45:
		return "mud"
	var offset: int = hit.face_index * 3
	if offset < 0 or offset+2 >= faces.size():
		return "dirt"
	var a := faces[offset]
	var b := faces[offset+1]
	var c := faces[offset+2]
	var weights := Geometry3D.get_triangle_barycentric_coords(terrain.to_local(p), vertices[a],vertices[b],vertices[c])
	# Match the palette and rut masks in ground.gdshader without sampling textures.
	var color := colors[a]*weights.x + colors[b]*weights.y + colors[c]*weights.z
	var green := pow(color.g,1.0/2.2)
	var ratio := pow(color.r,1.0/2.2)/maxf(green,.01)
	if hit.normal.y < .8 or (ratio > 1.17 and green < .51 and green > .30):
		return "gravel"
	return "grass" if ratio < 1.09 else "dirt"
