from pathlib import Path
import numpy as np,csv,sys
csv.field_size_limit(30000000)
names=['overview','entry','yard','verge','track','station','soil','edge','start','field','slope']
def read(p):
    rows=list(csv.reader(next(p.glob('Profile*.csv')).open(encoding='utf-8-sig')))
    ix=[rows[0].index(k) for k in ('FrameTime','GPUTime','GameThreadTime','RenderThreadTime')]
    blocks=[]
    for j,k in enumerate(names):
        b=np.array([[float(r[i] or '0') for i in ix] for r in rows[1+j*85+23:1+j*85+78]])
        assert b.shape==(55,4)
        blocks.append(b)
    return blocks
m=Path('Saved/Parallel48')
for f in sys.argv[1:]:
    path=m/f;blocks=read(path)
    print(f)
    for k,b in [('all',np.vstack(blocks[1:]))]+[(names[j],blocks[j]) for j in (2,4,5,8,9)]:
        print(k,*np.round([np.median(b[:,0]),np.percentile(b[:,0],95),1000/np.median(b[:,0]),np.median(b[:,1]),np.median(b[:,2]),np.median(b[:,3])],2))
    csvfile=path/'sampling.csv'
    with csvfile.open('w',newline='') as stream:
        w=csv.writer(stream);w.writerow(['Pose','FrameMedianMs','FrameP95Ms','MedianFPS','GPUMedianMs','GameThreadMedianMs','RenderThreadMedianMs'])
        for k,b in [('all_with_fog',np.vstack(blocks[1:]))]+list(zip(names,blocks)):
            w.writerow([k]+[round(float(x),3) for x in [np.median(b[:,0]),np.percentile(b[:,0],95),1000/np.median(b[:,0]),np.median(b[:,1]),np.median(b[:,2]),np.median(b[:,3])]])
