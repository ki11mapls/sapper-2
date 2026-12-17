"""Short dry contact and narrow-band receiver sounds. No samples."""
from pathlib import Path
import numpy as np
from scipy import signal
from scipy.io.wavfile import write
folder=Path(__file__).resolve().parents[1]/"Saved/Parallel48/UIStudio"
folder.mkdir(parents=True,exist_ok=True)
fs=48000
rng=np.random.default_rng(4809)
def cue(name,seconds,peak,tone,radio):
    t=np.arange(round(seconds*fs))/fs
    def static(lo,hi):
        b=signal.butter(3,(lo,hi),btype='bandpass',fs=fs,output='sos')
        a=signal.sosfilt(b,rng.standard_normal(len(t)))
        return a/np.std(a)
    def impulse(at,tau):
        u=np.maximum(t-at,0)
        return (1-np.exp(-u/.00036))*np.exp(-u/tau)
    tick=(.23*static(800,5200)+np.sin(2*np.pi*tone*t)+.45*np.sin(2*np.pi*tone*2.7*t))*impulse(.001,.009)
    if radio:
        flutter=np.interp(t,np.linspace(0,t[-1],18),rng.uniform(.24,1,18))
        rasp=static(450,3120)
        voice=np.tanh(rasp*.49)*flutter*impulse(.004,seconds*.64)
        for k in rng.uniform(.006,seconds*.79,6):voice+=.35*rasp*impulse(k,.0028)
        y=.65*tick+voice+.11*static(300,1440)*impulse(.003,.052)
    else:
        y=.65*tick+.22*static(170,1050)*impulse(.001,.021)
        if name=='Confirm': y+=np.sin(2*np.pi*(192-72*t)*t)*impulse(.015,.056)+tick*.24
    y*=np.clip((seconds-t)/.018,0,1)
    write(folder/(name+'.wav'),fs,np.int16(y*(peak*32760/np.abs(y).max())))
for i,d in enumerate((.145,.182,.208,.166)):cue('Receive'+str(i),d,.455,970+106*i,True)
cue('Select',.095,.24,635,False)
cue('Confirm',.212,.35,474,False)
