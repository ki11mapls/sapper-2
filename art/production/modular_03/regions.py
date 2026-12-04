from pathlib import Path
from PIL import Image
import json
p=Path(__file__).resolve().parent
root=p.parents[2]
manifest=json.loads((p/'manifest.json').read_text())
all_regions={}
for e in manifest:
 f=root/f'assets/art_tests/modular_03/{e["key"]}.png'
 if not f.exists():continue
 im=Image.open(f).convert('RGBA');a=im.getchannel('A'); bbox=a.point(lambda n:255 if n>=128 else 0).getbbox()
 x0,y0,x1,y1=bbox if e['key']!='terrain' else (0,0,*im.size)
 def cuts(start,end,n,axis):
  result=[start]
  for i in range(1,n):
   target=start+(end-start)*i/n
   radius=(end-start)/n*.22
   options=range(max(result[-1]+1,int(target-radius)),min(end,int(target+radius)+1))
   def weight(t):
    strip=a.crop((t,y0,t+1,y1) if axis=='x' else (x0,t,x1,t+1))
    return sum(v>=128 for v in strip.get_flattened_data()),abs(t-target)
   result.append(min(options,key=weight) if e['key']!='terrain' else round(target))
  return result+[end]
 xs=cuts(x0,x1,e['columns'],'x');ys=cuts(y0,y1,e['rows'],'y')
 rects=[]
 for row in range(e['rows']):
  for col in range(e['columns']):
   rects.append([xs[col],ys[row],xs[col+1]-xs[col],ys[row+1]-ys[row]])
 all_regions[e['key']]=rects
(root/'assets/art_tests/modular_03/regions.json').write_text(json.dumps(all_regions,indent=2))
print('Regions:',', '.join(all_regions))
