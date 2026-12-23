X=lambda x:x+1340; Z=lambda z:z+880
zones=[ # n, titre, sous, ancre(x,z), étiquette(x,z), align
(1,"Crash de l'hélicoptère","Point d'entrée · épave, trousse, munitions",(-585,-690),(-540,-640),"start"),
(2,"Fret A et B","Première vraie arme : SPAS-12",(-960,-430),(-1235,-312),"start"),
(3,"Zone des voiturettes","Remplace le camp · 5 voiturettes, atelier, clé au bureau",(-875,400),(-1235,560),"start"),
(4,"Route verte","1,3 km en voiturette, sans obstacle",(-500,212),(-800,300),"start"),
(5,"Le Satellite","Valises, armes légères, boîte mystère, scène",(-470,-30),(-1235,-128),"start"),
(6,"Terminal 2","Pharmacie : soigner Élise",(152,199),(-190,330),"start"),
(7,"Hôtel des survivants","AU-DESSUS du terminal 2 · chef, chambres, terrasse",(230,170),(500,262),"start"),
(8,"Sous-sols du terminal 1","Courant, laboratoire, dossier d'Élise",(304,-122),(500,-262),"start"),
(9,"Tour de contrôle","Vigie à 70 m · radio, fusil de précision",(-110,0),(-420,-245),"start"),
(10,"Dépôt de carburant","60 secondes de siège à la pompe",(935,528),(640,640),"start"),
(11,"Hangar 3 · petit avion","Faire le plein, décollage à l'aube",(1005,-438),(700,-585),"start"),
]
chemin=[(-585,-690),(-700,-520),(-790,-360),(-875,-300),(-875,330)]
suite=[(-262,0),(-370,71)]
apres=[(-204,97),(-70,97),(40,150),(152,199),(146,161),(230,170)]
fin=[[(230,170),(330,60),(304,-122)],[(304,-122),(120,-60),(-106,10)],[(-106,10),(-20,470),(560,560),(925,528)],[(925,528),(600,330),(560,-330),(1005,-420)]]
def ch(p): # courbe douce
    P=[(X(a),Z(b)) for a,b in p]; s="M%g,%g"%P[0]
    for i in range(1,len(P)-1):
        a=P[i]; b=P[i+1]; s+=" Q%g,%g %g,%g"%(a[0],a[1],(a[0]+b[0])/2 if i<len(P)-2 else b[0],(a[1]+b[1])/2 if i<len(P)-2 else b[1])
    if len(P)==2: s+=" L%g,%g"%P[1]
    return s
def dr(p): return "M"+" L".join("%g,%g"%(X(a),Z(b)) for a,b in p)
o=[]
o.append('<rect x="%g" y="%g" width="180" height="36" fill="#f0b03a" fill-opacity=".85" stroke="#ffe3a4" stroke-width="3"/>'%(X(120),Z(152)))
o.append('<rect x="%g" y="%g" width="196" height="150" rx="6" fill="#58c98a" fill-opacity=".2" stroke="#7be3ab" stroke-width="3" stroke-dasharray="12 8"/>'%(X(-973),Z(334)))
for p in (chemin,): o.append('<path d="%s" class="r pied"/>'%dr(p))
o.append('<path d="%s" class="r vert"/>'%dr([(-875,330),(-875,174),(-604,174),(-604,212),(-204,212),(-204,0),(-262,0)]))
o.append('<path d="%s" class="r pied"/>'%dr([(-262,0),(-350,0),(-370,71)]))
o.append('<path d="%s" class="r pied"/>'%dr([(-360,75),(-262,8)]))
o.append('<path d="%s" class="r vert"/>'%dr([(-204,97),(-70,97)]))
o.append('<path d="%s" class="r pied"/>'%dr([(-70,97),(20,97),(60,199),(140,199)]))
for p in fin: o.append('<path d="%s" class="r suite"/>'%dr(p))
o.append('<path d="%s" class="r envol"/>'%dr([(1005,-405),(1005,-330),(1210,-330),(1210,-770),(-1100,-770)]))
# scène et boîte
o.append('<g transform="translate(%g,%g)"><circle r="15" fill="#fff"/><path d="M-5,-8 L9,0 L-5,8Z" fill="#111"/></g>'%(X(-370.7),Z(70.9)))
o.append('<g transform="translate(%g,%g)"><rect x="-15" y="-15" width="30" height="30" rx="5" fill="#c56bff"/><text y="9" text-anchor="middle" font-size="25" font-weight="700" fill="#fff">?</text></g>'%(X(-530),Z(-7)))
for x,z in ((-440,3),(-335,-8),(-1038,-410),(215,-170),(262,214),(700,455),(-128,-16)): o.append('<g transform="translate(%g,%g)"><circle r="11" fill="#e5533d" stroke="#fff" stroke-width="2.5"/><path d="M-5,0H5M0,-5V5" stroke="#fff" stroke-width="2.6"/></g>'%(X(x),Z(z)))
for x,z in ((-289,-8),(-100,97),(900,500),(860,-395)): o.append('<rect x="%g" y="%g" width="18" height="12" rx="3" fill="#7be3ab"/>'%(X(x)-9,Z(z)-6))
for n,t,s,a,e,al in zones:
    x,y=X(a[0]),Z(a[1]); ex,ey=X(e[0]),Z(e[1]); w=max(len(t)*21+30,len(s)*13.4+30)+62
    cx=min(max(x,ex),ex+w); cy=ey-44 if y<ey-44 else (ey+44 if y>ey+44 else y)
    o.append('<path d="M%g,%g L%g,%g" stroke="#fff" stroke-width="2.5" opacity=".75"/>'%(x,y,cx,cy))
    o.append('<circle cx="%g" cy="%g" r="24" fill="#f4f1e6" stroke="#10130f" stroke-width="4"/><text x="%g" y="%g" text-anchor="middle" class="b" font-size="33" fill="#10130f">%d</text>'%(x,y,x,y+12,n))
    o.append('<g transform="translate(%g,%g)"><rect width="%g" height="88" y="-44" rx="8" fill="#10130f" fill-opacity=".93" stroke="#f4f1e6" stroke-opacity=".35" stroke-width="2"/><text x="34" y="17" text-anchor="middle" class="b" font-size="48" fill="#f0b03a">%d</text><text x="66" y="-3" class="b" font-size="42" fill="#f4f1e6">%s</text><text x="66" y="29" font-size="24" fill="#c9cabd">%s</text></g>'%(ex,ey,w,n,t,s))
