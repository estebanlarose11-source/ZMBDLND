"""Sons fabriqués de l'aéroport : moteur électrique de la voiturette et bimoteur à hélices (boucles sans coupure)."""
import numpy as np, subprocess, os, sys
SR=44100; R=np.random.default_rng(4); OUT=os.path.join(os.path.dirname(__file__),'../../assets/sfx/')
def boucle(n,f0=0,f1=20000,pente=0):   # bruit périodique, donc sans raccord
    F=np.fft.rfftfreq(n,1/SR); A=((F>f0)&(F<f1)).astype(float)/np.maximum(F,20)**pente
    x=np.fft.irfft(A*np.exp(2j*np.pi*R.random(len(F))),n); return x/np.abs(x).max()
def per(f,d): return round(f*d)/d       # fréquence calée sur la durée de la boucle
def ecrire(nom,x,g=.8):
    x=np.tanh(x/np.abs(x).max()*1.3)*g; s=(np.stack([x,np.roll(x,int(.006*SR))],1)*32767).astype('<i2')
    subprocess.run(['ffmpeg','-y','-loglevel','error','-f','s16le','-ar',str(SR),'-ac','2','-i','-','-c:a','libvorbis','-q:a','4',OUT+nom],input=s.tobytes(),check=True)
d=4.0; n=int(d*SR); t=np.arange(n)/SR
# voiturette : sifflement doux du variateur, engrenages, pneus sur le béton, petits cliquetis de carrosserie
w=sum(a*np.sin(2*np.pi*per(f,d)*t+.25*np.sin(2*np.pi*per(3.25,d)*t+k)) for k,(f,a) in enumerate([(92,.5),(184,.32),(368,.26),(736,.12),(1104,.05),(2480,.018)]))
x=w*(1+.12*np.sin(2*np.pi*per(1.5,d)*t))+boucle(n,60,900,.8)*.55+boucle(n,1200,6000,1)*.12
for k in range(9):
    i=int((k+.5*R.random())*n/9); m=int(.05*SR); e=np.exp(-np.arange(m)/SR*90); c=e*np.sin(2*np.pi*(900+R.random()*1400)*np.arange(m)/SR)*.09*R.random(); x[np.arange(i,i+m)%n]+=c
ecrire('voiturette.ogg',x,.62)
# bimoteur : deux moteurs à pistons presque accordés (battement), souffle des hélices
x=np.zeros(n)
for f,p in ((per(68.0,d),0),(per(69.25,d),1.3)):
    for h in range(1,15): x+=np.sin(2*np.pi*f*h*t+p*h+R.random()*6)/h**1.05*(1.25 if h in (2,3) else 1)
    x+=boucle(n,80,2500,.7)*(.55+.45*np.sin(2*np.pi*f*t+p))*.9
x+=boucle(n,30,300,.5)*.5
ecrire('bimoteur.ogg',x,.8)
