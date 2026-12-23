#!/usr/bin/env python3
"""Prépare les fichiers du jeu pour un disque dur ordinaire (HDD).

    python3 tools/fluide.py <dossier de build>      (appelé par tools/windows.sh, après l'export)

1. Chaque grande texture est coupée en deux : une version de 256 points, gardée dans TheLastBreath.pck (le jeu démarre
   avec), et le reste dans TheLastBreath-hd1.bin, -hd2.bin (1,9 Go au plus chacun, limite de l'installateur), que
   scripts/flux.gd charge pendant la partie, le plus proche du joueur d'abord.
2. TheLastBreath.pck est rangé dans l'ordre où le jeu lit ses fichiers au lancement (tools/ordre.txt, fait par
   tools/ordre.sh) : le disque lit tout d'un trait au lieu de sauter d'un fichier à l'autre.
"""
import hashlib, json, os, re, struct, sys
D = sys.argv[1]; LEGER = 256; MAX = 1_900_000_000
BLOC = {17: 8, 18: 16, 19: 16, 20: 8, 21: 16, 22: 16}          # octets par carré de 4 × 4 (Image.Format)
# lues point par point par le jeu, ou dessinées à plat : jamais coupées
ENTIER = re.compile(r'assets/(decals|docs|repliques|radio|quartiers_|nature/pelouse|aero_tex/carte|rues|horde|ui|police)|_carte|height|relief')
ICI = os.path.dirname(os.path.abspath(__file__))

def paquet(f):
    """Les fichiers d'un .pck : {chemin: (décalage, taille, empreinte, options)}."""
    b = open(f, 'rb'); tete = b.read(112); assert tete[:4] == b'GDPC'
    ver, = struct.unpack('<I', tete[4:8]); opt, base = struct.unpack('<IQ', tete[20:32]); assert ver >= 3, ver
    rep, = struct.unpack('<Q', tete[32:40]); b.seek(rep); n, = struct.unpack('<I', b.read(4)); F = {}
    for _ in range(n):
        l, = struct.unpack('<I', b.read(4)); p = b.read(l).rstrip(b'\0').decode(); o, t = struct.unpack('<QQ', b.read(16))
        F[p] = (o + (base if opt & 2 else 0), t, b.read(16), struct.unpack('<I', b.read(4))[0], b)
    return tete, F

def lire(e): e[4].seek(e[0]); return e[4].read(e[1])

tete, F = paquet(f'{D}/TheLastBreath.pck')
if os.path.exists(f'{D}/TheLastBreath_textures.pck'):
    for p, e in paquet(f'{D}/TheLastBreath_textures.pck')[1].items(): F.setdefault(p, e)
propre = lambda p: p.replace('res://', '')
F = {propre(p): e for p, e in F.items()}

# texture importée → son fichier d'origine (c'est sous ce nom que le jeu la connaît)
origine = {}
for p, e in F.items():
    if p.endswith('.import'):
        for m in re.finditer(r'path[^=\n]*="res://([^"]+\.ctex)"', lire(e).decode('utf8', 'ignore')): origine[m.group(1)] = p[:-7]

ordre = [l.strip() for l in open(ICI + '/ordre.txt')]
suite = [l.strip() for l in open(ICI + '/ordre_aero.txt')]            # le chapitre 2, rangé juste après le 1
vus = set(ordre); ordre += [p for p in suite if p not in vus]; chap2 = {p for p in suite if p not in vus}; rang = {p: i for i, p in enumerate(ordre)}
def cle(p):
    q = re.sub(r'\.gdc$', '.gd', p)
    petit = '.godot/exported/' in p or '/shader_cache/' in p or F[p][1] < 65536 and not p.endswith(('.ctex', '.scn', '.res', '.sample', '.oggvorbisstr'))
    return (0, 0, p) if petit else ((1, rang[q], p) if q in rang else (2, 0, p))
noms = sorted((p for p in F if p != 'data/hd.json'), key=cle)

