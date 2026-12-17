"""Mux the real contiguous screenshots and Unreal recording. Never interpolate frames or replace sound."""
from pathlib import Path
import struct,numpy as np,subprocess,re,wave,shutil,sys
from scipy.signal import correlate
base=Path('Saved/Parallel48')
frames=base/'WinFilm'
audio=next(Path('Saved/HeroFinal/Windows').rglob('ValleyDeparture.wav'))
video=base/'HeroScreens/10_Departure.mp4'
capture={}
for line in (frames/'Game.log').read_text('utf8',errors='replace').splitlines():
 found=re.search(r'\[\s*(\d+)\]LogCore: Display: Tracing Screenshot "([^"]+)" taken with size: 1920 x 1080',line)
 if found:
  tick,name=found.groups()
  if name=='Departure0000':first=int(tick)
  if 'first' in locals():
   index=(int(tick)-first)%1000
   if index<237:capture[index]=frames/(name+'.png')
for i in range(237):
 path=frames/('Departure%04d.png'%i)
 if not path.exists():
  print('restore frame',i,capture[i].name)
  assert i in capture and capture[i].name in ('P48_LowerRoad.png','P48_Scan.png')
  shutil.copyfile(capture[i],path)
 if capture:assert i in capture
def sound(p):
 return np.frombuffer(subprocess.check_output(['ffmpeg','-loglevel','error','-i',p,'-vn','-ar','48000','-ac','1','-f','f32le','-']),dtype='<f4')
actual=sound(audio)
target=sound(Path('Art/Parallel48/Hero/Steam.wav'))
print('mix duration',len(actual)/48000, 'peak',float(np.max(np.abs(actual))))
assert len(actual)>7.8*48000
start=np.argmax(correlate(actual,target,mode='valid'))/48000.
print('Steam in real mix',start,'difference ms',(start-20/30)*1000)
assert abs(start-20/30)<.06
output=frames/'10_Departure.mp4'
subprocess.run(['ffmpeg','-nostdin','-loglevel','error','-n','-framerate','30','-i',str(frames/'Departure%04d.png'),'-i',str(audio),'-map','0:v','-map','1:a','-c:v','libx264','-threads','5','-preset','fast','-crf','15','-pix_fmt','yuv420p','-c:a','aac','-b:a','224k','-movflags','+faststart','-t','7.9',str(output)],check=True)
subprocess.run(['ffprobe','-v','error','-show_entries','stream=codec_name,width,height,nb_frames,duration,sample_rate,channels','-of','compact',output],check=True)
if video.exists():shutil.copy2(video,base/'BeforeLeha/10_Departure.mp4')
shutil.copy2(output,video)
