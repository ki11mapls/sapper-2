"""Original deterministic pixel art. Standard library only, no downloaded assets."""
import random
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
rng = random.Random(1701)

def png(path, width, height, pixels):
    def chunk(tag, data):
        return struct.pack('!I', len(data)) + tag + data + struct.pack('!I', zlib.crc32(tag + data))
    raw = b''.join(b'\0' + bytes(pixels[y * width * 4:(y + 1) * width * 4]) for y in range(height))
    path.write_bytes(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('!2I5B', width, height, 8, 6, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))

W, H = 256, 64
pixels = [0] * (W * H * 4)
def dot(x, y, color):
    if 0 <= x < W and 0 <= y < H:
        pixels[(y * W + x) * 4:(y * W + x) * 4 + 4] = (*color[:3], color[3] if len(color) > 3 else 255)
def rect(x,y,w,h,c):
    for yy in range(y,y+h):
        for xx in range(x,x+w): dot(xx,yy,c)

colors = [(58,65,48),(94,83,60),(76,78,68),(46,58,43),(60,57,48),(43,48,44),(58,65,48),(58,65,48)]
for tile, color in enumerate(colors):
    ox = tile*32
    rect(ox,0,32,32,color)
    for _ in range(165):
        x,y = rng.randrange(32),rng.randrange(32)
        shade = rng.choice([-12,-8,7,10])
        dot(ox+x,y,tuple(max(0,v+shade) for v in color))
    if tile == 1:
        for x in (4,23):
            for y in range(32):
                rect(ox+x,y,3,1,(72,66,50))
                if y%5 == 0: rect(ox+x,y,4,1,(111,99,70))
    if tile == 2:
        rect(ox,3,32,25,(42,46,43))
        for y in range(3,27,7):
            for x in range(-5 if y%2 else 0,32,12):
                rect(max(ox,ox+x),y,min(11,32-max(0,x)),5,(90,91,78))
        rect(ox,1,32,3,(114,111,93))
        rect(ox,28,32,4,(28,32,29))
        rect(ox+7,7,3,2,(126,121,96))
    if tile in (3,6):
        for _ in range(18 if tile==3 else 5):
            x,y=rng.randrange(2,30),rng.randrange(5,30)
            rect(ox+x,y-4,1,5,(89,98,60))
            rect(ox+x-1,y-2,3,1,(61,81,48))
    if tile == 4:
        for y in range(5,28):
            for x in range(3,29):
                d=((x-16)/13)**2+((y-16)/10)**2
                if d<1: dot(ox+x,y,(28,33,30) if d<.65 else (84,79,59))
    if tile == 5:
        for _ in range(12):
            x,y=rng.randrange(3,27),rng.randrange(3,27)
            rect(ox+x,y,5,3,(102,99,83));rect(ox+x,y+3,5,1,(27,31,28))
    if tile == 7:
        for y in (8,18):
            for x in range(0,32,10):
                rect(ox+x,y,9,7,(104,96,65));rect(ox+x+1,y+1,7,2,(133,121,82));rect(ox+x,y+7,9,2,(40,43,33))

# Eight 32x32 character frames: four directions, idle and step.
for direction in range(4):
    for step in range(2):
        ox=(direction*2+step)*32; oy=32
        for y in range(26,30):
            for x in range(7,26):
                if ((x-16)/10)**2+((y-28)/3)**2<1: dot(ox+x,oy+y,(19,25,22,150))
        rect(ox+10,oy+21+step,5,7-step,(31,36,32));rect(ox+18,oy+21-step,5,7,(31,36,32))
        rect(ox+10,oy+28,6,2,(17,22,21));rect(ox+18,oy+27,6,2,(17,22,21))
        rect(ox+8,oy+12,17,12,(64,76,51));rect(ox+11,oy+13,11,10,(91,101,63))
        rect(ox+6,oy+14,4,9,(49,63,45));rect(ox+24,oy+14,3,8,(49,63,45))
        rect(ox+11,oy+14,4,4,(116,120,76));rect(ox+17,oy+14,4,4,(107,110,67))
        rect(ox+11,oy+20,10,2,(38,45,33));rect(ox+18,oy+21,3,4,(99,89,61))
        rect(ox+12,oy+5,10,9,(167,147,104));rect(ox+10,oy+3,13,7,(79,96,61))
        rect(ox+12,oy+2,9,2,(118,131,82));rect(ox+9,oy+9,15,2,(40,54,39))
        if direction == 0: rect(ox+12,oy+11,10,2,(28,39,34))
        if direction == 1: rect(ox+20,oy+10,4,3,(183,158,111))
        if direction == 2: rect(ox+11,oy+9,11,5,(61,78,50));rect(ox+12,oy+15,9,7,(44,58,42))
        if direction == 3: rect(ox+9,oy+10,4,3,(183,158,111))
        rect(ox+25 if direction!=3 else ox+4,oy+18,3,5,(64,140,125))

png(ROOT/'assets'/'atlas.png',W,H,pixels)
print('Created original 256x64 RGBA atlas: 8 terrain + 8 player frames')
