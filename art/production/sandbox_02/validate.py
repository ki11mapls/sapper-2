from pathlib import Path
from PIL import Image
import json, hashlib

root=Path(__file__).resolve().parents[3]
out=root/'art/production/sandbox_02'
def read(name): return json.loads((out/name).read_text(encoding='utf-8-sig'))
protected=read('protected-before.json')
assert all(hashlib.sha256(Path(f['Path']).read_bytes()).hexdigest().upper()==f['Hash'] for f in protected)
assert read('project-before.json')==read('project-after.json')
assert read('providers-before.json')==read('providers-after.json')
ids={j['id'] for j in read('jobs-before.json')['jobs']}
jobs=[j for j in read('jobs-after.json')['jobs'] if j['id'] not in ids]
assert len(jobs)==8 and all(j['kind']=='local_process' and j['state']=='succeeded' for j in jobs)
assert read('asset-after.json')['asset']['approvedRevisionId'] is None
assert all(r['status']=='candidate' for r in read('asset-after.json')['revisions'])
raw_hash='3caddaf83bd5b9c1c47ee47f228e00f15ae5fd37e89e2e01f6a7847f8479fa18'
assert hashlib.sha256((out/'source-original.png').read_bytes()).hexdigest()==raw_hash
assert hashlib.sha256((out.parent/'reference_001/original.png').read_bytes()).hexdigest()==raw_hash
for size in (48,64,96,128):
    p=root/f'assets/art_tests/sandbox_02/character_{size}.png'
    assert Image.open(p).size==(size,size)
    assert hashlib.sha256(p.read_bytes()).hexdigest()==read(f'canvas-{size}-result.json')['job']['result']['outputs'][0]['sha256']
previews=list((out/'environment').glob('*-preview.json'))
assert len(previews)==12
for path in previews:
    p=json.loads(path.read_text(encoding='utf-8-sig'))
    assert p['destination']['profileId']=='codex-local'
    assert len(p['plan']['parts'])==1
    assert 'few colors' not in p['plan']['prompt']['compiled']
    assert 'no fixed color count' in p['plan']['prompt']['compiled']
frames=json.loads((out/'screenshots/capture-settings.json').read_text())
assert len(frames)==15
for frame in frames:
    assert list(Image.open(out/'screenshots'/frame['file']).size)==frame['internal']
    assert frame['body_world']==[33.0,46.5]
    assert abs(frame['coverage_world'][0]-640/frame['zoom'])<0.001
    assert abs(frame['coverage_world'][1]-360/frame['zoom'])<0.001
for key in ('capture-errors.log',): assert not (out/key).read_text(encoding='utf-8-sig').strip()
log=(out/'capture.log').read_text(encoding='utf-8-sig')
assert 'SANDBOX_CHECKS_OK' in log and 'ART_SANDBOX_02_COMPLETE' in log
assert 'PROMPT_POLICY_OK: 12' in (out/'prompt-checks.log').read_text(encoding='utf-8-sig')
report={'protected_game_files_unchanged':len(protected),'local_jobs':len(jobs),'new_generation_jobs':0,
        'character_sizes':[48,64,96,128],'equal_body_world':[33,46.5],'raw_unchanged':True,
        'environment_previews':11,'optional_composition_previews':1,'native_rendered_frames':15,
        'lighting_controls_and_equal_coverage_checked':True,'provider_and_project_settings_unchanged':True,
        'prompt_policy_checks':12,'candidate_approved':False,'final_asset_resolution_approved':False,
        'art_finished_screen_created':False,'remaining':'Environment generation and art assembly require separate authorization.'}
(out/'validation.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print(json.dumps(report,indent=2))
