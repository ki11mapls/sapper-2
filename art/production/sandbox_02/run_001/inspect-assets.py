from pathlib import Path
from PIL import Image
import json, hashlib

root=Path(__file__).resolve().parents[4]
out=Path(__file__).resolve().parent
read=lambda path:json.loads(path.read_text(encoding='utf-8-sig'))
index=read(out/'ready-index.json')
if isinstance(index,dict):index=[index]
rows=[]
placements={}
for entry in index:
    image_path=root/entry['path'].replace('res://','')
    image=Image.open(image_path).convert('RGBA')
    assert list(image.size)==entry['pixels'],entry['key']
    assert hashlib.sha256(image_path.read_bytes()).hexdigest()==entry['sha256']
    alpha=image.getchannel('A')
    binary=alpha.point(lambda x:255 if x>=128 else 0)
    bbox=binary.getbbox()
    warnings=entry['technicalReport'].get('warnings',[])
    row={'key':entry['key'],'revision':entry['revisionId'],'size':list(image.size),
         'bbox_alpha128':bbox,'alpha_minmax':alpha.getextrema(),'partial_alpha_pixels':sum(alpha.histogram()[1:255]),
         'visible_rgb_colors':len({p[:3] for p in image.get_flattened_data() if p[3]>=128}),
         'warnings_en':[w.get('en',str(w)) if isinstance(w,dict) else w for w in warnings]}
    if bbox:
        row['content_size']=[bbox[2]-bbox[0],bbox[3]-bbox[1]]
        row['margins']=[bbox[0],bbox[1],image.width-bbox[2],image.height-bbox[3]]
    seams=entry['technicalReport'].get('seams')
    if seams:
        row['seams']={axis:seams[axis].get('passed') for axis in ('x','y')}
        row['seam_ratio']={axis:seams[axis].get('ratio') for axis in ('x','y')}
    if entry['type']!='surface':row['support_point']=entry['payload']['supportPoint']
    target_height={'pine':170,'broadleaf':170,'bush':34,'reeds':58,'small_debris':14}
    if bbox and entry['key'] in target_height:
        factor=target_height[entry['key']]/(bbox[3]-bbox[1])
        placements[entry['key']]={'pixels_to_world':factor,'target_height':target_height[entry['key']],'bounds':bbox}
    elif bbox and entry['key']=='fallen_log':
        placements[entry['key']]={'pixels_to_world':65/(bbox[2]-bbox[0]),'target_width':65,'bounds':bbox}
    if entry['key'] in placements:
        placements[entry['key']]['support_point']=[entry['payload']['supportPoint'][0],bbox[3]]
    rows.append(row)
(out/'image-checks.json').write_text(json.dumps(rows,indent=2,ensure_ascii=False),encoding='utf-8')
(root/'assets/art_tests/sandbox_02/environment_001/placement-metadata.json').write_text(json.dumps(placements,indent=2),encoding='utf-8')
for r in rows:print(r['key'],r['size'],'bbox',r.get('bbox_alpha128'),'seams',r.get('seams'),'alpha',r['alpha_minmax'])
