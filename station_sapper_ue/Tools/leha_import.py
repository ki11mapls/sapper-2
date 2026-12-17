"""Blender glTF -> Unreal via Interchange. Only touch a new Cast subtree, never shared MSPresets."""
import unreal as u,json,re,sys
from pathlib import Path
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
src=root/'Art/Parallel48/Cast'
assert (root/'Saved/Parallel48/BeforeLeha/Content/Station/Valley.umap').is_file()
cmd=u.SystemLibrary.get_command_line()
dest='/Game/Station/Cast'
aa=u.EditorAssetLibrary
lib=u.MaterialEditingLibrary
at=u.AssetToolsHelpers.get_asset_tools()
def get(path):
 o=aa.load_asset(path)
 assert o,path
 return o
def save(obj):assert aa.save_loaded_asset(obj,False),obj.get_path_name()
def create(path,cls,factory):
 directory,name=path.rsplit('/',1)
 return get(path) if aa.does_asset_exist(path) else at.create_asset(name,directory,cls,factory())
def bring(file,to):
 t=u.AssetImportTask()
 t.filename=str(file);t.destination_path=to;t.automated=True;t.save=True
 at.import_asset_tasks([t])
 u.log('CAST IN '+file.stem+' '+str(len(t.imported_object_paths)))
def material(k,d,files):
 mat=create(d+'/M_'+k,u.Material,u.MaterialFactoryNew)
 lib.delete_all_material_expressions(mat)
 mat.set_editor_property('used_with_nanite' if k=='Bukhanka' else 'used_with_skeletal_mesh',True)
 def node(cls,x,y,**kwargs):
  a=lib.create_material_expression(mat,cls,x,y)
  for n,v in kwargs.items():a.set_editor_property(n,v)
  return a
 def link(a,b,output=''):
  assert lib.connect_material_property(a,output,getattr(u.MaterialProperty,'MP_'+b)),b
 for i,(tag,prop) in enumerate([('BaseColor','BASE_COLOR'),('Normal','NORMAL'),('Metallic','METALLIC'),('Roughness','ROUGHNESS')]):
  if tag not in files:continue
  t=files[tag];t.modify()
  t.set_editor_property('srgb',tag=='BaseColor')
  if tag=='Normal':
   t.set_editor_property('compression_settings',u.TextureCompressionSettings.TC_NORMALMAP)
   t.set_editor_property('flip_green_channel',True)
  if tag in ('Metallic','Roughness'):t.set_editor_property('compression_settings',u.TextureCompressionSettings.TC_MASKS)
  save(t)
  typ={'BaseColor':'COLOR','Normal':'NORMAL'}.get(tag,'MASKS')
  a=node(u.MaterialExpressionTextureSample,-760,i*295-350,texture=t,sampler_type=getattr(u.MaterialSamplerType,'SAMPLERTYPE_'+typ))
  link(a,prop,'R' if typ=='MASKS' else 'RGB')
 if 'Roughness' not in files:link(node(u.MaterialExpressionConstant,-480,200,r=.79),'ROUGHNESS')
 link(node(u.MaterialExpressionConstant,-380,65,r=.31),'SPECULAR')
 lib.recompile_material(mat);save(mat);return mat
configs={}
for k in ('Bukhanka','Alexey_Medic','Bato','Watchman','Andrey'):
 d=dest+'/'+k
 existing=aa.list_assets(d,True,False) if aa.does_directory_exist(d) else []
 if not any('/StaticMeshes/' in s or '/SkeletalMeshes/' in s for s in existing):bring(src/k/(k+'.glb'),d)
 for tex in sorted((src/k).glob('*.png')):
  if not aa.does_asset_exist(d+'/Maps/'+tex.stem):bring(tex,d+'/Maps')
 objs=[get(p) for p in aa.list_assets(d,True,False)]
 pack={}
 for o in objs:pack.setdefault(o.get_class().get_name(),[]).append(o.get_path_name())
 configs[k]=pack
 u.log('CAST PACK '+k+' '+str([(key,len(v)) for key,v in pack.items()])+' '+str([x.split('.')[-1] for x in pack.get('AnimSequence',[])]))
 (src/'Assets.json').write_text(json.dumps(configs,indent=2))
if '-CastFinish' in cmd:
 for k,pack in configs.items():
  d=dest+'/'+k
  maps={f.split('_')[-1].split('.')[0]:get(f) for f in pack['Texture2D']}
  assert len(maps)==(1 if k=='Watchman' else 4),maps
  mat=material(k,d,maps)
  if k=='Bukhanka':
   mesh=get(pack['StaticMesh'][0])
   mesh.modify()
   mesh.set_material(0,mat)
   u.log('CAST VAN BOUNDS '+str(mesh.get_bounds().box_extent))
  else:
   mesh=get(pack['SkeletalMesh'][0])
   mats=list(mesh.get_editor_property('materials'))
   assert len(mats)==1,mats
   mats[0].set_editor_property('material_interface',mat)
   mesh.set_editor_property('materials',mats)
   assert len(pack['AnimSequence'])==(9 if k=='Andrey' else 1)
   if k=='Andrey':
    destBP=d+'/ABP_Andrey'
    if aa.does_asset_exist(destBP):graph=get(destBP)
    else:
     factory=u.AnimBlueprintFactory()
     factory.set_editor_property('target_skeleton',get(pack['Skeleton'][0]))
     graph=at.create_asset('ABP_Andrey',d,u.AnimBlueprint,factory)
    assert u.StationMode.setup_locomotion(graph)
    save(graph)
  save(mesh)
  u.log('CAST READY '+mesh.get_path_name())
u.log('CAST COMPLETE')
