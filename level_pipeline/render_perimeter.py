import bpy,pathlib,sys
s=bpy.context.scene
out=pathlib.Path(__file__).resolve().parent/'output/world_previews'
out.mkdir(parents=True,exist_ok=True)
for cam in sorted((o for o in s.objects if o.type=='CAMERA' and o.name.startswith('V3_')),key=lambda o:o.name):
    name=cam.name[3:]
    if '--' in sys.argv and name not in sys.argv[sys.argv.index('--')+1:]: continue
    s.camera=cam
    s.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)

