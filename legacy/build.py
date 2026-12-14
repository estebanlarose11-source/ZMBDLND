#!/usr/bin/env python3
"""ZMBLAND → dist/zmbland.html (un seul fichier : code + modèles + textures + ciel).

    python3 tools/build.py          (prépare ce qui manque dans assets/, puis assemble)
    python3 tools/build.py --dev    (sans minifier ; ouvrir dist/zmbland.html)
"""
import base64, json, pathlib, subprocess, sys
import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
A = ROOT / 'assets'
SRC = ROOT / 'art' / 'src'
TEX = ['leafy_grass', 'forest_ground_04', 'muddy_tracks', 'rock_face', 'rustic_stone_wall', 'plastered_stone_wall', 'weathered_brown_planks',
       'roof_slates_02', 'rough_wood', 'pine_bark', 'brown_mud_leaves_01']


def prep():
    (A / 'tex').mkdir(parents=True, exist_ok=True)
    for n in TEX:
        for m, q in (('diff', 82), ('nor', 90)):
            out = A / 'tex' / f'{n}_{m}.webp'
            if not out.exists():
                Image.open(SRC / 'tex' / n / f'{m}.jpg').convert('RGB').resize((1024, 1024), Image.LANCZOS).save(out, quality=q, method=6)
    nd = A / 'tex' / 'needles.webp'
    if not nd.exists() or nd.stat().st_mtime < (A / 'tex' / 'needles.png').stat().st_mtime:
        Image.open(A / 'tex' / 'needles.png').save(nd, quality=90, method=6)
    # zombies : textures rangées avec les modèles → tex/
    for v in ('civil', 'soldier', 'worker'):
        for m in ('col', 'arm'):
            s = A / 'models' / f'zombie_{v}_{m}.webp'
            d = A / 'tex' / f'zombie_{v}_{m}.webp'
            if s.exists() and (not d.exists() or d.stat().st_mtime < s.stat().st_mtime):
                d.write_bytes(s.read_bytes())
    sky = A / 'sky'; sky.mkdir(exist_ok=True)
    if not (sky / 'sky.hdr').exists():
        (sky / 'sky.hdr').write_bytes((SRC / 'hdri' / 'kloppenheim_02_1k.hdr').read_bytes())
    if not (sky / 'sky.webp').exists():
        # ciel du fond : la photo HDR 4k ramenée en image normale (lune comprise), un peu bleutée
        code = f'''
import bpy, numpy as np
from PIL import Image
im = bpy.data.images.load({str(SRC / 'hdri' / 'kloppenheim_02_4k.hdr')!r})
w, h = im.size
a = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1, :, :3]
a = a * 2.2
a = a / (1 + a)            # compression douce des lumières (la lune reste blanche)
a = np.clip(a, 0, 1) ** (1 / 2.2)
a[..., 2] *= 1.06; a[..., 0] *= 0.95
img = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((4096, 2048), Image.LANCZOS)
img.save({str(sky / 'sky.webp')!r}, quality=84, method=6)
'''
        subprocess.run([sys.executable, '-c', code], check=True)


def build(dev=False):
    js = ROOT / 'dist' / 'game.js'; js.parent.mkdir(exist_ok=True)
    cmd = [str(ROOT / 'node_modules' / '.bin' / 'esbuild'), str(ROOT / 'src' / 'game.js'), '--bundle', '--format=iife', '--target=es2022', '--outfile=' + str(js), '--log-level=warning']
    if not dev:
        cmd.append('--minify')
    subprocess.run(cmd, check=True)
    files = {}
    mime = {'.glb': 'model/gltf-binary', '.webp': 'image/webp', '.hdr': 'application/octet-stream', '.png': 'image/png'}
    for p in sorted(A.rglob('*')):
        rel = p.relative_to(A).as_posix()
        if p.is_dir() or rel.startswith('models/zombie_') or rel.endswith('needles.png'):
            continue
        files[rel] = f'data:{mime.get(p.suffix, "application/octet-stream")};base64,' + base64.b64encode(p.read_bytes()).decode()
    shell = (ROOT / 'src' / 'shell.html').read_text()
    code = js.read_text().replace('</script', '<\\/script')
    assets = 'window.__ZMB_ASSETS=' + json.dumps(files, separators=(',', ':')) + ';'
    html = shell.replace('<script>/*ASSETS*/</script>', '<script>' + assets + '</script>').replace('<script>/*GAME*/</script>', '<script>' + code + '</script>')
    out = ROOT / 'dist' / 'zmbland.html'
    out.write_text(html)
    sizes = sorted(((len(v) * 3 // 4, k) for k, v in files.items()), reverse=True)
    print('→', out, f'{out.stat().st_size / 1e6:.1f} Mo', '· plus gros :', ', '.join(f'{k} {s / 1e6:.1f}' for s, k in sizes[:6]))


if __name__ == '__main__':
    prep()
    build('--dev' in sys.argv)
