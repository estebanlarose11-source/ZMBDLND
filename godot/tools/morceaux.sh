#!/bin/sh
# Coupe build/TheLastBreath-installation.exe en morceaux de 380 Mo au plus → build/morceaux/TheLastBreath.exe (à lancer) + TheLastBreath-2.bin, -3.bin…
set -e
cd "$(dirname "$0")/.."
SRC=$(realpath "${1:-../build/TheLastBreath-installation.exe}"); D=${2:-../build/morceaux}; T=${TAILLE:-398000000}
mkdir -p "$D"; D=$(realpath "$D")
rm -f "$D/TheLastBreath.exe" "$D/TheLastBreath-2.bin" "$D/TheLastBreath-3.bin" "$D/TheLastBreath-4.bin" "$D/TheLastBreath-5.bin" "$D/TheLastBreath-6.bin" "$D/TheLastBreath-7.bin"
total=$(stat -c %s "$SRC"); n=$(( (total + T - 1) / T )); L="$D/liste.nsh"; suite=""
echo '!macro VERIFIE_TOUT' > "$L"
i=2
while [ $i -le $n ]; do
	tail -c +$(( (i - 1) * T + 1 )) "$SRC" | head -c $T > "$D/TheLastBreath-$i.bin"
	echo "  !insertmacro VERIFIE $i $(( $(stat -c %s "$D/TheLastBreath-$i.bin") / 1024 ))" >> "$L"
	suite="$suite+\"\$EXEDIR\\TheLastBreath-$i.bin\""
	i=$((i + 1))
done
echo '!macroend' >> "$L"; echo "!define SUITE '$suite'" >> "$L"
head -c $T "$SRC" > "$D/premier.bin"
makensis -V2 -DLISTE="$L" -DPREMIER="$D/premier.bin" -DSORTIE="$D/TheLastBreath.exe" installer/assembleur.nsi
rm -f "$D/premier.bin" "$L"
ls -la "$D"
