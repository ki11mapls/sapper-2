class_name GameArt
extends RefCounted
const ROOT="res://assets/game_art/"
static var cache: Dictionary={}
static var boxes: Dictionary={}
static var manifest: Dictionary={}

static func texture(sheet: String, _cell: int, _columns: int, index: int) -> Texture2D:
	if manifest.is_empty():
		for entry in JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json")):
			manifest[entry.key]=entry.frames
	var key=sheet+"_"+str(manifest[sheet][index])
	if not cache.has(key): cache[key]=load(ROOT+key+".png")
	return cache[key]

static func bounds(image: Texture2D) -> Rect2:
	var key=image.get_instance_id()
	if not boxes.has(key): boxes[key]=Rect2(image.get_image().get_used_rect())
	return boxes[key]
