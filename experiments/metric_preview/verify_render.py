from pathlib import Path
import json,hashlib
import numpy as np
from PIL import Image
root=Path(__file__).resolve().parents[2]
frames=root/'build/metric-marsh'
def frame(name):return np.asarray(Image.open(frames/(name+'.png')).convert('RGB'),dtype=np.int16)
def changed(a,b):
    mask=np.max(np.abs(frame(a)-frame(b)),axis=2)>5
    mask[:65]=False;mask[680:]=False
    return int(mask.sum())
daynight=changed('paint_day','paint_night')
torch=changed('paint_night','paint_flashlight')
self_shadow=changed('torch_caster','torch_clear')
world_shadow=changed('torch_clear','torch_world_no_shadow')
print('Pixels affected: day/night=%d, flashlight=%d, self-shadow=%d, world-shadow=%d'%(daynight,torch,self_shadow,world_shadow))
assert daynight>100000
assert torch>1000
assert self_shadow<25
assert world_shadow>30
runtime=json.loads((frames/'runtime.json').read_text())
assets=root/'experiments/reference_layout'
model_report=json.loads((assets/'runtime_layout.json').read_text())
assert runtime['collisions']==model_report['collision_meshes'] and runtime['batches']<30 and runtime['player_grounded']
assert runtime['triangles']<6000
assert runtime['primitives']==model_report['primitive_collisions'] and runtime['terrain_collisions']==1
assert runtime['artwork']==model_report['artwork']=='art/6vcr_v01.png'
assert runtime['model']==model_report['model']=='cleared_environment.glb'
assert runtime['camera']==model_report['camera']=='cleared_camera.json'
for name,key in [('artwork','artwork_sha256'),('model','geometry_sha256'),('camera','camera_sha256')]:
    assert hashlib.sha256((assets/model_report[name]).read_bytes()).hexdigest()==model_report[key]
camera=json.loads((assets/model_report['camera']).read_text())
assert abs(runtime['fov']-camera['vertical_fov_degrees'])<.001
position=[row[3] for row in camera['godot_camera_world_rows'][:3]]
assert max(abs(a-b) for a,b in zip(runtime['camera_position'],position))<.001
log=(frames/'render.log').read_text('utf8')
assert 'METRIC_RENDERED' in log and 'SCRIPT ERROR' not in log and '\nERROR:' not in log
print('METRIC_RENDER: latest artwork, camera, geometry and lighting checks passed')
