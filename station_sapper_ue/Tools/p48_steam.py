"""An original location sting. Render 48 kHz stereo with a short pre-roll built into the wave."""
from pathlib import Path
import numpy as np,wave
from scipy.signal import butter,sosfilt
sr=48000
t=np.arange(round(sr*5.5))/sr
rng=np.random.default_rng(4807)
def air(a,b):
    v=sosfilt(butter(3,(a,b),btype='bandpass',fs=sr,output='sos'),rng.normal(size=t.size))
    return v/np.std(v)
z=np.maximum(0,t-.24)
env=(1-np.exp(-z*44))*np.exp(-1.88*z)
thud=np.sin(np.pi*2*(z*47+2.6*(1-np.exp(-z*12))))*.91*env
thud+=.32*np.sin(np.pi*2*94.28*z)*env
thud+=.096*air(65,185)*env+.041*air(380,2600)*np.exp(-((t-.26)/.092)**2)
wet=[]
for k in (0,1):
    tail=thud+.044*air(124,432)*np.exp(-((t-.43)/.38)**2)
    for i,f in enumerate((70.2,116.7,140.69,218.3,315.8,391.7,638.2,1004.6)):
        x=np.maximum(t-.21-.057*i,0)
        tail+=.253/(1+.43*i)*np.sin(2*np.pi*x*(f+.14*k+.13*np.sin(1.2*x)))*(1-np.exp(-x*8))*np.exp(-x*(.79+.1*i))
    tail+=.018*air(306,1543)*np.exp(-((t-1.42)/1.31)**2)
    for delay,level in ((.08,.08),(.175,.09),(.362,.075),(.593,.061),(.911,.03)):
        n=int(sr*(delay+.012*k));tail[n:]+=tail[:-n]*level
    wet.append(tail*np.clip(t*9,0,1)*np.clip(5.5-t,0,1)**2)
y=np.array(wet).T
y*=.68/np.abs(y).max()
print('peak dBFS, RMS dBFS',20*np.log10(abs(y).max()),20*np.log10(np.mean(y*y)**.5))
with wave.open(str(Path(__file__).resolve().parents[1]/'Art/Parallel48/Hero/Steam.wav'),'wb') as f:
    f.setparams((2,2,sr,len(y),"NONE",""))
    f.writeframes((y*32767).round().astype('<i2').tobytes())