plan="\n".join(o)
et=["Crash de l'hélico","Zone voiturettes","Tarmac · route verte","Satellite","Terminal 2 + hôtel","Extraction finale"]
de=["Élise blessée, une arme au fret","clé, première voiturette","1,3 km, conducteur + passager","butin, boîte mystère, scène","survivants au-dessus du terminal","dossier, tour, carburant, avion"]
fl="".join('<div class="p"><b>%s</b><span>%s</span></div>%s'%(a,b,'<i></i>' if k<5 else '') for k,(a,b) in enumerate(zip(et,de)))
open('plan.html','w').write('''<!doctype html><meta charset=utf-8><style>@font-face{font-family:B;src:url(BebasNeue.woff2)}@font-face{font-family:I;src:url(Inter-Regular.otf)}@font-face{font-family:I;font-weight:700;src:url(Inter-Bold.otf)}
body{margin:0;background:#141812;color:#f4f1e6;font-family:I;width:2680px}.b{font-family:B;letter-spacing:.5px}header{padding:44px 60px 34px}h1{font:400 92px/1 B;margin:0}h1 small{font:400 34px I;color:#b9bbac;margin-left:26px}
.f{display:flex;align-items:center;margin-top:30px}.p{flex:1;background:#20261c;border-top:6px solid #f0b03a;padding:16px 20px;height:92px}.p b{font:400 42px/1 B;display:block}.p span{font-size:23px;color:#c9cabd}.f i{width:0;border:20px solid transparent;border-left-color:#f0b03a;border-right:0;margin:0 11px}
.r{fill:none;stroke-width:9;stroke-linejoin:round;stroke-linecap:round}.pied{stroke:#f4f1e6;stroke-dasharray:2 17}.vert{stroke:#4fe08a;stroke-width:12}.suite{stroke:#f0b03a;stroke-dasharray:20 16;stroke-width:7}.envol{stroke:#6db8ff;stroke-dasharray:36 14;stroke-width:9}
footer span{white-space:nowrap}footer{display:flex;gap:34px;padding:30px 60px 40px;font-size:24px;align-items:center}footer span{display:flex;align-items:center;gap:14px}svg text{font-family:I}svg text.b{font-family:B}</style>
<header><h1>Chapitre 2 · Le Pont aérien <small>plan de l'aéroport tel qu'il est construit, 2,6 × 1,7 km, 98 avions</small></h1><div class=f>'''+fl+'''</div></header>
<svg width=2680 height=1760 viewBox="0 0 2680 1760"><image href="carte.png" width=2680 height=1760 />'''+plan+'''</svg>
<footer><span><svg width=70 height=14><path d="M6,7H64" class="r pied"/></svg>à pied</span><span><svg width=70 height=14><path d="M6,7H64" class="r vert"/></svg>route des voiturettes</span><span><svg width=70 height=14><path d="M6,7H64" class="r suite"/></svg>suite de l'histoire, chemin libre</span><span><svg width=80 height=14><path d="M6,7H74" class="r envol"/></svg>décollage</span>
<span><svg width=30 height=30><circle cx=15 cy=15 r=13 fill=#e5533d /><path d="M9,15H21M15,9V21" stroke=#fff stroke-width=3 /></svg>arme à trouver</span><span><svg width=30 height=30><rect width=30 height=30 rx=5 fill=#c56bff /><text x=15 y=24 text-anchor=middle font-size=25 font-weight=700 fill=#fff>?</text></svg>petite boîte mystère</span><span><svg width=30 height=30><circle cx=15 cy=15 r=14 fill=#fff /><path d="M10,7L24,15L10,23Z" fill=#111 /></svg>scène « lumière au loin »</span><span><svg width=26 height=18><rect width=26 height=18 rx=4 fill=#7be3ab /></svg>autres voiturettes</span></footer>''')