index = {}; hd_n = 0; hd = None; hd_pos = 0
def coupe(p, x):
    """Rend la version légère d'un .ctex et range ses grands niveaux dans le fichier HD."""
    global hd, hd_n, hd_pos
    if x[:4] != b'GST2' or p not in origine or ENTIER.search(origine[p]): return x
    fmt_, w, h, mips, fmt = struct.unpack('<IHHII', x[36:52])
    if fmt_ != 0 or not mips or fmt not in BLOC: return x
    k = pos = 0; a, b = w, h
    while max(a, b) > LEGER and a % 8 == 0 and b % 8 == 0 and k < mips:
        pos += ((a + 3) // 4) * ((b + 3) // 4) * BLOC[fmt]; a //= 2; b //= 2; k += 1
    if k == 0: return x
    tot = 0; c, d = w, h
    for _ in range(mips + 1): tot += ((c + 3) // 4) * ((d + 3) // 4) * BLOC[fmt]; c = max(1, c // 2); d = max(1, d // 2)
    assert tot == len(x) - 52, (p, tot, len(x))
    if hd is None or hd_pos + pos > MAX:
        hd_n += 1; hd_pos = 0; hd = open(f'{D}/TheLastBreath-hd{hd_n}.bin', 'wb')
    hd.write(x[52:52 + pos]); index['res://' + origine[p]] = [hd_n, hd_pos, pos, w, h, a, b, fmt, 'res://' + p]; hd_pos += pos
    return x[:36] + struct.pack('<IHHII', fmt_, a, b, mips - k, fmt) + x[52 + pos:]

tmp = f'{D}/neuf.pck'; s = open(tmp, 'wb'); s.write(tete); R = []; debut = 0
def ajoute(p, x, opt=0):
    s.write(b'\0' * (-s.tell() % 32)); R.append((p, s.tell(), len(x), hashlib.md5(x).digest(), opt)); s.write(x)
base = 0
for p in noms:
    ajoute(p, coupe(p, lire(F[p])) if p.endswith('.ctex') else lire(F[p]), F[p][3])
    if cle(p)[0] < 2 and re.sub(r'\.gdc$', '.gd', p) not in chap2: debut = s.tell()
if hd: hd.close()
# shaders que l'export ne sait pas compiler (matières du moteur, écrans) : pris dans une partie jouée ici (tools/shaders.sh)
for d_, _, fs in os.walk(ICI + '/shaders'):
    for f in sorted(fs):
        q = '.godot/shader_cache/' + os.path.relpath(d_ + '/' + f, ICI + '/shaders').replace(os.sep, '/')
        if f.endswith('.cache') and q not in F: ajoute(q, open(d_ + '/' + f, 'rb').read())
# ce que le chapitre 2 lit au lancement : les morceaux du paquet, ceux qui se touchent presque réunis
lus = set(suite); M = []
for p, o, t, _, _ in R:
    if re.sub(r'\.gdc$', '.gd', p) in lus or cle(p)[0] == 0 if p in F else False:
        if M and o - M[-1][1] < 2_000_000: M[-1][1] = o + t
        else: M.append([o, o + t])
ajoute('data/hd.json', json.dumps({'debut': debut, 'suite': M, 'textures': index}, separators=(',', ':')).encode())
s.write(b'\0' * (-s.tell() % 32)); rep = s.tell(); s.write(struct.pack('<I', len(R)))
opt, = struct.unpack('<I', tete[20:24])
for p, o, t, m, f in R:
    q = p.encode(); q += b'\0' * (-len(q) % 4); s.write(struct.pack('<I', len(q)) + q + struct.pack('<QQ', o, t) + m + struct.pack('<I', f))
s.seek(24); s.write(struct.pack('<QQ', 0, rep)); s.close()
for e in F.values(): e[4].close()
os.replace(tmp, f'{D}/TheLastBreath.pck')
if os.path.exists(f'{D}/TheLastBreath_textures.pck'): os.remove(f'{D}/TheLastBreath_textures.pck')
print(f'{len(R)} fichiers · {len(index)} textures en deux temps · lancement {debut >> 20} Mo · jeu {os.path.getsize(D + "/TheLastBreath.pck") >> 20} Mo · {hd_n} fichiers HD')
