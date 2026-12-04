from pathlib import Path
from PIL import Image
import json

root=Path(__file__).resolve().parent
source=Image.open(root.parent/'reference_001/sapper_48.png').convert('RGBA')
visible=[p[:3] for p in source.get_flattened_data() if p[3]]
strip=Image.new('RGB',(len(visible),1));strip.putdata(visible)
palettes={}
for count in (16,24):
    q=strip.quantize(colors=count,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE)
    pal=q.getpalette()
    palettes[f'adaptive_{count}']=['#%02X%02X%02X'%tuple(pal[i*3:i*3+3]) for _,i in sorted(q.getcolors(),reverse=True)]
palettes['directed_16']=['#1A1A17','#2E3328','#4A5541','#7A6A53','#9C8F7A','#C3B99F','#8B3A36','#D46A4F',
                         '#25291F','#3C4332','#5C6349','#655B45','#86785F','#ABA084','#4C4F43','#747664']
(root/'palettes.json').write_text(json.dumps(palettes,indent=2),encoding='utf-8')
print(json.dumps(palettes))
