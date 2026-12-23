#!/usr/bin/env python3
"""Fabrique nos sols d'aérogare (dalles de terrazzo poli, 2,4 m par image) : éclats de pierre, joints fins, usure."""
import numpy as np, cv2, sys
r=np.random.default_rng(7); N=2048
def bruit(o,amp=.6):
    a=np.zeros((N,N),np.float32); k=1.
    for i in range(o):
        n=4*2**i; g=r.random((n,n)).astype(np.float32); g=np.pad(g,2,mode='wrap'); 
        z=cv2.resize(g,None,fx=N/n,fy=N/n,interpolation=cv2.INTER_CUBIC); p=int(2*N/n); a+=k*z[p:p+N,p:p+N]; k*=amp
    a-=a.min(); return a/a.max()
def fait(nom,base,cols,nb,dalle):
    im=np.ones((N,N,3),np.float32)*np.array(base[::-1],np.float32)
    im*= (0.94+0.12*bruit(5))[...,None]
    for t,n in ((7,nb),(4,nb*2),(2,nb*4)):
        for _ in range(n):
            x,y=r.integers(0,N,2); k=r.integers(5,8); a=np.sort(r.random(k)*2*np.pi); d=t*(.5+r.random(k)*.8)
            P=np.stack([np.cos(a)*d*(.6+r.random()*.8),np.sin(a)*d],1); c=np.array(cols[r.integers(len(cols))][::-1])*(.85+.3*r.random())
            for ox in (0,-N if x>N-20 else 0):
                for oy in (0,-N if y>N-20 else 0): cv2.fillPoly(im,[np.int32((P+[x+ox,y+oy])*8)],c.tolist(),cv2.LINE_AA,3)
    for i in range(dalle):
        for j in range(dalle):
            s=N//dalle; im[j*s:(j+1)*s,i*s:(i+1)*s]*=.965+.07*r.random()
    h=np.ones((N,N),np.float32)*.5
    for i in range(dalle):
        p=i*N//dalle; im[:,p:p+3]*=.55; im[p:p+3]*=.55; h[:,p:p+3]=.2; h[p:p+3]=.2
    u=bruit(6,.7); im*=(1-.16*np.clip((u-.55)*3,0,1))[...,None]
    cv2.imwrite(f'assets/aero_tex/{nom}_diff.jpg',np.clip(im,0,255),[cv2.IMWRITE_JPEG_QUALITY,90])
    ru=np.clip(.22+.35*np.clip((u-.4)*2,0,1)+.25*(h<.4),0,1); arm=np.zeros((N,N,3),np.float32); arm[...,2]=255*(1-.4*(h<.4)); arm[...,1]=ru*255
    cv2.imwrite(f'assets/aero_tex/{nom}_arm.jpg',cv2.resize(arm,(1024,1024),interpolation=cv2.INTER_AREA),[cv2.IMWRITE_JPEG_QUALITY,88])
fait('terrazzo',(196,193,185),[(150,146,138),(222,219,211),(120,116,110),(176,158,136),(205,196,180)],5200,2)
fait('granit',(52,54,58),[(38,40,44),(84,86,90),(104,104,102),(66,60,56),(130,130,132)],5200,4)
fait('marbre',(214,206,190),[(224,216,202),(200,190,172),(188,178,160),(230,226,216)],1500,2)
