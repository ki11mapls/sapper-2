"""Export accepted v3 by ownership. No writes to the source blend or Godot wrapper."""
import bpy, pathlib, json, struct, collections
root=pathlib.Path(__file__).resolve().parent
dst=root.parent/'old_pumping_station'/'generated'
dst.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.open_mainfile(filepath=str(root/'output/old_pumping_station_v3.blend'))
scene=bpy.context.scene
groups=collections.defaultdict(list)
routes={'Grove':'Vegetation','Scale':'Vehicles','Outcrops':'Rocks','Terraces':'Terraces','Ruins':'Ruins',
 'STATION_STRUCTURE':'Structure','STATION_ROOF':'Roof','STATION_YARD':'Yard',
 'STATION_PUMPS':'Pumps','STATION_PIPEWORK':'Pipework','STATION_PROPS':'Props',
 'STATION_INTERIOR':'Interior','STATION_OPERATOR_ROOM':'OperatorRoom',
 'STATION_ELECTRICAL':'Electrical','STATION_FENCE':'Fence'}
for o in sorted(scene.objects,key=lambda o:o.name):
    if o.type!='MESH':continue
    group=o.users_collection[0].name
    if group=='Scale reference' or (group=='Scale' and o.name.split('.')[0] in ('Leg','Arm','Jacket','Head')):continue
    if group=='Terrain':part='Terrain' if o.name=='Watershed' else 'River'
    elif group in ('BUFFER_ZONE','BACKGROUND_ZONE'):
        part='Buffer' if group=='BUFFER_ZONE' else 'Background'
        if o.name.startswith('Woodland'):part+='Forest'
        if o.name.startswith('River'):part+='Water'
    elif group=='PLAYABLE_ZONE':part='Vehicles'
    elif group=='STATION_INTERACTIVE_PLACEHOLDERS':
        part='Doors' if o.name.startswith(('Main leaf','Service leaf','Gate leaf','Internal door','Store shutter')) else 'Equipment'
    else:part=routes[group]
    mat=o.matrix_world.copy()
    o.parent=None
    o.matrix_world=mat
    o['source_collection']=group
    o['source_name']=o.name
    groups[part].append(o)
bpy.context.view_layer.update()
for key,objects in groups.items():
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:o.select_set(True)
    path=dst/(key+'.glb')
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,
        export_yup=True,export_extras=True,export_cameras=False,export_lights=False,
        export_animations=False,export_apply=True,export_vertex_color='MATERIAL')
    data=path.read_bytes()
    g=json.loads(data[20:20+struct.unpack_from('<I',data,12)[0]])
    for m in g['meshes']:
        if m['name'].startswith(('Watershed','Valley')):
            assert all('COLOR_0' in p['attributes'] for p in m['primitives'])
    print('EXPORTED',key,len(objects))
def coords(o):
    x,y,z=o.matrix_world.translation
    return f'Vector3({x:.7f}, {z:.7f}, {-y:.7f})'
markers=['[gd_scene format=3]','[node name="GameplayMarkers" type="Node3D"]']
for o in sorted(bpy.data.collections['Markers'].objects,key=lambda o:o.name):
    markers.append(f'[node name="{o.name}" type="Marker3D" parent="."]\nposition = {coords(o)}')
assert len(markers)==16
(dst/'markers.tscn').write_text('\n\n'.join(markers)+'\n',encoding='utf8')

