"""Compare visible icon transitions with TE requests and Mac display timings.
Usage: python analyse_rct1_camera.py <run-folder>. Uses optical.csv from
extract_pixel_luma.py. Thresholds and regions are specific to these runs.
"""
import numpy as np
from pathlib import Path
import csv,sys
p=Path(sys.argv[1])
f=np.genfromtxt(p/'frames.csv',names=True,delimiter=',',dtype=None,encoding='utf8')
cv=np.genfromtxt(p/'clock.csv',names=True,delimiter=',')
e=list(csv.DictReader(open(p/'events.csv')))
o=np.genfromtxt(p/'optical.csv',names=True,delimiter=',')
t=o['CameraSec']
def groups(x):
 return np.split(x,1+np.flatnonzero(np.diff(x)>.45))
def rising(x,threshold):
 ii=np.flatnonzero((x[:-1]<threshold)&(x[1:]>=threshold))
 return t[ii]+(t[ii+1]-t[ii])*(threshold-x[ii])/(x[ii+1]-x[ii])
def peaks(x,minimum):
 d=np.diff(x)
 ii=np.flatnonzero((d[1:-1]>=d[:-2]) & (d[1:-1]>d[2:]) & (d[1:-1]>minimum))+1
 chosen=[]
 for i in ii:
  if chosen and t[i]-t[chosen[-1]] < .026:
   if d[i]>d[chosen[-1]]:chosen[-1]=i
  else:chosen.append(i)
 return (t[chosen]+t[np.array(chosen)+1])/2

def near(a,b):
    i=np.searchsorted(b,a).clip(1,len(b)-1)
    return i-(abs(b[i-1]-a)<abs(b[i]-a))

# In this task the icon is the only buffered image. Verify against the
# original trial's marker count before assigning a timestamp to each onset.
r=f[np.flatnonzero(np.diff(f['BufferedStimuli'])>0)+1]
markers=np.array([float(i['Time']) for i in e if i['Event']=='FLICKER_ONSET'])
assert len(markers)==len(r)
# Align wall-clock event markers to the local GetSecs clock for this frame.
markerSecs=markers-r['Onset']*.001+r['EntrySecs']
q=peaks(o['IconMean'],8)
g=rising(o['Patch'],150)
# The wallpaper returns at 75.07 s on run 2. Bound the task by the
# 12 sustained icon trains. Report isolated out-of-trial edges explicitly.
trains=[a for a in groups(q) if len(a)>1]
assert len(trains)==12
end=trains[-1][-1]+.3
print('Post-test edges excluded',q[q>end],g[g>end])
q=q[q<=end]
g=g[g<=end]
assert len(groups(q))==12
print('Icon counts at luma derivative thresholds 6/8/10/12',
      [sum(peaks(o['IconMean'],a)<=end) for a in (6,8,10,12)])
print('Patch counts at thresholds 110/150/185',
      [sum(rising(o['Patch'],a)<=end) for a in (110,150,185)])

# One clock offset, no warping. Compare intervals, which cancel the offset.
s=r['StimSecs']
offset=np.median([s[r['TrialNumber']==k][0]-a[0] for k,a in enumerate(groups(q),1)])
for _ in range(2):
    ii=near(s-offset,q)
    offset=np.median(s-q[ii])
hit=abs(s-offset-q[ii])<.025
assert np.all(np.diff(ii[hit])>0), 'Ambiguous icon matches'
print('Offset, matched icons, unmatched optical edges:',offset,hit.sum(),len(q)-hit.sum())
icon=np.where(hit,q[ii],np.nan)
pg=near(g,q)
assert len(np.unique(pg))==len(g) and np.max(abs(g-q[pg]))<.015
patch=np.full(len(q),np.nan)
patch[pg]=g
patch=np.where(hit,patch[ii],np.nan)

# Core Video predicts refreshes without identifying application buffers.
# The tolerance was fitted to the first blocking block at 60 Hz. Keep it
# fixed for the reversed-order repeat. This estimates intervals only.
grid=cv['OutputSecs']
assert grid[0]<s[0] and grid[-1]>s[-1] and np.all(np.diff(grid)>0)
aligned=grid[np.searchsorted(grid,s-.0016)]
nextSubmit=grid[np.searchsorted(grid,r['SubmittedSecs'])]

