from pathlib import Path
import unreal as u
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
assert (root/'Saved/Parallel48/BeforeTurn.umap').is_file()
aa=u.EditorAssetLibrary
files=aa.list_assets('/Game/Station/Cast/Bukhanka/Maps',False,False)
assert len(files)==4
for k in files:
 t=aa.load_asset(k)
 assert isinstance(t,u.Texture2D)
 t.set_editor_property('never_stream',True)
 assert aa.save_loaded_asset(t,False)
 u.log('CAST loaded '+t.get_name())
