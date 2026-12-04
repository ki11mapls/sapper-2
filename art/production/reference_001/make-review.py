"""Review layouts only. Sprite processing and scaled assets come from Pixel Studio."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
from collections import Counter, deque
import json, hashlib, math

ROOT = Path(__file__).resolve().parent
FONT_PATH = 'C:/Windows/Fonts/segoeui.ttf'
def font(size=19): return ImageFont.truetype(FONT_PATH, size)
def label(image, xy, text, size=19, color='#D5D5C9'):
    ImageDraw.Draw(image).text(xy, text, font=font(size), fill=color)
def checker(size, cell=12):
    im = Image.new('RGBA', size, '#363A38')
    d = ImageDraw.Draw(im)
    for y in range(0,size[1],cell):
        for x in range(0,size[0],cell):
            if (x//cell+y//cell)%2: d.rectangle((x,y,x+cell-1,y+cell-1),fill='#464A48')
    return im
def save(im, name): im.convert('RGB').save(ROOT/name)
def stats(im):
    rgba=im.convert('RGBA'); a=rgba.getchannel('A'); pixels=list(rgba.get_flattened_data())
    visible=[(x,y) for y in range(im.height) for x in range(im.width) if rgba.getpixel((x,y))[3]]
    remaining=set(visible); components=[]
    while remaining:
        p=remaining.pop(); todo=[p]; count=0
        while todo:
            x,y=todo.pop(); count+=1
            for q in ((x-1,y),(x+1,y),(x,y-1),(x,y+1)):
                if q in remaining: remaining.remove(q); todo.append(q)
        components.append(count)
    bbox=a.getbbox()
    return {'size':list(im.size),'mode':im.mode,'alpha_values':sorted(set(a.get_flattened_data())),
            'partial_alpha_pixels':sum(0<p[3]<255 for p in pixels),'bbox_exclusive':bbox,
            'visible_pixels':len(visible),'visible_colors':len({p[:3] for p in pixels if p[3]}),
            'alpha_centroid':[round(sum(p[k] for p in visible)/len(visible),2) for k in (0,1)] if visible else None,
            'components_4_connected':sorted(components,reverse=True),
            'margins_ltrb':[bbox[0],bbox[1],im.width-bbox[2],im.height-bbox[3]] if bbox else None}

raw=Image.open(ROOT/'original.png').convert('RGBA')
sprite=Image.open(ROOT/'sapper_48.png').convert('RGBA')
assert sprite.size==(48,48)
revision=json.loads((ROOT/'asset-result.json').read_text(encoding='utf-8-sig'))['revisions'][0]
pivot=revision['payload']['groundOrigin']
scaled={n:Image.open(ROOT/f'sapper_{n}x.png').convert('RGBA') for n in (1,4,8)}
for n,im in scaled.items():
    assert im.size==(48*n,48*n)
    assert im.tobytes()==sprite.resize(im.size,Image.Resampling.NEAREST).tobytes(), 'Studio preview must be exact nearest'
report={'original':stats(raw),'processed':stats(sprite),'pivot':pivot,
        'pixel_grid':'48x48; 4x and 8x verified against exact nearest replication',
        'raw_sha256':hashlib.sha256((ROOT/'original.png').read_bytes()).hexdigest(),
        'processed_sha256':hashlib.sha256((ROOT/'sapper_48.png').read_bytes()).hexdigest()}
(ROOT/'image-checks.json').write_text(json.dumps(report,indent=2),encoding='utf-8')

board=Image.new('RGBA',(1040,620),'#202522')
label(board,(24,14),'BUSHWHACKER / Кандидат 001 — оригинал и обработка',26)
label(board,(24,56),f'RAW / {raw.width}×{raw.height} / файл сохранён без изменений')
label(board,(544,56),'Pixel Studio / 48×48 / показ 8×, nearest')
left=checker((472,472)); right=checker((472,472))
factor=min(448/raw.width,448/raw.height)
display=raw.resize((round(raw.width*factor),round(raw.height*factor)),Image.Resampling.NEAREST)
left.alpha_composite(display,((472-display.width)//2,(472-display.height)//2))
right.alpha_composite(scaled[8],(44,44))
board.alpha_composite(left,(24,96));board.alpha_composite(right,(544,96))
label(board,(24,580),'RAW уменьшен только для показа; художественное утверждение ещё не выполнено.',17)
save(board,'comparison.png')

board=Image.new('RGBA',(880,530),'#202522')
label(board,(24,16),'BUSHWHACKER / Масштабы без интерполяции',25)
for n,x in ((1,30),(4,160),(8,440)):
    label(board,(x,66),f'{n}× / {48*n}×{48*n}')
    patch=checker((48*n,48*n),max(4,n*2));patch.alpha_composite(scaled[n])
    board.alpha_composite(patch,(x,110))
label(board,(24,500),'Все увеличения выполнены локальным процессором Pixel Studio (Nearest).',17)
save(board,'scales.png')

surfaces=[('Серый нейтральный','#6B6D64'),('Тёмная трава','#2E3328'),('Мокрая земля','#51483C'),
          ('Болотная вода','#303D3A'),('Старая древесина','#665A48'),('Светлый нейтральный','#B3AF9D')]
board=Image.new('RGBA',(924,660),'#202522')
label(board,(20,12),'Читаемость на нейтральных поверхностях / 4×',25)
for i,(title,color) in enumerate(surfaces):
    x=20+(i%3)*302;y=62+(i//3)*290
    patch=Image.new('RGBA',(282,224),color);patch.alpha_composite(scaled[4],(45,16))
    board.alpha_composite(patch,(x,y));label(board,(x,y+232),title,18);label(board,(x,y+256),color,15)
label(board,(20,638),'Плоские тестовые цвета; освещение игрового шейдера здесь не применяется.',16)
save(board,'surfaces.png')

board=Image.new('RGBA',(900,520),'#202522')
label(board,(20,12),'Пиксельная сетка и якорь / диагностический вид',25)
patch=checker((384,384),16);patch.alpha_composite(scaled[8]);d=ImageDraw.Draw(patch)
for t in range(0,385,8):
    d.line((t,0,t,383),fill=(160,170,160,50));d.line((0,t,383,t),fill=(160,170,160,50))
px,py=pivot[0]*8,pivot[1]*8
d.line((px-12,py,px+12,py),fill='#FF6AD5',width=2);d.line((px,py-12,px,py+12),fill='#FF6AD5',width=2)
board.alpha_composite(patch,(20,70))
label(board,(430,80),f'Автоматический pivot: {tuple(pivot)}',22)
label(board,(430,120),'Розовый крест — метаданные Pixel Studio.',17)
label(board,(430,155),'Проверить соответствие центру корпуса.',18)
label(board,(430,195),f"BBox: {report['processed']['bbox_exclusive']}",18)
label(board,(430,230),f"Центроид alpha: {report['processed']['alpha_centroid']}",18)
label(board,(430,265),f"Цветов: {report['processed']['visible_colors']}",18)
label(board,(430,300),f"Частичная alpha: {report['processed']['partial_alpha_pixels']} px",18)
label(board,(20,477),'Сетка и крест добавлены только на диагностический лист; PNG спрайта не изменён.',17)
save(board,'grid-pivot.png')
print(json.dumps(report,indent=2))
