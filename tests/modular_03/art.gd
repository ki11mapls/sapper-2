extends RefCounted
const ROOT="res://assets/art_tests/modular_03/"
static var cache: Dictionary={}
static var region_data: Dictionary={}
static var box_cache: Dictionary={}
static func texture(sheet: String, cell: int, columns: int, index: int) -> Texture2D:
	var key=sheet+str(index)
	if not cache.has(key):
		if region_data.is_empty():region_data=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"regions.json"))
		var result=AtlasTexture.new()
		result.atlas=load(ROOT+sheet+".png")
		var r: Array=region_data[sheet][index]
		result.region=Rect2(r[0],r[1],r[2],r[3])
		cache[key]=result
	return cache[key]
static func bounds(texture: Texture2D) -> Rect2:
	var key=texture.get_instance_id()
	if not box_cache.has(key):box_cache[key]=Rect2(texture.get_image().get_used_rect())
	return box_cache[key]
static func export_cells() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT+"cells"))
	var entries: Array=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json"))
	var count=0
	for e in entries:
		for i in range(e.frames.size()):
			var image=texture(e.key,e.cell,e.columns,i).get_image()
			image.save_png(ROOT+"cells/"+e.key+"_"+e.frames[i]+".png")
			count+=1
	print("EXPORTED_CELLS ",count)
