# картинка для волны: R,G — бугры воды, B — сетка пены. Повторяется без шва.
import numpy as np,sys,bpy
N=512; R=np.random.default_rng(5); fx=np.fft.fftfreq(N)[:,None]*N; fy=np.fft.rfftfreq(N)[None]*N; f=np.hypot(fx,fy)
def noise(p,lo,hi):
    s=np.fft.rfft2(R.standard_normal((N,N)))*np.where((f>=lo)&(f<=hi),1/np.maximum(f,1)**p,0); v=np.fft.irfft2(s,s=(N,N)); v=(v-v.mean())/v.std(); return np.clip(.5+v*.2,0,1)
a,b=noise(1.6,2,90),noise(1.4,4,120)
P=R.random((420,2))*N; y,x=np.mgrid[:N,:N].astype(float); x+=(noise(1.5,3,60)-.5)*50; y+=(noise(1.5,3,60)-.5)*50
d1=np.full((N,N),1e9); d2=d1.copy()
for px,py in P:
    dx=np.abs(x-px)%N; dy=np.abs(y-py)%N; d=np.hypot(np.minimum(dx,N-dx),np.minimum(dy,N-dy)); m=d<d1; d2=np.where(m,d1,np.minimum(d2,d)); d1=np.where(m,d,d1)
web=np.clip(1-(d2-d1)/7,0,1)**1.4*np.clip(noise(1.5,3,40)*2.2-.45,0,1)
img=bpy.data.images.new('f',N,N,alpha=False); img.colorspace_settings.name='Non-Color'; px=np.ones((N,N,4),np.float32); px[...,0]=a; px[...,1]=b; px[...,2]=np.clip(web*.8+noise(1.0,20,200)*.25,0,1); img.pixels.foreach_set(px.ravel()); img.filepath_raw=sys.argv[-1]; img.file_format='PNG'; img.save()
