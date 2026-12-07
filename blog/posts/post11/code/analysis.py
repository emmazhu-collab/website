from pathlib import Path
import numpy as np, pandas as pd
from scipy.stats import invwishart
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

ROOT=Path(__file__).resolve().parent.parent
DATA=ROOT/'data'; OUT=ROOT/'results'; OUT.mkdir(exist_ok=True)
ids=['CPIAUCSL','FEDFUNDS','MORTGAGE30US','HOUST']
frames=[]
for name in ids:
 d=pd.read_csv(DATA/f'{name}.csv',parse_dates=[0],index_col=0,na_values=['.'])
 d[name]=pd.to_numeric(d[name],errors='coerce')
 frames.append(d[name].resample('MS').mean())
raw=pd.concat(frames,axis=1).loc['1990-01-01':'2025-09-01']
if raw.isna().any().any(): raise ValueError('Missing monthly data: inspect source files before analysis')
y=pd.DataFrame({'inflation':100*np.log(raw.CPIAUCSL).diff(),'policy':raw.FEDFUNDS,'mortgage':raw.MORTGAGE30US,'starts':100*np.log(raw.HOUST)},index=raw.index).dropna()
y.to_csv(OUT/'monthly_transformed.csv',index_label='date')
names=list(y.columns); scale=y.std().to_numpy(); z=y.to_numpy()/scale
T,n=z.shape; p=2; Y=z[p:]; X=np.column_stack([np.ones(T-p)]+[z[p-j:T-j] for j in range(1,p+1)])
t,k=X.shape
# Conjugate matrix-normal / inverse-Wishart prior, Minnesota-style lag shrinkage.
B0=np.zeros((k,n)); B0[1:1+n,:]=np.eye(n)*.8
v=np.r_[100.,np.repeat(.2**2,n),np.repeat((.2/2)**2,n)]
V0i=np.diag(1/v); V=np.linalg.inv(V0i+X.T@X)
Bn=V@(V0i@B0+X.T@Y)
S0=np.eye(n)*.1; nu0=n+3
rng=np.random.default_rng(6411)
chains=4; warmup=1000; draws=2000; H=24
all_irf=[]; traces=[]; stability=[]
for chain in range(chains):
 B=B0.copy(); sigma=np.eye(n)
 for it in range(warmup+draws):
  E=Y-X@B; D=B-B0
  sigma=invwishart.rvs(df=nu0+t+k,scale=S0+E.T@E+D.T@V0i@D,random_state=rng)
  B=Bn+np.linalg.cholesky(V)@rng.normal(size=(k,n))@np.linalg.cholesky(sigma).T
  if it>=warmup:
   A=np.array([B[1+j*n:1+(j+1)*n,:].T for j in range(p)])
   companion=np.block([[A[0],A[1]],[np.eye(n),np.zeros((n,n))]])
   stable=np.max(np.abs(np.linalg.eigvals(companion)))<1
   stability.append(stable)
   impact=np.linalg.cholesky(sigma); shock=impact[:,1]*(.25/(impact[1,1]*scale[1]))
   resp=np.zeros((H+1,n)); resp[0]=shock
   for h in range(1,H+1):
    for j in range(1,min(p,h)+1): resp[h]+=A[j-1]@resp[h-j]
   resp*=scale
   all_irf.append(resp)
   traces.append([chain,it-warmup,B[2,1],sigma[1,1],resp[6,2],resp[12,3]])
arr=np.array(all_irf); q=np.quantile(arr,[.16,.5,.84],axis=0)
rows=[]
for h in range(H+1):
 for j,name in enumerate(names): rows.append([h,name,*q[:,h,j]])
pd.DataFrame(rows,columns=['month','variable','low68','median','high68']).to_csv(OUT/'irf_summary.csv',index=False)
pd.DataFrame(traces,columns=['chain','draw','policy_ar1','policy_variance','mortgage_m6','starts_m12']).to_csv(OUT/'diagnostic_chains.csv',index=False)
fig,axes=plt.subplots(2,2,figsize=(10,7)); labels=['Monthly inflation (percentage points)','Federal funds rate (percentage points)','Mortgage rate (percentage points)','Housing starts (log points, approx. %)']
for j,ax in enumerate(axes.ravel()):
 ax.axhline(0,color='#888',lw=.8); ax.fill_between(range(H+1),q[0,:,j],q[2,:,j],color='#8db5d6',alpha=.5,label='68% credible interval'); ax.plot(q[1,:,j],color='#245b87',lw=2,label='Posterior median'); ax.set_title(labels[j],fontsize=10); ax.set_xlabel('Months after shock'); ax.grid(alpha=.2)
axes[0,0].legend(frameon=False,fontsize=8); fig.tight_layout(); fig.savefig(OUT/'impulse-responses.png',dpi=160); plt.close(fig)
fig,ax=plt.subplots(figsize=(9,3)); tr=pd.DataFrame(traces,columns=['chain','draw','policy_ar1','policy_variance','mortgage_m6','starts_m12'])
for ch,g in tr.groupby('chain'): ax.plot(g.draw,g.policy_ar1,alpha=.55,lw=.5,label=f'Chain {ch+1}')
ax.set(xlabel='Post-warmup draw',ylabel='Policy-rate lag coefficient'); ax.legend(ncol=4,frameon=False); fig.tight_layout(); fig.savefig(OUT/'trace.png',dpi=160); plt.close(fig)
print('monthly observations',len(y),'VAR observations',t,'stable fraction',np.mean(stability))
for j in [1,2,3]:
 for h in [0,6,12,24]: print(names[j],h,*np.round(q[:,h,j],4))
