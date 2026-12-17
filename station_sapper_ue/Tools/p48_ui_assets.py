import unreal as u
from pathlib import Path
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_saved_dir()))/'Parallel48/UIStudio'
db=u.EditorAssetLibrary
dest='/Game/Station/UI48'
tasks=[]
for path in sorted([*root.glob('View_*.png'),*root.glob('*.wav')]):
    t=u.AssetImportTask()
    for k,v in dict(filename=str(path),destination_path=dest,automated=True,replace_existing=True,save=False).items():t.set_editor_property(k,v)
    tasks.append(t)
u.AssetToolsHelpers.get_asset_tools().import_asset_tasks(tasks)
for t in tasks:
    (obj,)=t.get_objects()
    if isinstance(obj,u.Texture2D):
        obj.set_editor_property('compression_settings',u.TextureCompressionSettings.TC_EDITOR_ICON)
        obj.set_editor_property('srgb',True)
        obj.set_editor_property('never_stream',True)
        obj.set_editor_property('lod_group',u.TextureGroup.TEXTUREGROUP_UI)
    else:
        assert isinstance(obj,u.SoundWave)
        obj.set_editor_property("looping",False)
    assert db.save_loaded_asset(obj,False)
    u.log("P48 studio "+obj.get_path_name())
assert len(tasks)==13
