"""Plan métrique. Python 3, sans module externe. X est, Z sud."""
import random, json
from pathlib import Path
ROOT=Path(__file__).resolve().parent
src=Path('unreal/ZMBLAND/Source/ZMBLAND')
zones=[
 ('Résidences',-197,17,-76,119),
 ('Industrie',132,-85,253,17),
 ('Centre-ville',132,17,253,119),
 ('Gare',132,119,253,192),
 ('Bois des Pins',-197,-85,-76,17),
 ('Secteur militaire',-197,192,253,315)]
lieux=[('Maison Mercier',-180,43),('Usine',210,-61),('Horlogerie',185,65),
 ('Bijouterie',235,101),('Gare',185,145),('Mini-golf',-169,-53),('Poste militaire',45,246)]
sites=[];pieces=[];butin=[];noms=[];routes=[]
def bloc(m,x,z,y,w,d,h,collision=True,interieur=False):
    pieces.append((m,x,z,y,w,d,h,int(collision),int(interieur)))
def route(x,z,w,d):
    routes.append((x,z,w,d))
    bloc('route',x,z,.006,w,d,.012,False)
def maison(x,z,nom,groupe):
    i=len(sites)
    sites.append((x,z,nom,groupe))
    w,d,h=[(14,12,3.8),(18,14,5.6),(16,12,4.4),(16,12,4.6),(12,10,3.4),(16,12,3.8)][groupe]
    mat=['enduit','acier','brique','beton','bois','kaki'][groupe]
    # Deux sorties opposées et un passage traversant de 2,8 m.
    for s in (-1,1):
        bloc(mat,x+s*w/2,z,h/2,.24,d,h)
        for t in (-1,1):
            bloc(mat,x+t*(w/4+.70),z+s*d/2,h/2,w/2-1.4,.22,h)
        bloc('acier',x,z+s*d/2,h/2+1.25,2.8,.24,h-2.5)
        for t in (-1,1):
            bloc('verre',x+t*w*.30,z+s*(d/2+.13),1.68,2.4,.055,1.28,False)
            bloc('acier',x+t*w*.30,z+s*(d/2+.165),1.68,.09,.04,1.32,False)
    bloc('toit',x,z,h+.1,w+.65,d+.65,.22)
    bloc('acier',x,z-d/2-.65,2.9,4.6,1.4,.09,False)
    noms.append((nom,x,z-d/2-.17,2.65,-90))
    choix=[['bureau','chevet','armoire','commode'],['outils','caisse','casier','caisse'],
           ['comptoir','bureau','classeur','casier'],['casier','outils','caisse','medic'],
           ['caisse','outils','medic','casier'],['caisse_mil','munitions','casier','medic']][groupe]
    for j,k in enumerate(choix):
        sx=(-1 if j<2 else 1)
        px=x+sx*(w/2-.62);pz=z+(-1 if j%2 else 1)*d*.24
        ht={'casier':1.94,'armoire':1.94,'classeur':1.45,'bureau':.86,'comptoir':1.02}.get(k,.62)
        bloc('acier' if ht>1.1 else 'bois',px,pz,ht*.5,.72,1.25,ht,True,True)
        butin.append(dict(id=f'q6_{i:02}_{j}',sorte=k,nom={'bureau':'le bureau','casier':'le casier','armoire':"l’armoire",'chevet':'le chevet','commode':'la commode','classeur':'le classeur','comptoir':'le comptoir','medic':'la boîte de soins','munitions':'la caisse de munitions','outils':'la boîte à outils'}.get(k,'la caisse'),x=round(px,3),z=pz,h=min(ht,1.07),y=0,duree=1.1,avant_x=round(px-sx*1.04,3),avant_z=pz,yaw=-sx*1.5708))
    if nom=='Horlogerie':
        butin[-1].update(nom="le coffre de l’horlogerie",sorte='caisse_mil',cadenas=True,x=x+2.6,z=z,h=.84,avant_x=x+2.6,avant_z=z-1.08,yaw=3.14159)
        noms.append(('10 h 10',x-3.4,z-d/2-.23,2.77,-90))
        bloc('acier',x+2.6,z, .58,1.15,1.05,1.16,True,True)
        bloc('verre',x+2.6,z-.54,.62,.9,.05,.92,False,True)
    if nom=='Bijouterie':
        for n,(quoi,sorte,cad) in enumerate((('la vitrine des montres','comptoir',False),('le tiroir du bijoutier','bureau',False),
                                             ('le meuble des écrins','classeur',False),('le coffre du bijoutier','caisse_mil',True))):
            butin[n-4].update(nom=quoi,sorte=sorte)
            if cad:butin[n-4]['cadenas']=True
    if groupe==0:
        for t in (-1,1):bloc('haie',x+t*8.6,z,.6,.35,14,1.2)
    if groupe==1:
        bloc('acier',x+6,z+4,h+1.7,1.15,1.15,3.4)
