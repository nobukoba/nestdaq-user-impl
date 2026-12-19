import tracks as a, numpy as np, json,itertools,collections,csv
from pathlib import Path
out=Path('../../outputs')
old=a.off.copy()
order=a.order
N=78000
planes=[{} for _ in range(6)]
for line in open("longstream"):
 if line.startswith("EOS"): break
 d=json.loads(line); i=d['timeframe_id']
 wins=collections.defaultdict(set)
 for p,t,x,y,w in d['hits']:
  if (p,t,x,y) not in a.hot and not(p==5 and t in [2,11]):wins[12*i+w,p].add((t,x,y))
 for (k,p),pts in wins.items():
  cs=[(k,*c) for c in a.clusters(pts,p)]
  if cs:planes[p][k]=cs
assert i==12999
def pairs(p,q,dt,half=0):
 return np.array([(a.xy(c),a.xy(d)) for k,cs in planes[p].items() if k//N==half and (k+dt)//N==half for d in planes[q].get(k+dt,()) for c in cs]).reshape(-1,2,2)
def shift(p,q):
 return old[order.index(q)]-old[order.index(p)]
def groups(half,exclude=None):
 for k in planes[0 if exclude!=0 else 1]:
  if k//N!=half:continue
  group=[[c for j in ([k] if p==(0 if exclude!=0 else 1) else range(k-1,k+2)) if j//N==half for c in planes[p].get(j,())] for p in order if p!=exclude]
  if all(group):yield from itertools.product(*group)
def points(c):return np.array([[a.xy(v) for v in cc] for cc in c])
R=np.eye(6)-a.six
train=list(groups(0));X=points(train)
def unique(rows):
 used=set();keep=[]
 for *_,cc in sorted(rows):
  ids=set(enumerate(cc))
  if not used&ids:keep.append(cc);used.update(ids)
 return keep
def rotate(x,ang):
 c,s=np.cos(ang),np.sin(ang)
 return np.stack((c*x[...,0]-s*x[...,1],s*x[...,0]+c*x[...,1]),-1)
def norm(v):return np.linalg.norm(v,axis=-1)
def fit(rot):
 off=old.copy();ang=np.zeros(6)
 for it in range(12):
  err=norm(R@(rotate(X,ang)-off)).max(1)
  seeds=unique([(e,cc) for e,cc in zip(err,train) if e<.6])
  x=rotate(points(seeds),ang)
  r=R@(x-off)
  weights=np.minimum(1,.12/np.maximum(norm(r),1e-8))**.5
  def flat(v):return (weights[...,None]*v).ravel()
  jac=[]
  for i in range(12):
   jac.append(flat(np.broadcast_to(-R@np.eye(12)[i].reshape(6,2),x.shape)))
  if rot:
   for i in range(6):
    v=np.zeros_like(x);v[:,i]=x[:,i,::-1]*[-1,1]
    jac.append(flat(R@v))
  J=np.array(jac).T
  reg=np.diag([.25]*12+([8]*6 if rot else []))
  prior=np.r_[(off-old).ravel(),ang if rot else []]
  step=np.linalg.lstsq(np.vstack([J,reg]),-np.r_[flat(r),reg@prior],rcond=None)[0]
  off+=step[:12].reshape(6,2)
  if rot:ang+=step[12:]
 return off,ang,len(seeds)
def reco(h,off,ang):
 cs=list(groups(h));x=rotate(points(cs),ang)-off
 pred=a.five@x[:,:5]
 e5=norm(pred[:,:5]-x[:,:5]).max(1); dr=norm(pred[:,5]-x[:,5]);e6=norm(R@x).max(1)
 rows=[]
 for i,cc in enumerate(cs):
  if e5[i]<=.2 and dr[i]<=.3 and e6[i]<=.2:
   t=[v[0] for v in cc]
   rows.append((max(t)-min(t),e6[i],dr[i],cc))
 return unique(rows)
models=[(old,np.zeros(6),0),fit(False),fit(True)]
for off,ang,n in models:
 print(n,np.round(off,4),np.round(ang*1000,2))
 for h in [0,1]:
  keep=reco(h,off,ang)
  print(h,len(keep),sum(len(set(c[0] for c in cc))==1 for cc in keep))
from collections import Counter
import math
def test5(p,off,ang):
 idx=order.index(p);mask=np.arange(6)!=idx
 cs=list(groups(1,p))
 x=rotate(points(cs),ang[mask])-off[mask]
 pred=(a.a@np.linalg.pinv(a.a[mask]))@x
 err=norm(pred[:,mask]-x).max(1)
 keep=unique([(e,c) for e,c in zip(err,cs) if e<=.2])
 res=[]
 for cc in keep:
  k=cc[0 if p==0 else 1][0]
  y=rotate(points([cc])[0],ang[mask])-off[mask]
  target=a.a[idx]@np.linalg.pinv(a.a[mask])@y
  candidates=[rotate(np.array(a.xy(c)),ang[idx])-off[idx]-target for j in range(k-1,k+2) if j//N==1 for c in planes[p].get(j,())]
  res.append(min(map(norm,candidates),default=np.inf))
 good=[v for v in res if v<=.3]
 return [len(keep),len(good),round(float(np.median(good))*1000) if good else None]
loo=[[test5(p,o,g) for o,g,_ in models] for p in range(6)]
print("loo",loo)
for off,ang,n in models:
 c=reco(1,off,ang);print('common',len(set(c)&set(reco(1,old,np.zeros(6)))))
stats=[]
for p,q in itertools.combinations(range(6),2):
 counts=[];corr=[]
 for dt in range(-3,4):
  b=pairs(p,q,dt)
  counts.append(len(b))
  corr.append([round(float(np.corrcoef(b[:,:,j].T)[0,1]),3) for j in range(2)])
  if dt==0:xy=np.round(b,3).tolist()
 stats.append([p,q,counts,corr,xy])
 print(p,q,counts,corr[3])
import zipfile
data=[]
with (out/'tracks.csv').open('w') as f:
 w=csv.writer(f);w.writerow(['model','split','P0_trigger','P0_window','max_residual_um','P5_prediction_error_um']+[f'P{p}_{v}' for p in order for v in ['absolute_window','X_mm','Y_mm']])
 for m,(off,ang,_) in enumerate(models):
  totals=[]
  for h in [0,1]:
   keep=reco(h,off,ang)
   if m<2:
    a.off=off
    buf={(k,p):cs for p in order for k,cs in planes[p].items() if k//N==h}
    direct=unique([(t,e,d,c) for k in planes[0] if k//N==h for t,e,d,c,_,_ in a.candidates(buf,k)])
    assert set(direct)==set(keep)
   totals.append(len(keep))
   for cc in keep:
    k=cc[1][0];pts=rotate(points([cc])[0],ang)-off
    w.writerow([['original','translation','rotation'][m],['fit','validation'][h],25001+k//12,k%12,round(norm(R@pts).max()*1000,2),round(norm(a.five[5]@pts[:5]-pts[5])*1000,2)]+[v for c,pt in zip(cc,pts) for v in (c[0],*pt)])
  data.append(totals)
with (out/'alignment.csv').open('w') as f:
 w=csv.writer(f);w.writerow(['plane','z_mm','old_x_mm','old_y_mm','new_x_mm','new_y_mm','rotation_model_x_mm','rotation_model_y_mm','angle_rad'])
 for j,p in enumerate(order):w.writerow([p,a.z[j],*old[j],*models[1][0][j],*models[2][0][j],models[2][1][j]])
with (out/'pairs.csv').open('w') as f:
 w=csv.writer(f);w.writerow(['plane_A','plane_B','B_minus_A_us','cluster_pairs','rX','rY'])
 for p,q,counts,corr,_ in stats:
  for i in range(7):w.writerow([p,q,50*(i-3),counts[i],*corr[i]])
with (out/'loo.csv').open('w') as f:
 w=csv.writer(f);w.writerow(['plane','model','predictions','matches_300um','median_matched_um'])
 for p,row in enumerate(loo):
  for label,r in zip(['original','translation','rotation'],row):w.writerow([p,label,*r])
(out/'run60.html').write_text(Path('report.html').read_text().replace('DATA_HERE',json.dumps(dict(pairs=stats,loo=loo,counts=data))))
with zipfile.ZipFile(out/'run60-analysis.zip','w',zipfile.ZIP_DEFLATED) as z:
 for f in ['alignment.csv','tracks.csv','pairs.csv','loo.csv','run60.html']:z.write(out/f,f)
 for f in ['fit.py','report.html','tracks.py','offsets_mm.txt','hot9500.json','longstream']:z.write(f,'work/tracking/'+f)
 z.writestr('README.txt','Run 60 / 25001-38000. Python 3 + NumPy. From extracted root: mkdir -p outputs; cd work/tracking; python3 fit.py\nXY = R(angle) @ raw_xy - offset. Windows are zero-based from trigger 25001. Source: local copy of ARTEMIS tracks.py.\n')
print(data)
