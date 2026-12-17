"""Final scale corrections from the Valley camera and the surveyed eave height."""
from pathlib import Path
import bpy,sys,random
sys.path.insert(0,str(Path(__file__).parent))
import prototype_props as p
p.start()
zinc=p.paint('Zinc','626D69',.55,.47)
oxide=p.paint('Oxide','864D32',.67,.31)
stain=p.paint('Faded','565444')
for x in [-553,552]:
    p.rod(zinc,(x,-3,31),(x,-3,415),5.4,16)
    p.rod(zinc,(x,-3,415),(x,-14,436),5.5,16)
    p.rod(zinc,(x,-3,31),(x,-19,16),5.5,16)
    for z in [37,93,169,244,311,397]:
        p.disc(oxide,x,-3,z,5.96,2,16)
        p.prism(zinc,(x,3,z),(7,12,2))
    for j in range(31):
        p.prism(stain,(x+p.R(-27,27),p.R(-18,-5),p.R(1,3)),(p.R(2,7),p.R(2,6),p.R(1,4)),p.R(-.3,.3))
p.rod(zinc,(-576,-14,436),(576,-14,436),6.2,16)
for x in range(-564,575,68):
    p.rod(oxide,(x,-14,436),(x+3.5,-14,436),6.75,16)

# Brick exposure, clamps and conduit near the plinth.
brown=p.paint("OldBrick","8F4B32")
mortar=p.paint("Joint","82796A")
charcoal=p.paint("Ironwork","32393A",.63,.37)
for centre in (-386,313):
    for row in range(5):
        n=[4,6,6,5,3][row]
        for j in range(n):
            x=centre+(j-n*.5)*22+(row%2)*8
            p.prism(p.rng.choice([oxide,brown,brown]),(x,4+p.R(.1,.6),67+row*7.9),(21.1,3.8,7.15),p.R(-.018,.018))
for x in [-545,541]:
    for j in range(2):
        p.prism(charcoal,(x+j*5,4,236),(2.6,4,344))
    for z in range(72,390,56):
        p.prism(zinc,(x+2.5,2,z),(17,4,2.7))
p.end('RainLine',(0,0,0))
p.start()
for j in range(3):
    for i in range(3):
        p.prism(p.timber[(i+j)%5],(-53+i*53,-33+j*33,6),(11,11,12))
for i in range(7):
    p.prism(p.timber[i%5],(0,(i-3)*11.5,13.3),(119,10.6,2.6))
    for x in (-53,0,53):p.disc(p.rust,x,(i-3)*11.5,14.55,.46,.17,6)
for i in range(7):
    for j in range(2):
        for k in range(4 if i<4 else 3):
            p.prism(p.rng.choice([oxide,brown]),(-34+k*23+p.R(-.62,.62),-19+j*13,18.3+7.61*i),(22.5,12,7.5),p.R(-.009,.009))
for i in range(3):
    p.rod(zinc,(-53,16+9*i,19),(30+i*10,16+9*i,19),4.4,12)
p.end('Pallet',(0,2,0))
bpy.ops.wm.save_as_mainfile(filepath=str(p.out/'Facade.blend'),compress=True)
