"""SAPPER 0.2 authored pixel resources; no external libraries or assets."""
import math
import random
import struct
import zlib
from pathlib import Path

random.seed(402)
W,H=512,192
pixels=[0]*(W*H*4)
def dot(x,y,c):
    x,y=int(x),int(y)
    if 0<=x<W and 0<=y<H:
        pixels[(y*W+x)*4:(y*W+x)*4+4]=[*c[:3],c[3] if len(c)>3 else 255]
def rect(x,y,w,h,c):
    for yy in range(int(y),int(y+h)):
        for xx in range(int(x),int(x+w)): dot(xx,yy,c)
def ellipse(x,y,rx,ry,c):
    for yy in range(int(y-ry),int(y+ry+1)):
        for xx in range(int(x-rx),int(x+rx+1)):
            if ((xx-x)/rx)**2+((yy-y)/ry)**2<=1: dot(xx,yy,c)
def line(x,y,xx,yy,c):
    n=int(max(abs(xx-x),abs(yy-y)))+1
    for i in range(n): dot(x+(xx-x)*i/n,y+(yy-y)*i/n,c)

palette=[(47,54,41),(69,61,44),(42,59,57),(54,62,47),(63,60,47),(48,42,32),(73,66,47),(64,65,56)]
for tile in range(16):
    ox=tile*32;c=palette[tile%8]
    rect(ox,0,32,32,c)
    for _ in range(180):
        x,y=random.randrange(32),random.randrange(32);s=random.choice([-12,-8,6,9])
        dot(ox+x,y,tuple(max(0,v+s) for v in c))
    if tile%8==2:
        for _ in range(8):
            x,y=random.randrange(27),random.randrange(31);line(ox+x,y,ox+x+4,y,(70,82,72))
    if tile%8 in (5,6):
        for y in range(0,32,8):
            line(ox,y,ox+31,y,(27,31,24));line(ox+2,y+2,ox+28,y+2,(91,76,51))
        for _ in range(8):
            x,y=random.randrange(32),random.randrange(32);line(ox+x,y,ox+min(x+7,31),y,(44,43,32))
    if tile%8==3:
        for _ in range(10):
            x,y=random.randrange(3,29),random.randrange(7,30);line(ox+x,y,ox+x-2,y-5,(84,87,53))

for frame in range(4):
    ox=frame*32
    line(ox+11,60,ox+11,36,(165,152,113))
    for yy in range(37,47):
        for xx in range(12,25):
            wave=int(math.sin((xx-12)/4+frame*1.57)*1.5)
            dot(ox+xx,yy+wave,(175,131,84) if yy%3 else (195,156,108))
    rect(ox+10,60,4,2,(59,57,38))

