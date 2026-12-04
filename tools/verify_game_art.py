from pathlib import Path
import hashlib,json
root=Path.cwd();base=root/'assets/game_art'
result={'source':'assets/art_tests/modular_03/cells','integration':'main dugout and swamp scenes','files':[]}
for target in sorted(base.glob('*.png')):
    source=root/'assets/art_tests/modular_03/cells'/target.name
    digest=hashlib.sha256(target.read_bytes()).hexdigest()
    assert digest==hashlib.sha256(source.read_bytes()).hexdigest()
    result['files'].append({'path':target.relative_to(root).as_posix(),'source':source.relative_to(root).as_posix(),'sha256':digest})
assert len(result['files'])==37
(base/'provenance.json').write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding='utf8')
print('37 production PNG verified against Modular 03 source')
