#!/bin/sh
# À lancer sur le paquet déjà exporté. Joue l'histoire entière avec Vulkan (mesa-vulkan-drivers, xvfb), sans dessiner la 3D : tous les shaders du jeu, même ceux
# des matières faites par le code, sont compilés ici → build/shaders/, mis dans le jeu par tools/fluide.py.
cd "$(dirname "$0")/.."
D=$(realpath ../build)/shaders; mkdir -p "$D/x$1"; Q=${1:-1}; shift
XDG_DATA_HOME="$D/x$Q" ZB_ESSAIS="$D/../essais.pck" ZB_SANS_3D=1 timeout "${T:-900}" xvfb-run -a -s "-screen 0 320x180x24" "${GODOT:-godot}" --main-pack ../build/windows/TheLastBreath.pck --rendering-driver vulkan --audio-driver Dummy \
	--resolution 320x180 -- --sans-tour --quality=$Q --hd=/rien ${1:---histoire} > "$D/q$Q.log" 2>&1
find "$D/x$Q" -name "*.vulkan.cache" | wc -l
