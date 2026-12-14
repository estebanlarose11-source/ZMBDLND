#!/usr/bin/env python3
"""ZMBLAND · La Brèche → dist/zmbland.html (un seul fichier : code + modèles + textures).

    python3 tools/build.py          (prépare les textures qui manquent dans assets/, puis assemble)
    python3 tools/build.py --dev    (sans minifier)
    python3 tools/build.py --release  (sans le mode test : points illimités, invincible, sans zombies)

Seuls les fichiers listés dans src/core/assets.js (MODELS, TEXTURES) sont intégrés.
L'ancienne version (le paysage) est dans legacy/.
"""
import base64, json, pathlib, re, subprocess, sys
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
A = ROOT / 'assets'
SRC = ROOT / 'art' / 'src'
SIZE = {'diff': 1024, 'nor': 512, 'arm': 512}     # textures légères (PC portable)


def manifest():
    js = (ROOT / 'src' / 'core' / 'assets.js').read_text()
    a = js.index('export const MODELS'); models = re.findall(r"'(\w+)'", js[a:js.index('];', a)])
    b = js.index('export const TEXTURES'); tb = js[b:js.index('];\n', b)]
    textures = [(n, re.findall(r"'(\w+)'", maps)) for n, maps in re.findall(r"\['(\w+)', \[([^\]]*)\]\]", tb)]
    c = js.index('export const SPRITES'); sprites = re.findall(r"'(\w+)'", js[c:js.index('];', c)])
    return models, textures, sprites


def prep(textures):
    (A / 'tex').mkdir(parents=True, exist_ok=True)
    for name, maps in textures:
        if name.startswith('zombie_'):
            for m in maps:   # textures des zombies : fabriquées par art/zombie.py, rangées avec le modèle
                s, d = A / 'models' / f'{name}_{m}.webp', A / 'tex' / f'{name}_{m}.webp'
                if s.exists() and (not d.exists() or d.stat().st_mtime < s.stat().st_mtime):
                    d.write_bytes(s.read_bytes())
            continue
        for m in maps:
            out = A / 'tex' / f'{name}_{m}.webp'
            if out.exists():
                continue
            src = SRC / 'tex' / name / f'{m}.jpg'
            if not src.exists():
                sys.exit(f'texture manquante : {src} (lancer python3 art/fetch.py {name})')
            n = SIZE.get(m, 512)
            Image.open(src).convert('RGB').resize((n, n), Image.LANCZOS).save(out, quality=84 if m == 'diff' else 90, method=6)


def build(models, textures, sprites, dev=False):
    js = ROOT / 'dist' / 'game.js'; js.parent.mkdir(exist_ok=True)
    cmd = [str(ROOT / 'node_modules' / '.bin' / 'esbuild'), str(ROOT / 'src' / 'main.js'), '--bundle', '--format=iife', '--target=es2022', '--outfile=' + str(js), '--log-level=warning']
    if not dev:
        cmd.append('--minify')
    # mode test (points illimités, invincible, sans zombies, réglés dans la pause) : dans la version de test,
    # pas dans une version publique (--release)
    cmd.append('--define:ZMB_TEST=' + ('false' if '--release' in sys.argv else 'true'))
    subprocess.run(cmd, check=True)
    mime = {'.glb': 'model/gltf-binary', '.webp': 'image/webp'}
    want = [f'models/{m}.glb' for m in models] + [f'tex/{n}_{m}.webp' for n, maps in textures for m in maps] + [f'zombies/{z}{n}.webp' for z in sprites for n in ('', '-n')]
    files = {}
    for rel in want:
        p = A / rel
        files[rel] = f'data:{mime[p.suffix]};base64,' + base64.b64encode(p.read_bytes()).decode()
    shell = (ROOT / 'src' / 'shell.html').read_text()
    code = js.read_text().replace('</script', '<\\/script')
    assets = 'window.__ZMB_ASSETS=' + json.dumps(files, separators=(',', ':')) + ';'
    html = shell.replace('<script>/*ASSETS*/</script>', '<script>' + assets + '</script>').replace('<script>/*GAME*/</script>', '<script>' + code + '</script>')
    out = ROOT / 'dist' / 'zmbland.html'
    out.write_text(html)
    # version « web » : la page + ses fichiers à côté (pour la mettre en ligne, chaque fichier chargé à part)
    web = ROOT / 'dist' / 'web'
    if web.exists():
        import shutil; shutil.rmtree(web)
    glb = {k: v for k, v in files.items() if k.endswith('.glb')}   # les .glb ne sont pas servis partout : rangés dans un .js
    for rel in want:
        if rel in glb: continue
        d = web / 'assets' / rel; d.parent.mkdir(parents=True, exist_ok=True); d.write_bytes((A / rel).read_bytes())
    web.mkdir(parents=True, exist_ok=True)
    (web / 'models.js').write_text('window.__ZMB_ASSETS=' + json.dumps(glb, separators=(',', ':')) + ';')
    (web / 'index.html').write_text(shell.replace('<script>/*ASSETS*/</script>', '<script src="models.js"></script>').replace('<script>/*GAME*/</script>', '<script>' + code + '</script>'))
    sizes = sorted(((len(v) * 3 // 4, k) for k, v in files.items()), reverse=True)
    print('→', out, f'{out.stat().st_size / 1e6:.1f} Mo', '· plus gros :', ', '.join(f'{k} {s / 1e6:.1f}' for s, k in sizes[:5]))


if __name__ == '__main__':
    mo, tx, sp = manifest()
    prep(tx)
    build(mo, tx, sp, '--dev' in sys.argv)
