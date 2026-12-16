#!/bin/sh
# Bande-démo : filme les plans de scripts/film.gd un par un (le jeu se joue tout seul, Godot enregistre chaque image
# et le son), garde les images utiles de chaque plan (« FILM … debut n fin m ») et en fait une vidéo MP4 par plan.
#   sh tools/bande.sh <dossier> "titre sas labo plan forte bricole machines maison ville colosse" [qualité] [taille]
# qualité : 2 = HAUTE (défaut), 0 = PC léger (aperçu rapide) ; taille : 1920x1080 (défaut) ou 1280x720.
# Rendu OpenGL (gl_compatibility) : le rendu Forward+ demande trop de mémoire sans carte graphique.
# Puis : python3 tools/bande_montage.py <dossier> [police.ttf] pour coller les plans et ajouter les textes.
set -e
OUT=$(realpath "$1")
SHOTS=${2:-"titre sas labo plan forte bricole machines maison ville colosse"}
Q=${3:-2}
RES=${4:-1920x1080}
cd "$(dirname "$0")/.."
mkdir -p "$OUT"
for s in $SHOTS; do
	D="$OUT/raw_$s"
	rm -rf "$D"; mkdir -p "$D"
	echo "== plan $s ($(date +%H:%M))"
	xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution "$RES" \
		--write-movie "$D/f.png" --fixed-fps 30 -- --film="$s" --quality="$Q" > "$OUT/$s.log" 2>&1 || true
	LINE=$(grep "^FILM $s debut" "$OUT/$s.log" | tail -1)
	if [ -z "$LINE" ]; then echo "   plan $s : pas de ligne FILM (voir $OUT/$s.log)"; continue; fi
	DEB=$(echo "$LINE" | awk '{print $4}')
	FIN=$(echo "$LINE" | awk '{print $6}')
	CNT=$(ls "$D" | grep -c '\.png$')
	A=$((DEB - (FIN - CNT + 1)))       # 1re image du plan, dans la numérotation des fichiers
	N=$((FIN - DEB))
	[ "$A" -lt 0 ] && A=0
	echo "   images $CNT · garde $A → $((A + N)) ($N images, $(awk "BEGIN{printf \"%.1f\", $N / 30}") s)"
	ffmpeg -y -v error -framerate 30 -start_number "$A" -i "$D/f%08d.png" -ss "$(awk "BEGIN{printf \"%.4f\", $A / 30}")" -i "$D/f.wav" \
		-frames:v "$N" -t "$(awk "BEGIN{printf \"%.4f\", $N / 30}")" -c:v libx264 -preset slow -crf 15 -pix_fmt yuv420p \
		-c:a aac -b:a 192k -ar 48000 "$OUT/$s.mp4" && rm -rf "$D" || echo "   plan $s : encodage raté (images gardées dans $D)"
done
echo "== fini ($(date +%H:%M))"
