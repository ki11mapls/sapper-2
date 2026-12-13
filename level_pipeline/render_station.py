import bpy,pathlib,sys
s=bpy.context.scene
out=pathlib.Path(__file__).resolve().parent/'output/station_previews'
out.mkdir(parents=True,exist_ok=True)
roof=bpy.data.collections['STATION_ROOF']
south=bpy.data.objects['South facade']
for cam in sorted((o for o in s.objects if o.type=='CAMERA' and o.name.startswith('V2_')),key=lambda o:o.name):
    name=cam.name[3:]
    if '--' in sys.argv and name not in sys.argv[sys.argv.index('--')+1:]: continue
    s.camera=cam
    roof.hide_render=name[:2] in ['01','05','06']
    south.hide_render=name[:2] in ['05','06']
    for o in s.objects:
        if o.name.startswith(('Main leaf','Service leaf')) or o.name in ('Return wall.001','East cable tray'):
            o.hide_render=south.hide_render
    s.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)
roof.hide_render=south.hide_render=False
for o in s.objects:
    if o.name.startswith(('Main leaf','Service leaf')) or o.name in ('Return wall.001','East cable tray'):
        o.hide_render=False



