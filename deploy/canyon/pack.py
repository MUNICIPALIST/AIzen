"""Сетки места и высоты, форма для карты проходов, дороги. python pack.py папка_проекта"""
import numpy as np,struct,zlib,sys,math
sys.path.insert(0,'.'); from plan import *
G=sys.argv[1]; g=np.load('out/grid.npz'); ax=g['ax']; N=256; c=np.arange(N)-N/2+.5; ii=np.clip(np.round((c-ax[0])/(ax[1]-ax[0])).astype(int),0,len(ax)-1)
low=g['low'][ii][:,ii]; top=g['top'][ii][:,ii]; X,Z=np.meshgrid(c,c,indexing='ij'); RAD=98.; CZ=50-RAD; rr=np.hypot(X,Z-CZ)-RAD; aa=np.arctan2(X,Z-CZ)*RAD; dam=((rr>-12.3)&(np.abs(aa)<54)&(rr<4))|((rr>-15.8)&(np.abs(aa)<12.4)&(rr<4))|((np.abs(np.abs(aa)-24.5)<4)&(rr<-8)&(rr>-26.5))
solid=(low<0)|dam|(Z>52)&(np.abs(X)<62); top=np.where(dam,np.maximum(top,31),top); top=np.where((Z>46)&(np.abs(X)<62),np.maximum(top,28),top)
P=np.argwhere(solid); edge=P[[any(not solid[min(max(a+d,0),N-1),min(max(b+e,0),N-1)] for d,e in((1,0),(-1,0),(0,1),(0,-1))) for a,b in P]].astype(float); room=np.zeros((N,N))
for a in range(N): room[a]=np.sqrt(((edge[:,0]-a)**2)[None]+(np.arange(N)[:,None]-edge[:,1][None])**2).min(1)-.5
room[solid]=0
np.clip(room*8,0,255).astype(np.uint8).T.tofile('out/room.bin'); np.clip(top*5,0,255).astype(np.uint8).T.tofile('out/roof.bin')   # строка — z, столбец — x
r=np.load('out/rock.npz'); v,t=r['v'],r['t'][:,::-1]; # карта проходов ждёт обход по часовой стрелке
k=v[t]; k=k[(k[:,:,1].min(1)<9.5)&(k[:,:,1].max(1)>-.4)]
op=~solid; q=op.copy(); q[1:]|=op[:-1]; q[:-1]|=op[1:]; q[:,1:]|=op[:,:-1]; q[:,:-1]|=op[:,1:]; F=[]
for j in range(N):                                                                             # пол полосами
    i=0
    while i<N:
        if not q[i,j]: i+=1; continue
        a=i
        while i<N and q[i,j]: i+=1
        x0,x1,z0,z1=a-N/2,i-N/2,j-N/2,j+1-N/2; F+=[(x0,0,z0),(x1,0,z0),(x1,0,z1),(x0,0,z0),(x1,0,z1),(x0,0,z1)]
np.concatenate([k.reshape(-1,3),np.array(F,float)]).astype('<f4').tofile('out/walk.bin'); print('PACK открыто %.0f м2'%op.sum(),'проходы',len(k),'пол',len(F)//3)
W=1024; A=128; u=(np.arange(W)+.5)/W*2*A-A; X,Z=np.meshgrid(u,u); d=np.full(X.shape,99.)
for i,(p,w) in enumerate(FLOOR):
    if i in(0,2,3,4,6,8,10,12,14,16): continue
    d=np.minimum(d,line(X,Z,p)-min(w*.36,3.6))
d=np.minimum(d,np.hypot(X,Z)-13); isl=isles(X,Z); d=np.maximum(d,1.5-isl)
for a,b in RAMP: d=np.minimum(d,seg(X,Z,a,b)-2.6)
v_=np.clip(1-np.maximum(d,0)/3.4,0,1); rows=b''.join(b'\0'+(255*r_).astype(np.uint8).tobytes() for r_ in v_); ch=lambda t,d:struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d))
open(G+'/assets/models/canyon/lanes_dam.png','wb').write(b'\x89PNG\r\n\x1a\n'+ch(b'IHDR',struct.pack('>IIBBBBB',W,W,8,0,0,0,0))+ch(b'IDAT',zlib.compress(rows,9))+ch(b'IEND',b''))
# сколько метров воде бежать от плотины до каждой клетки
import heapq
free=op.copy(); dist=np.full((N,N),1e9); H=[]
for i in range(N):
    for j in range(N):
        if free[i,j] and abs(c[i])<30 and c[j]>27: dist[i,j]=0; H.append((0.,i,j))
heapq.heapify(H)
while H:
    d_,i,j=heapq.heappop(H)
    if d_>dist[i,j]: continue
    for a,b,w in((1,0,1),(-1,0,1),(0,1,1),(0,-1,1),(1,1,1.414),(1,-1,1.414),(-1,1,1.414),(-1,-1,1.414)):
        x,z=i+a,j+b
        if 0<=x<N and 0<=z<N and free[x,z] and d_+w<dist[x,z]: dist[x,z]=d_+w; heapq.heappush(H,(d_+w,x,z))
print('вода: дальняя точка %.0f м'%dist[dist<1e8].max())
# у стен вода доходит до самого камня: пустоту закрашиваем соседними клетками
for _ in range(5):
    m=dist>1e8; e=np.pad(dist,1,constant_values=1e9); n4=np.min([e[2:,1:-1],e[:-2,1:-1],e[1:-1,2:],e[1:-1,:-2]],0); dist=np.where(m&(n4<1e8),n4+1,dist)
np.clip(dist,0,255).astype(np.uint8).T.tofile('out/flow.bin')
