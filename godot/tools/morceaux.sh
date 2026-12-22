#!/bin/sh
# Coupe build/ZMBLAND-installation.exe en morceaux de 380 Mo au plus → build/morceaux/ZMBLAND.exe (à lancer) + ZMBLAND-2.bin, -3.bin…
set -e
cd "$(dirname "$0")/.."
SRC=$(realpath "${1:-../build/ZMBLAND-installation.exe}"); D=${2:-../build/morceaux}; T=${TAILLE:-398000000}
mkdir -p "$D"; D=$(realpath "$D")
rm -f "$D/ZMBLAND.exe" "$D/ZMBLAND-2.bin" "$D/ZMBLAND-3.bin" "$D/ZMBLAND-4.bin" "$D/ZMBLAND-5.bin" "$D/ZMBLAND-6.bin" "$D/ZMBLAND-7.bin"
total=$(stat -c %s "$SRC"); n=$(( (total + T - 1) / T )); L="$D/liste.nsh"; suite=""
echo '!macro VERIFIE_TOUT' > "$L"
i=2
while [ $i -le $n ]; do
	tail -c +$(( (i - 1) * T + 1 )) "$SRC" | head -c $T > "$D/ZMBLAND-$i.bin"
	echo "  !insertmacro VERIFIE $i $(( $(stat -c %s "$D/ZMBLAND-$i.bin") / 1024 ))" >> "$L"
	suite="$suite+\"\$EXEDIR\\ZMBLAND-$i.bin\""
	i=$((i + 1))
done
echo '!macroend' >> "$L"; echo "!define SUITE '$suite'" >> "$L"
head -c $T "$SRC" > "$D/premier.bin"
makensis -V2 -DLISTE="$L" -DPREMIER="$D/premier.bin" -DSORTIE="$D/ZMBLAND.exe" installer/assembleur.nsi
rm -f "$D/premier.bin" "$L"
ls -la "$D"
