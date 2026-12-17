"""Assemble unmodified frames and the UE audio bus at 30 Hz. Hard cuts only."""
from pathlib import Path
import numpy as np,subprocess,re,shutil,json
from scipy.signal import correlate
base=Path('Saved/Parallel48')
frames=base/'WinUIFilm'
dest=base/'UIPass'
dest.mkdir(exist_ok=True)
game=Path('Saved/HeroFinal/Windows')
def sound(p):
 return np.frombuffer(subprocess.check_output(['ffmpeg','-loglevel','error','-i',p,'-vn','-ar','48000','-ac','1','-f','f32le','-']),dtype='<f4')
def check(p):
 return json.loads(subprocess.check_output(['ffprobe','-v','error','-show_entries','stream=codec_name,width,height,nb_frames,duration,sample_rate,channels','-of','json',p]))
inputs=[]
filters=[]
records=[]
log=(frames/'Game.log').read_text('utf8',errors='replace')
for k,(name,length,folder) in enumerate([('Front48',90,frames),('Van48',175,frames),('Air48',411,frames),('Departure',237,base/'WinFilm')]):
 audio=next(game.rglob((name if k!=3 else 'ValleyDeparture')+'.wav'))
 waveform=sound(audio)
 assert all((folder/(name+'%04d.png'%i)).is_file() for i in range(length))
 assert len(waveform)/48000>length/30-.11
 peak=np.abs(waveform).max()
 print(name,'peak dB',20*np.log10(peak),'RMS dB',20*np.log10(np.mean(waveform**2)**.5),'seconds',len(waveform)/48000)
 assert peak>0.0001 and peak<1
 if name=='Air48':
  for captured,n in re.findall(r'P48 incoming=call/\d+ cue=(\d+) frame=(\d+)',log):
   cue=sound(base/('UIStudio/Receive'+captured+'.wav'))
   ref=(int(n)-216)/30
   samples=correlate(waveform,cue,'valid')
   at=np.argmax(samples)
   x=waveform[at:at+len(cue)]
   corr=float(samples[at]/(np.linalg.norm(cue)*np.linalg.norm(x)))
   print('air',captured,'cue time',round(at/48000,4),'ref',round(ref,3),'corr',round(corr,4))
   records.append(dict(index=int(captured),offset_ms=round((at/48000-ref)*1000,1),confidence=round(corr,4)))
  assert len(records)==4
 inputs+=['-framerate','30','-i',str(folder/(name+'%04d.png')),'-i',str(audio)]
 filters+=[f'[{k*2}:v]trim=end_frame={length},setpts=PTS-STARTPTS[v{k}]',f'[{k*2+1}:a]aresample=48000,apad,atrim=end_sample={length*1600},asetpts=PTS-STARTPTS[a{k}]']
filters.append(''.join(f'[v{i}][a{i}]' for i in range(4))+'concat=n=4:v=1:a=1[v][a]')
out=dest/'Parallel48_UI.mp4'
subprocess.run(['ffmpeg','-loglevel','error','-nostdin','-n',*inputs,'-filter_complex',';'.join(filters),'-map','[v]','-map','[a]','-c:v','libx264','-threads','5','-preset','fast','-crf','15','-pix_fmt','yuv420p','-c:a','aac','-b:a','224k','-movflags','+faststart',out],check=True)
streams=check(out);print(streams)
assert int(streams['streams'][0]['nb_frames'])==913
(dest/'AudioTiming.json').write_text(json.dumps(dict(radio=records,video=streams),indent=2))
