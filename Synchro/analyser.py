"""Construit les courbes Parole à partir des 71 nouvelles prises."""
import argparse
import array
import hashlib
import json
import math
from pathlib import Path
import subprocess
import sys

HZ = 30
RATE = 16000
LISTE = Path(__file__).resolve().parents[1] / 'Doublage' / 'repliques.json'


def courbe(pcm):
    if len(pcm) < RATE // 10:
        raise ValueError('Prise de moins de 100 ms')
    niveaux = []
    for i in range(math.ceil(len(pcm) * HZ / RATE)):
        bloc = pcm[i * RATE // HZ:(i + 1) * RATE // HZ]
        niveaux.append(math.sqrt(sum(x*x for x in bloc) / len(bloc)) / 32768)
    fort = sorted(niveaux)[int(len(niveaux) * .95)]
    fort = max(fort, max(niveaux) * .2)
    seuil = max(.003, fort * .08)
    if fort <= seuil:
        raise ValueError('Prise silencieuse ou trop faible')
    valeurs = [0.]
    ouverture = 0.
    for rms in niveaux:
        cible = math.sqrt(min(1., max(0., (rms - seuil) / (fort - seuil))))
        ouverture += (cible - ouverture) * (.8 if cible > ouverture else .48)
        valeurs.append(round(ouverture, 3) if ouverture >= .02 else 0.)
    valeurs[-1] = 0.
    return {'secondes': len(pcm) / RATE, 'Parole': valeurs}


def analyser(dossier):
    lignes = json.loads(LISTE.read_text(encoding='utf8'))
    if len(lignes) != 71 or len({l['fichier'] for l in lignes}) != 71:
        raise ValueError('Liste incomplète ou doublons')
    anciens = {l['source'] for l in lignes}
    pistes = {}
    for ligne in lignes:
        cle = ligne['fichier']
        fichier = dossier / cle
        data = fichier.read_bytes()
        if hashlib.sha1(b'blob %d\0' % len(data) + data).hexdigest() in anciens:
            raise ValueError('Ancienne voix refusée ' + cle)
        brut = subprocess.check_output(['ffmpeg', '-nostdin', '-v', 'error', '-xerror',
            '-i', str(fichier), '-ac', '1', '-ar', str(RATE), '-f', 's16le', '-'])
        pcm = array.array('h', brut)
        if sys.byteorder == 'big':
            pcm.byteswap()
        try:
            pistes[cle] = dict(role=ligne['role'], **courbe(pcm))
        except ValueError as exc:
            raise ValueError(f'{cle} — {exc}') from exc
    return {'hz': HZ, 'pistes': pistes}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('dossier', type=Path)
    parser.add_argument('sortie', type=Path)
    args = parser.parse_args()
    if args.sortie.exists():
        parser.error('Choisir un nouveau fichier de sortie')
    resultat = analyser(args.dossier)
    with args.sortie.open('x', encoding='utf8') as sortie:
        json.dump(resultat, sortie, ensure_ascii=False)
    print('71 courbes créées')
