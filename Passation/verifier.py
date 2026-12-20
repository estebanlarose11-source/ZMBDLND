"""Contrôle hors ligne des fichiers livrés, sans réécriture."""
from pathlib import Path
import hashlib
import json
import sys

base = Path(__file__).resolve().parent
attendus = json.loads((base / 'inventaire.json').read_text(encoding='utf8'))
erreurs = 0
for nom, empreinte in attendus.items():
    fichier = base.parent / nom
    if not fichier.is_file():
        print('Absent', nom)
    elif hashlib.sha256(fichier.read_bytes()).hexdigest() != empreinte:
        print('Modifié', nom)
    else:
        continue
    erreurs += 1
print(len(attendus) - erreurs, 'fichiers conformes sur', len(attendus))
sys.exit(int(bool(erreurs)))
