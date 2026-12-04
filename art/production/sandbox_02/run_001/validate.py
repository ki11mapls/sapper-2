from pathlib import Path
from PIL import Image
import json, hashlib

out=Path(__file__).resolve().parent
root=out.parents[3]
read=lambda n:json.loads((out/n).read_text(encoding='utf-8-sig'))
index=read('batch-index.json');ready=read('ready-index.json')
assert len(index)==11 and len(ready)==11
baseline=read('jobs-before.json');before={j['id'] for j in baseline['jobs']}
new=[j for j in read('jobs-after.json')['jobs'] if j['id'] not in before]
assert len(new)==11 and {j['id'] for j in new}=={a['jobId'] for a in index}
assert all(j['kind']=='generation' and j['state']=='succeeded' and j['summary']['submissions']==1 for j in new)
assert all(j['request']['plan']['providerProfileId']=='codex-local' for j in new)
assert read('project-before.json')==read('project-after.json')
assert read('providers-before.json')==read('providers-after.json')
protected=json.loads((out.parent/'protected-before.json').read_text(encoding='utf-8-sig'))
assert all(hashlib.sha256(Path(p['Path']).read_bytes()).hexdigest().upper()==p['Hash'] for p in protected)
for entry in ready:
    detail=read(f"{entry['key']}-detail.json")
    assert detail['asset']['approvedRevisionId'] is None
    assert all(r['status']=='candidate' for r in detail['revisions'])
    original=out/'raw'/f"{entry['key']}.png"
    raw=next(f for r in detail['revisions'] if r['id']==entry['revisionId'] for f in r['files'] if f['role']=='raw')
    assert hashlib.sha256(original.read_bytes()).hexdigest()==raw['sha256']
    png=root/entry['path'].replace('res://','')
    assert hashlib.sha256(png.read_bytes()).hexdigest()==entry['sha256']
    assert list(Image.open(png).size)==entry['pixels']
checks=read('image-checks.json')
assert all(c['seams']=={'x':True,'y':True} for c in checks if 'seams' in c)
assert not (out/'capture-errors.log').read_text(encoding='utf-8-sig').strip()
assert not (out/'gallery-errors.log').read_text(encoding='utf-8-sig').strip()
assert 'GENERATED_ART_ASSEMBLY_COMPLETE' in (out/'capture.log').read_text(encoding='utf-8-sig')
assert 'ENVIRONMENT_GALLERY_CAPTURED' in (out/'gallery.log').read_text(encoding='utf-8-sig')
for name in ['art_screen_clean','assembled_1280','camera_125_clean','lighting_readable']:
    assert Image.open(out/'screenshots'/f'{name}.png').size==(1280,720)
assert Image.open(out/'screenshots/assembled_640.png').size==(640,360)
cost=sum(c['amount'] for j in new for c in j['summary']['cost'] if c['unit']=='generations')
report={'generated_assets':11,'submissions':11,'reported_cost':{'amount':cost,'unit':'generations'},
        'optional_composition_generated':False,'raw_files_sha256_verified':11,'normalized_files_sha256_verified':11,
        'all_revisions_candidate':True,'auto_approval':False,'surface_seams_passed_axes':['x','y'],
        'godot_assembly_rendered':True,'gallery_rendered':True,'protected_game_files_unchanged':len(protected),
        'provider_settings_unchanged':True,'final_art_approval':False}
(out/'validation.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print(json.dumps(report,indent=2))
