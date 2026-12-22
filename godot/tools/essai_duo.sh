#!/bin/sh
# Essai de la partie à deux : deux jeux sans écran sur cette machine. GODOT=chemin du moteur ; sortie : dossier $1.
set -u
D=${1:?dossier de sortie}; G=${GODOT:-godot}; mkdir -p "$D/rdv" "$D/h" "$D/i"
rm -f "$D"/rdv/*
cd "$(dirname "$0")/.."
ZMB_DUO="$D/rdv" XDG_DATA_HOME="$D/h" timeout "${T:-420}" "$G" --headless --path . -- --duo=hote > "$D/hote.log" 2>&1 &
ZMB_DUO="$D/rdv" XDG_DATA_HOME="$D/i" timeout "${T:-420}" "$G" --headless --path . -- --duo=invite > "$D/invite.log" 2>&1 &
wait
grep -h "DUO-\|SCRIPT ERROR\|Parse Error\|Compile Error" "$D/hote.log" "$D/invite.log"
echo FIN