for prop in range(16):
    x=(prop%8)*64;y=64+(prop//8)*64
    if prop in (0,1):
        ellipse(x+32,y+56,25,6,(15,25,21,130));rect(x+29,y+31,7,28,(52,46,34))
        line(x+31,y+33,x+31,y+58,(95,82,54))
        if prop==0:
            for cy,rx in [(19,12),(28,19),(38,24),(46,28)]:
                for dy in range(-10,6):
                    half=int(rx*(dy+11)/17)
                    rect(x+32-half,y+cy+dy,half*2,1,(31+dy//3,46+dy//2,35+dy//3))
            for _ in range(130):
                xx,yy=random.randrange(10,55),random.randrange(17,48)
                if pixels[((y+yy)*W+x+xx)*4+3]: dot(x+xx,y+yy,(54,66,44))
        else:
            for dx,dy in [(-18,-29),(20,-34),(-12,-44),(9,-50)]:
                line(x+32,y+43,x+32+dx,y+43+dy,(81,77,57))
                line(x+32+dx,y+43+dy,x+29+dx,y+36+dy,(65,64,47))
    if prop==2:
        for _ in range(30):
            xx=random.randrange(9,56);yy=random.randrange(40,61);h=random.randrange(17,45)
            line(x+xx,y+yy,x+xx-4,y+yy-h,(102,100,65));rect(x+xx-5,y+yy-h,3,7,(75,61,41))
    if prop==3:
        rect(x+6,y+28,51,25,(32,37,32));rect(x+10,y+23,43,24,(76,73,49))
        rect(x+18,y+13,26,22,(65,69,53));rect(x+22,y+16,18,11,(24,37,33))
        for xx in (12,43): ellipse(x+xx,y+49,8,7,(20,26,24));ellipse(x+xx,y+49,4,4,(69,65,48))
        for _ in range(70): dot(x+random.randrange(10,52),y+random.randrange(24,44),random.choice([(112,75,47),(44,48,36),(96,87,58)]))
    if prop in (4,5):
        rect(x+3,y+26,58,33,(41,46,40));rect(x+5,y+13,54,39,(90,91,76));rect(x+4,y+10,56,7,(115,112,91))
        for yy in range(22,52,10): line(x+6,y+yy,x+57,y+yy,(61,68,58))
        for _ in range(75): dot(x+random.randrange(5,59),y+random.randrange(17,51),(72,78,64))
        if prop==5:
            rect(x+21,y+28,16,28,(22,32,29));rect(x+42,y+23,12,10,(29,43,39));rect(x+12,y+5,6,8,(73,76,64))
            rect(x+40,y+41,13,5,(120,99,66));line(x+22,y+29,x+35,y+46,(55,63,50))
    if prop==6:
        rect(x+9,y+8,45,50,(27,34,29));rect(x+10,y+7,42,45,(61,70,49))
        for xx in (12,32): rect(x+xx,y+10,18,39,(48,61,43));rect(x+xx+12,y+29,2,4,(139,131,85))
        for yy in range(14,22,3): line(x+15,y+yy,x+24,y+yy,(27,40,30))
        rect(x+13,y+52,4,7,(72,70,50));rect(x+44,y+52,4,7,(72,70,50))
    if prop==7:
        rect(x+9,y+6,44,52,(40,43,32));rect(x+11,y+8,40,44,(77,78,54))
        rect(x+14,y+11,34,10,(121,115,83));rect(x+13,y+25,36,26,(61,72,49))
        for yy in (28,34,41): line(x+15,y+yy,x+46,y+yy+2,(86,91,61))
        for xx in (10,48): rect(x+xx,y+52,3,8,(86,75,49))
    if prop in (8,9):
        for xx in (10,49): rect(x+xx,y+29,4,29,(63,52,34))
        rect(x+6,y+13,52,27,(91,75,49));rect(x+6,y+11,52,23,(111,92,59))
        for yy in (13,20,28): line(x+7,y+yy,x+57,y+yy,(69,62,40))
        if prop==9:
            rect(x+13,y+13,16,11,(50,58,46));rect(x+36,y+15,13,8,(66,73,59));line(x+31,y+17,x+45,y+25,(148,137,94))
    if prop==10:
        for xx,yy in ((5,29),(25,12),(34,33)):
            rect(x+xx,y+yy,25,22,(82,75,46));rect(x+xx+2,y+yy+2,21,18,(99,89,54))
            line(x+xx+3,y+yy+3,x+xx+21,y+yy+17,(52,57,38));line(x+xx+3,y+yy+17,x+xx+21,y+yy+3,(54,58,38))
    if prop==11:
        rect(x+26,y+16,13,31,(48,52,39));rect(x+28,y+20,9,16,(197,162,85));rect(x+30,y+22,4,12,(230,200,125))
        rect(x+24,y+18,17,3,(82,75,47));rect(x+25,y+37,16,6,(64,63,43));line(x+28,y+16,x+28,y+12,(113,102,67));line(x+28,y+12,x+37,y+12,(113,102,67))
    if prop==12:
        rect(x+4,y+24,56,29,(26,35,29));rect(x+6,y+21,52,26,(64,76,50));rect(x+9,y+24,20,19,(22,31,26))
        for yy in range(26,42,3): line(x+11,y+yy,x+27,y+yy,(84,89,63))
        rect(x+34,y+24,18,6,(153,157,83));ellipse(x+40,y+38,5,5,(27,37,30));ellipse(x+52,y+38,3,3,(119,109,70));line(x+53,y+23,x+58,y+2,(130,132,97))
    if prop==13:
        rect(x+9,y+21,46,28,(154,146,106));rect(x+10,y+22,44,25,(174,165,124))
        for a,b,c,d in ((13,24,44,42),(17,42,48,25),(29,23,26,44)): line(x+a,y+b,x+c,y+d,(88,103,76))
        line(x+37,y+22,x+37,y+46,(124,121,86));dot(x+18,y+38,(140,67,48));dot(x+46,y+28,(140,67,48))
    if prop==14:
        rect(x+9,y+4,46,57,(28,32,25));rect(x+13,y+7,38,53,(77,69,44))
        for xx in range(14,50,7): line(x+xx,y+8,x+xx,y+57,(44,46,31))
        rect(x+14,y+17,35,4,(112,94,58));rect(x+14,y+43,35,4,(112,94,58));rect(x+42,y+29,3,6,(156,142,88))
    if prop==15:
        ellipse(x+30,y+31,16,8,(95,79,49));rect(x+18,y+33,4,20,(63,55,36));rect(x+40,y+33,4,20,(63,55,36));ellipse(x+30,y+28,16,6,(119,96,60))

def chunk(t,d): return struct.pack('!I',len(d))+t+d+struct.pack('!I',zlib.crc32(t+d))
raw=b''.join(b'\0'+bytes(pixels[y*W*4:(y+1)*W*4]) for y in range(H))
path=Path(__file__).resolve().parents[1]/'assets'/'field_atlas.png'
path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('!2I5B',W,H,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(raw))+chunk(b'IEND',b''))
print(path)
