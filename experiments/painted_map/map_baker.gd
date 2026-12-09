extends "res://experiments/hybrid_3d/baker.gd"
## The illustration is read-only input. Only technical maps are rendered.
const ART_DIRECTORY = "res://experiments/painted_map/art/"
var provenance_path = ""

func _init() -> void:
	directory = "res://experiments/painted_map/passes/"
	var active: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ART_DIRECTORY+"active.json"))
	artwork_path = ART_DIRECTORY+active.asset
	provenance_path = ART_DIRECTORY+active.provenance
	bake_color = false
	var image = Image.load_from_file(artwork_path)
	resolution = image.get_size()
	coverage = Vector2(24,24.0*resolution.y/resolution.x)

func geometry_signature() -> String:
	return FileAccess.get_sha256("res://experiments/painted_map/layout.json")+FileAccess.get_sha256("res://experiments/painted_map/proxy_world.gd")+FileAccess.get_sha256("res://experiments/hybrid_3d/technical_pass.gdshader")

func cache_available() -> bool:
	if not super.cache_available(): return false
	var metadata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(directory+"camera.json"))
	return metadata.get("geometry_signature","") == geometry_signature() and metadata.get("artwork","") == artwork_path and Vector2i(metadata.resolution[0],metadata.resolution[1]) == resolution

func bake(app: Node3D) -> bool:
	if not await super.bake(app): return false
	var metadata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(directory+"camera.json"))
	metadata.geometry_signature = geometry_signature()
	var file = FileAccess.open(directory+"camera.json",FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(metadata,"\t"))
	file.close()
	return true
