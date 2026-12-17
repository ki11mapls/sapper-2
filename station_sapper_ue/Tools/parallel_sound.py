"""Original procedural Foley and musical cues. Run with CPython + numpy + scipy."""
import wave
from pathlib import Path
import numpy as np
from scipy import signal
root=Path(__file__).resolve().parents[1]
folder=root/"Art"/"Parallel48"/"Sound"
folder.mkdir(parents=True,exist_ok=True)
sr=48000
rng=np.random.default_rng(4802)
def time(sec):return np.arange(int(sr*sec))/sr
def noise(t,f1,f2):
    x=signal.sosfilt(signal.butter(3,(f1,f2),fs=sr,btype="bandpass",output="sos"),rng.normal(size=t.size))
    return x/np.std(x)
def write(name,x,peak=.72,loop=False):
    x=x.copy()
    if not loop:
        x[:120]*=np.linspace(0,1,120)
        x[-1200:]*=np.linspace(1,0,1200)
    x*=peak/np.max(np.abs(x))
    with wave.open(str(folder/("FX_"+name+".wav")),'wb') as f:
        f.setparams((1,2,sr,len(x),"NONE",""))
        f.writeframes(np.rint(x*32700).astype('<i2').tobytes())
def tone(t,freq,decay=0,offset=0):
    a=t-offset
    return (a>0)*np.sin(2*np.pi*freq*a)*np.exp(-decay*np.maximum(0,a))*np.clip(550*a,0,1)
# Periodic phase modulation, whole cycles at the loop point. Both beds follow one game parameter.
t=time(8)
p=2*np.pi*129*t+.34*np.sin(2*np.pi*.625*t)+.07*np.sin(2*np.pi*3*t)
air=noise(t,610,1420)*np.sin(t*np.pi/8)**2
write("Carrier",(.72+.028*np.cos(t*2*np.pi*2.125))*np.sin(p)+.097*np.sin(p*2)+air*.006,.47,True)
write("Grain",(.31+.065*np.sin(2*np.pi*t*3.125))*np.sin(2*p+.5)+.12*np.sin(3*p)+.046*np.sin(4*p)+.011*air,.38,True)
for i,(f,delays) in enumerate([(245,[0,.15]),(702,[0,.064,.125]),(138,[0]),(860,[0]),(425,[0,.22]),(288,[0,.065,.185]),(574,[0,.12,.19,.23]),(1024,[0,.2])]):
    t=time(.72)
    x=np.zeros_like(t)
    for k,d in enumerate(delays):
        pitch=f*(1.+k*.085)
        x+=tone(t,pitch,8 if len(delays)>1 else 4,d)+tone(t,pitch*2.706,24,d)*.23
        x+=noise(t,1300,6200)*.24*np.exp(-np.abs(t-d)*185)
    write("Note"+str(i),x,.65)
t=time(.9)
write("Soil",noise(t,120,1050)*(.8*np.exp(-((t-.186)/.092)**2)+.32*np.exp(-((t-.36)/.12)**2))+noise(t,2200,7900)*.24*np.exp(-((t-.2)/.095)**2))
write("Match",tone(t,336,5)+tone(t,504,6,.1)*.66+tone(t,672,6,.212)*.58+noise(t,2100,5500)*.084*np.exp(-52*t),.55)
t=time(1.7)
write("Hinge",noise(t,140,600)*np.exp(-2*t)*.5+np.sin(2*np.pi*(170*t+4*np.sin(t*12)+9*t*t))*.4*np.exp(-1.6*t)+tone(t,360,13,.1)+tone(t,106,11,.17))
t=time(.57)
write("Leaf",noise(t,750,6900)*(.6*np.exp(-((t-.11)/.081)**2)+.43*np.exp(-((t-.24)/.066)**2))+noise(t,70,200)*.27*np.exp(-((t-.119)/.062)**2),.54)
print(folder,len(list(folder.glob("*.wav"))))
