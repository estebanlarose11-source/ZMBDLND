"""Plan de travail 2D depuis les données de la ville et du générateur."""
import json,base64
import numpy as np
from pathlib import Path
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle
from construire import plan,sites,pieces,routes
plan()
fond='#101b21';clair='#edf1e9';or_='#edbc70';vert='#8de4ae'
fig=plt.figure(figsize=(14,9.3),facecolor=fond)
fig.text(.042,.925,'ZMBLAND   /   LA BRÈCHE',color=clair,weight='bold',size=23)
fig.text(.043,.886,'BELLEVIGNE     •     PLAN DE L’EXTENSION     /     450 × 400 m',color=or_,size=11,weight='bold')
ax=fig.add_axes([.036,.084,.589,.77]);ax.set_aspect('equal')
ax.set_xlim(-198,254);ax.set_ylim(316,-86);ax.axis('off')
def box(x,z,w,d,c):ax.add_patch(Rectangle((x,z),w,d,facecolor=c,edgecolor='none'))
def nom(x,z,t,c=clair,size=9):
    ax.text(x,z,t,ha='center',va='center',color=c,fontsize=size,weight='bold',bbox=dict(facecolor=fond,edgecolor='none',pad=2,alpha=.94))
box(-197,-85,450,400,'#283d3a');box(-76,-85,208,102,'#1c2a31')
box(-76,17,208,175,'#374650')
root=Path('unreal/ZMBLAND/Content/Data')
v=json.loads((root/'ville.json').read_text(encoding='utf8'))
h=np.frombuffer(base64.b64decode(v['h']),dtype='uint8').reshape(v['nz'],v['nx'])
rgb=np.zeros((*h.shape,4));rgb[h>0]=[.45,.53,.56,.63]
ax.imshow(rgb,extent=(-76,132,192,17),origin='upper',interpolation='nearest',zorder=1.1)
for r in json.loads((root/'game.json').read_text(encoding='utf8'))['ROOMS']:
    x,z,a,b=r['r'];box(x,z,a-x,b-z,'#536572')
for x,z,w,d in routes:box(x-w/2,z-d/2,w,d,'#50605e')
for t,x,z,y,w,d,h,c,i in pieces:
    if t=='sapin':ax.plot(x,z,'o',color='#476652',ms=3,zorder=1)
    if t in ['toit','green','barrage','kaki'] and w>1:
        box(x-w/2,z-d/2,w,d,{'green':vert,'barrage':'#bd6555'}.get(t,'#b59262' if t=='toit' else '#7e815d'))
for x,z,*_ in sites:ax.plot(x,z,'.',color='#f4d193',ms=3)
ax.plot([-197,253],[119,119],ls='--',color='#ef8675',lw=1.9)
for a in [(-135,-27,'BOIS DES PINS'),(-115,-57,'MINI-GOLF',vert),(-136,83,'RÉSIDENCES'),(197,-18,'INDUSTRIE'),(197,84,'CENTRE-VILLE'),(194,157,'GARE'),(28,219,'SECTEUR MILITAIRE'),(24,-23,'COMPLEXE'),(30,68,'VILLE ACTUELLE'),(22,147,'CAMP MÉDICAL'),(-20,119,'BARRAGE','#ff9985'),(184,57,'Horlogerie',or_,8),(-163,32,'Maison Mercier',or_,8)]:nom(*a)
ax.plot([-159,-145],[-53,-57],color=vert,lw=1)
ax.plot([-185,-135],[304,304],color=clair,lw=2);nom(-160,297,'50 m',clair,8)
nom(106,-70,'↑  NORD',clair,8)
fig.text(.653,.81,'Le parcours du collègue',color=vert,weight='bold',size=18)
fig.text(.654,.772,'Trois trous dans le bois des Pins',color=clair,size=12)
g=fig.add_axes([.654,.393,.302,.33]);g.axis('off');g.set_xlim(-13,11);g.set_ylim(3.6,-.62)
for j in range(3):
    y=j*1.35
    g.add_patch(Rectangle((-10,y-.45),20,.90,facecolor='#245c48',edgecolor='#78bb91',lw=1.3))
    g.text(-12.4,y,str(j+1).zfill(2),va='center',color=or_,weight='bold',size=13)
    g.plot(-8.6,y,'o',color='#ffda65',ms=7)
    g.plot(8.6,y,'o',color=fond,ms=10);g.plot([8.6,8.6],[y,y-.33],color=clair)
    g.fill([8.6,9.6,8.6],[y-.33,y-.25,y-.15],color='#ff7961')
for t,x,z,_,w,d,*_ in pieces:
    if t=='bois' and w==.12:
        j=round((z+67)/14);cy=j*1.35+(z+67-j*14)*.15
        g.plot([x+169,x+169],[cy-d*.075,cy+d*.075],color=or_,lw=4)
for i,(titre,sous) in enumerate([('45 bâtiments','dont la maison Mercier et l’horlogerie'),('259 points de fouille','79 existants et 180 supplémentaires'),('Six quartiers','autour de la ville et du complexe actuels')]):
    fig.text(.655,.354-.094*i,titre,color=or_,size=14,weight='bold')
    fig.text(.655,.322-.094*i,sous,color=clair,size=10)
fig.text(.045,.037,'PLAN DE CONCEPTION     /     Les accès et les collisions restent à vérifier dans Unreal Engine 5.6.',color='#a9b5b4',size=10)
fig.savefig(Path(__file__).with_name('Plan.png'),dpi=115,facecolor=fond)
