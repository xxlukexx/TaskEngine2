"""Extract native luma from the fixed Pixel 9 Pro framing, without frame-rate conversion."""
import numpy as np
from pathlib import Path
import subprocess as sp,sys
folder=Path(sys.argv[1])
video,=folder.glob('PXL*.mp4')
pts=np.fromstring(sp.check_output(['ffprobe','-v','error','-select_streams','v:0','-show_entries','packet=pts_time','-of','csv=p=0',str(video)]).decode(),sep='\n')
pts.sort()
print(len(pts),np.percentile(np.diff(pts),[0,50,100]), flush=True)
# Preserve camera samples, including partial exposures. Use medians of fixed
# interior areas for the patch, and texture contrast for the central icon.
p=sp.Popen(['ffmpeg','-loglevel','error','-threads','12','-i',str(video),'-an','-vf','crop=720:360:440:340,extractplanes=y','-fps_mode','passthrough','-pix_fmt','gray','-f','rawvideo','-'],stdout=sp.PIPE)
buf=[]
while True:
 data=p.stdout.read(720*360)
 if not data:break
 a=np.frombuffer(data,dtype=np.uint8).reshape(360,720)
 patch=a[255:320:2,32:95:2]
 centre=a[40:205:2,445:600:2]
 bg=a[65:175:3,200:280:3]
 buf.append([patch.mean(),centre.mean(),centre.std(),centre.max(),bg.mean()])
 if len(buf)%3000==0:print(len(buf),flush=True)
assert p.wait()==0 and len(buf)==len(pts)
np.savetxt(folder/'optical.csv',np.column_stack([pts,pts/8,buf]),delimiter=',',header='PlaybackSec,CameraSec,Patch,IconMean,IconSD,IconMax,Background',comments='',fmt='%.7f')