with (p/'onsets.csv').open('w',newline='') as h:
    writer=csv.writer(h)
    writer.writerow(['Trial','Mode','Hz','StimSecs','FlipEndSecs','ReturnedSecs',
                     'SubmittedSecs','EventSecs','NextRefreshAfterSubmit','AlignedSecs',
                     'CameraIconSecs','CameraPatchSecs','PlaybackSecs'])
    writer.writerows(zip(r['TrialNumber'],r['Mode'],r['Hz'],s,r['FlipEndSecs'],
                     r['MainReturnedSecs'],r['SubmittedSecs'],markerSecs,nextSubmit,
                     aligned,icon,patch,icon*8))
with (p/'trial_summary.csv').open('w',newline='') as h:
    writer=csv.writer(h)
    writer.writerow(['Trial','Mode','Hz','Requests','VisibleIcons','Pulses',
                     'CameraHz','MatchedTEHz','OffByHalfRefresh','Intervals','MedianCameraMs'])
    for k in range(1,13):
        use=r['TrialNumber']==k
        x=icon[use]
        valid=use & hit
        dt=np.diff(x)
        hz=r['Hz'][use][0]
        n=valid.sum()
        assert np.all(np.diff(np.flatnonzero(valid))==1)
        vals=[k,r['Mode'][use][0],hz,use.sum(),n,np.isfinite(patch[use]).sum(),
              round((n-1)/np.ptp(icon[valid]),3),round((n-1)/np.ptp(s[valid]),3),
              np.sum(abs(dt-1/hz)>1/120),np.isfinite(dt).sum(),round(1000*np.nanmedian(dt),2)]
        writer.writerow(vals)
        print(*vals)

with (p/'clock_errors.csv').open('w',newline='') as h:
    writer=csv.writer(h)
    writer.writerow(['Clock','Mode','Pairs','MAEms','MedianAbsMs','P95AbsMs','RMSEms'])
    for name,x in [('Marker',markerSecs),('PTB',s),('FlipEnd',r['FlipEndSecs']),
                   ('Returned',r['MainReturnedSecs']),('Submitted',r['SubmittedSecs']),
                   ('NextRefreshAfterSubmit',nextSubmit),('Aligned',aligned),('Patch',patch)]:
        for mode in ('all','blocking','immediate'):
            use=(np.diff(r['TrialNumber'])==0) & np.isfinite(np.diff(icon-x))
            if mode!='all':
                use &= r['Mode'][1:]==mode
            err=abs(np.diff(icon-x)[use])*1000
            values=[name,mode,len(err),*np.round([err.mean(),np.median(err),
                    np.percentile(err,95),np.sqrt(np.mean(err**2))],3)]
            writer.writerow(values)
            if mode=='all':print(*values)

# Optical spectrum of the central icon, separate from the patch. Analyse
# the first 5 s after the initial edge. Frequency resolution is ~0.2 Hz;
# zero padding samples the curve more finely without increasing resolution.
with (p/'spectrum.csv').open('w',newline='') as h:
    writer=csv.writer(h)
    writer.writerow(['Trial','Mode','Hz','PeakHz','HalfToPeakAmplitude','TargetToPeakAmplitude'])
    for k in range(1,13):
        use=r['TrialNumber']==k
        target=r['Hz'][use][0]
        start=np.nanmin(icon[use])
        x=o['IconMean'][(t>=start)&(t<start+5)]
        assert 1180<len(x)<1220
        dt=np.median(np.diff(t))
        freq=np.fft.rfftfreq(16384,dt)
        amp=abs(np.fft.rfft((x-x.mean())*np.hanning(len(x)),16384))
        region=(freq>=2)&(freq<=20)
        peak=np.argmax(amp*region)
        def ratio(rate):
            return round(amp[abs(freq-rate)<.2].max()/amp[peak],3)
        writer.writerow([k,r['Mode'][use][0],target,round(freq[peak],2),ratio(target/2),ratio(target)])