def plan():
    if sites:return
    # Sol sous les raccords de chaussée, sans toucher au sol du jeu initial.
    for x,z,w,d in [(-136.5,53.5,121,277),(192.5,53.5,121,277),(28,253.5,450,123)]:
        bloc('terrain',x,z,-.28,w,d,.52)
    for x in (-197,253):bloc('beton',x,115,1.65,.55,400,3.3)
    for x in (-136.5,192.5):
        bloc('beton',x,-85,1.65,121,.55,3.3)
        bloc('barrage',x,119,2.2,121.5,.9,4.4)
        for z in (25,85):route(x,z,121,7)
    # La rue du sud s'arrête aux avenues : au-delà elle traversait les jardins et les maisons du chapitre 1.
    route(-152.5,157,89,7);route(210.5,157,85,7)
    for x in (-76,132):bloc('beton',x,-34,1.65,.5,102,3.3)
    bloc('beton',28,315,1.65,450,.55,3.3)
    for x in (-111,171):
        route(x,17,6,197);route(x,186,6,125)
    for z in (205,264,298):route(28,z,446,7)
    route(29,251,7,118)
    for x in (-166.5,-139.5,197.5,222.5):route(x,0,4,162)
    for g,xs,zs,labels in [
      (0,[-180,-153,-126],[43,65,101],['Maison Mercier','Garage','Résidence des Lilas','Pavillon','Épicerie','Logements','Garage nord','Atelier vélo','Maison du garde']),
      (1,[185,210,235],[-61,-31,-2],['Dépôt','Usine','Atelier mécanique','Entrepôt','Maintenance','Archives','Magasin de pièces','Hangar','Vestiaires']),
      (2,[185,210,235],[43,65,101],['Mairie','Banque','Café','Horlogerie','Restaurant','Quincaillerie','Librairie','Boulangerie','Bijouterie']),
      (3,[185,210,235],[145,176],['Gare','Billetterie','Consigne','Maintenance voies','Bagages','Aiguillage']),
      (4,[-181,-149,-116],[-7],['Cabane','Accueil du camping','Infirmerie']),
      (5,[-64,29,116],[246,282,308],['Dortoir','Poste militaire','Dépôt','Cantine','Transmissions','Infirmerie','Atelier','Commandement','Réserve'])]:
        for idx,label in enumerate(labels):
            x=xs[idx%3];z=zs[idx//3]
            if g==5 and x==29:x=45
            if g==5 and z==308:z=306
            maison(x,z,label,g)
    # Trois greens parallèles et un kiosque à l'ouest.
    for j,z in enumerate((-67,-53,-39)):
        bloc('green',-169,z,.032,20,6,.064)
        for s in (-1,1):
            bloc('bois',-169,z+s*3,.14,20.2,.13,.2,False)
            bloc('bois',-169+s*10,z,.14,.13,6,.2,False)
        bloc('trou',-160.4,z,.067,.40,.40,.006,False)
        bloc('blanc',-160.4,z,.72,.035,.035,1.35,False)
        bloc('drapeau',-160.1,z,1.27,.6,.025,.31,False)
        noms.append((str(j+1),-160.4,z,1.77,180))
    for x in (-191,-185):
        for z in (-57,-49):bloc('bois',x,z,1.5,.18,.18,3)
    bloc('toit',-188,-53,3.1,7,9,.24)
    noms.append(('Le parcours du collègue',-184.8,-53,2.75,0))
    for z in (128,164):
        for t in (-.72,.72):bloc('acier',211,z+t,.06,73,.1,.12,False)
        for x in range(175,248,2):bloc('bois',x,z,.035,.21,2.45,.07,False)
        for x in (186,210,234):
            bloc('acier',x,z,.18,16,2.8,.36)
            bloc('toit',x,z,3.14,16,2.8,.21)
            for t in (-1,1):
                for l in (-1,1):bloc('kaki',x+l*4.5,z+t*1.3,1.7,7,.13,2.7)
            for t in (-1,1):
                for n in range(2):bloc('acier',x,z+t*(1.55+n*.4),.12-.06*n,2,.48,.24-.12*n)
    for x,z,d in [(-169,-51.95,3.8),(-172,-40.3,3.2),(-166,-37.7,3.2)]:bloc("bois",x,z,.17,.12,d,.22,False)
    # Chemins et arbres en lisière. Aucun arbre dans une pièce ou sur le parcours.
    rng=random.Random(822)
    for i in range(950):
        x,z=(rng.uniform(-194,250),rng.uniform(-82,312))
        if not ((x<-78 and z<-18) or (x<-115 and 124<z<190) or z>224):continue
        if -194<x<-156 and -74<z<-32:continue
        if any(abs(x-a)<w/2+2 and abs(z-b)<d/2+2 for a,b,w,d in routes):continue
        if any(abs(x-a)<13 and abs(z-b)<11 for a,b,*_ in sites):continue
        bloc('sapin',round(x,2),round(z,2),0,1,1,round(rng.uniform(5,11),1),False)
    # Dépôts en périphérie et protections du poste sud. Laisser le passage des rues.
    for x in (-178,-154,-128,168,195,222):
        for z in (236,282):
            for d in (-4,4):
                bloc('kaki',x,z+d,1.35,11.8,2.4,2.7)
                for k in (-5.6,5.6):bloc('acier',x+k,z+d,1.35,.17,2.5,2.75,False)
    for x in (-64,45,116):
        for d in (-12,12):
            bloc('barrage',x+d,246,1.,.6,18,2)
    for x,z in [(-145,-66),(-133,-41),(-96,-56),(-101,-31)]:
        bloc('kaki',x,z,.75,3,3,1.5)
        bloc('toit',x,z,1.64,3.4,3.4,.3)
    # Liaisons locales sur le même côté du barrage, sans traverser le complexe.
    assert len(butin)==180 and len(set(p['id'] for p in butin))==180

def exporter(dst):
    plan()
    def chaine(t):
        return 'TEXT("'+t+'")'
    def ligne(vals):
        return '{'+','.join(chaine(x) if isinstance(x,str) else str(round(x,4)) for x in vals)+'},\n'
    def table(nom,kind,vals):
        return 'static const '+kind+' '+nom+'[] = {\n'+''.join(map(ligne,vals))+'};\n'
    data=table('Elements','FElementQ',pieces)+table('Panneaux','FNomQ',noms)
    (dst/'ZPlan.inl').write_text(data,encoding='utf8')
    rects=[(-197,-85,-76,192,0),(132,-85,253,192,0),(-197,192,253,315,0)]
    rects.extend((x-w/2,z-d/2,x+w/2,z+d/2,1) for x,z,w,d in routes)
    rects.extend((x-7,z-6,x+7,z+6,2) for x,z,*_ in sites)
    rects.extend([(-179,-70,-159,-36,3),(-197,118,-76,120,4),(132,118,253,120,4)])
    (dst/'ZRects.inl').write_text(''.join(map(ligne,rects)),encoding='utf8')

def verifier():
    plan()
    assert len(sites)==45 and len(butin)==180
    for m,x,z,y,w,d,h,c,t in pieces:
        if c and m not in ('terrain','barrage','beton'):
            assert (x+w/2<=-76 or x-w/2>=132 or z-d/2>=192), (m,x,z)
    # Accessibilité par marche au sol. Résolution de 50 cm, dégagement de 34 cm.
    from collections import deque
    import math
    def point(x,z):return round(x*2),round(z*2)
    murs=set()
    for m,x,z,y,w,d,h,c,t in pieces:
        if not c or m=='terrain' or y-h/2>1.8 or y+h/2<.30:continue
        for i in range(math.ceil((x-w/2-.34)*2),math.floor((x+w/2+.34)*2)+1):
            for j in range(math.ceil((z-d/2-.34)*2),math.floor((z+d/2+.34)*2)+1):murs.add((i,j))
    starts=[(-78,25),(134,25),(28,194)]
    q=deque(point(x,z) for x,z in starts);vus=set(q)
    while q:
        i,j=q.popleft()
        for x,z in ((i-1,j),(i+1,j),(i,j-1),(i,j+1)):
            if not (-394<x<506 and -170<z<630) or (-152<=x<=264 and z<=384):continue
            if (x,z) not in murs and (x,z) not in vus:
                vus.add((x,z));q.append((x,z))
    for p in butin:assert point(p['avant_x'],p['avant_z']) in vus,p
    for z in (-67,-53,-39):assert point(-177.6,z) in vus
    assert all((i,238) in murs for i in range(-393,506) if i<-152 or i>264)
    print('45 bâtiments, 180 accès de fouille, 3 départs et deux prolongements du barrage vérifiés en 2D')

def installer():
    import tempfile
    verifier()
    data=Path('unreal/ZMBLAND/Content/Data')
    def lire(p):return json.loads((data/p).read_text(encoding='utf8'))
    jeu=lire('jeu.json')
    pop=lire('population.json')
    assert all(p['sorte'] in jeu['fouille_tables'] for p in butin)
    if any(p['id'].startswith('q6_') for p in jeu['fouille']):raise ValueError('Extension déjà présente')
    if any(z.get('quartier','').startswith('q6_') for z in pop['zombies']):raise ValueError('Population déjà présente')
    jeu['fouille'].extend(butin)
    for i,(x,z,nom,g) in enumerate(sites):
        if i%3==1:
            groupe='q6_'+str(g)
            typez=['civil','ouvrier','employee','policier','ouvrier','soldat'][g]
            pop['zombies'].append(dict(x=x,z=z,y=0,yaw=0,type=typez,sorte='ville',quartier=groupe,kind='walk',speed=1.1,hp=180,dmg=1,pose=''))
            pop['par_quartier'][groupe]=pop['par_quartier'].get(groupe,0)+1
    changements={}
    def modifier(rel,avant,apres):
        f=src/rel
        s=changements.get(f) or f.read_text(encoding='utf8')
        if s.count(avant)!=1 or apres in s:raise ValueError('Point d’intégration incompatible : '+rel)
        changements[f]=s.replace(avant,apres)
    monde='Monde/ZMondeSubsystem.cpp'
    modifier(monde,'#include "Monde/ZRefuge.h"','#include "Monde/ZRefuge.h"\n#include "Monde/ZQuartiers.h"')
    modifier(monde,'AZRefuge::SpawnAll(W);','AZRefuge::SpawnAll(W);\n\tW->SpawnActor<AZQuartiers>(AZQuartiers::StaticClass(), FTransform::Identity, Sp);')
    modifier('Outils/ZEditorOutils.cpp','Box = Box.ExpandBy(Marge);','Box += FBox(ZCoord::ToUE(-197., -1., -85.), ZCoord::ToUE(253., 15., 315.));\n\tBox = Box.ExpandBy(Marge);')
    carte='Interface/ZCarte.cpp'
    modifier(carte,'X0 = -80.0, Z0 = -74.0, X1 = 136.0, Z1 = 196.0','X0 = -201.0, Z0 = -89.0, X1 = 257.0, Z1 = 319.0')
    marker='const ZCarte::FLieu LieuxDef[] = {'
    modifier(carte,marker,marker+''.join('\n\t\t{ TEXT("'+n+'"), FVector2D('+str(x)+'.0, '+str(z)+'.0) },' for n,x,z in lieux))
    marker='if (V.IsValid())'
    modifier(carte,marker,'''struct FRectQ { double A,B,C,D; int32 Type; };
    static const FRectQ Quartiers[] = {
        #include "Monde/ZRects.inl"
    };
    const FColor PaletteQ[] = { FColor(46,52,44), FColor(87,86,79), FColor(122,107,81), FColor(48,103,71), FColor(160,94,58) };
    for (const auto& R : Quartiers) Fill(R.A,R.B,R.C,R.D,PaletteQ[R.Type]);
    if (V.IsValid())''')
    for nom,j in [('jeu',jeu),('population',pop)]:
        changements[data/(nom+'.json')]=json.dumps(j,ensure_ascii=False,indent=('\t' if nom=='population' else 1))+'\n'
    with tempfile.TemporaryDirectory() as tmp:
        exporter(Path(tmp))
        for nom in ['ZQuartiers.h','ZQuartiers.cpp','ZParcours.h','ZPlan.inl','ZRects.inl']:
            dest=src/'Monde'/nom
            if dest.exists():raise FileExistsError(dest)
            changements[dest]=((Path(tmp) if nom.endswith('.inl') else ROOT)/nom).read_text(encoding='utf8')
    avant={p:p.read_bytes() if p.exists() else None for p in changements}
    try:
        for p,s in changements.items():p.write_bytes(s.encode('utf8'))
    except BaseException:
        for p,contenu in avant.items():
            if contenu is not None:p.write_bytes(contenu)
            elif p.exists():p.unlink()
        raise
    print(len(jeu['fouille']),'points de fouille au total. Recompiler et reconstruire la navigation.')
if __name__=='__main__':
    import sys
    if sys.argv[1:]==['--appliquer']:installer()
    else:verifier()
