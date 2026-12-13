import bpy,pathlib,sys
s=bpy.context.scene
out=pathlib.Path(__file__).resolve().parent/'output/previews'
out.mkdir(parents=True,exist_ok=True)
for cam in sorted((o for o in s.objects if o.type=='CAMERA'),key=lambda o:o.name):
    if '--' in sys.argv and cam.name not in sys.argv[sys.argv.index('--')+1:]: continue
    s.camera=cam
    s.render.filepath=str(out/(cam.name+'.png'))
    roof=bpy.data.collections['Roof']
    original=roof.hide_render
    try:
        roof.hide_render=cam.name=='06_station'
        bpy.ops.render.render(write_still=True)
    finally:
        roof.hide_render=original


