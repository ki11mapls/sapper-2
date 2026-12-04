from pathlib import Path
from PIL import Image
import json, hashlib

root=Path(__file__).resolve().parents[3]
metadata={'source':'original raw candidate 001, 1254x1254','world_height':46.5,'world_width':33.0,'status':'unapproved_resolution_experiment','variants':[]}
for size in (48,64,96,128):
    path=root/f'assets/art_tests/sandbox_02/character_{size}.png'
    im=Image.open(path).convert('RGBA');assert im.size==(size,size)
    alpha=im.getchannel('A');mask=alpha.point(lambda x:255 if x>=128 else 0)
    x0,y0,x1,y1=mask.getbbox()
    row=mask.crop((x0,y1-1,x1,y1)).getbbox()
    pivot=[x0+(row[0]+row[2])/2,y1]
    scale=46.5/(y1-y0)
    metadata['variants'].append({'size':size,'path':f'res://assets/art_tests/sandbox_02/character_{size}.png',
        'opaque_bbox_exclusive':[x0,y0,x1,y1],'pivot':pivot,'scale_for_equal_body':scale,
        'scale_xy_for_equal_body':[33.0/(x1-x0),scale],
        'visible_world_size':[33.0,46.5],'partial_alpha_pixels':sum(alpha.histogram()[1:255]),
        'visible_rgb_colors':len({p[:3] for p in im.get_flattened_data() if p[3]>=128}),
        'sha256':hashlib.sha256(path.read_bytes()).hexdigest()})
output=root/'assets/art_tests/sandbox_02/character-metadata.json'
output.write_text(json.dumps(metadata,indent=2),encoding='utf-8')
(root/'art/production/sandbox_02/character-measurements.json').write_text(json.dumps(metadata,indent=2),encoding='utf-8')
print(json.dumps(metadata,indent=2))
