#!/bin/bash
# Fotografa os mapas do próprio cenário do jogo: assets/ui/mapas/<mapa>.jpg (visto de cima: mapa grande e minimapa) e
# assets/ui/telas/<mapa>.jpg (paisagem das telas de carregar). Rodar de novo quando o cenário mudar.
# Uso: GODOT=/caminho/godot tools/interface/fotos_dos_mapas.sh [mapa...]   (precisa de xvfb-run e de Python com Pillow)
set -e
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
declare -A P=(
  [estrada_velha]="27,50,15,0.3,-0.6" [brejo_bombas]="72,68,22,0.34,0.6" [oficina_soterrada]="92,45,20,0.3,0.6"
  [galerias_eco]="24,66,16,0.3,0.5" [canais_eclusa]="100,150,24,0.34,0.4" [cava_primeira]="50,132,24,0.34,0.5"
  [ultima_eclusa]="24,24,26,0.5,3.6" [pedrambar]="38,20,16,0.3,0.6" [vau_de_nacar]="21,38,18,0.3,0.5"
  [arena_prova]="18,18,16,0.3,0.0")
sonda() { timeout 240 xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --audio-driver Dummy --path client --resolution "$1" \
  --script res://scripts/mundo_probe.gd -- "${@:2}" > "$T/log" 2>&1 || cat "$T/log"; }
mkdir -p client/assets/ui/mapas client/assets/ui/telas "$T/planta" "$T/tela"
[ $# -gt 0 ] || set -- "${!P[@]}"
for k in "$@"; do
  sonda 320x180 --planta --mapa=$k --pasta="$T/planta"
  sonda 1280x720 --tela --mapa=$k "--pontos=${P[$k]}" --pasta="$T/tela"
  python3 -I - "$T" "$k" <<'PY'
import sys
from PIL import Image
t, k = sys.argv[1:]
Image.open(f"{t}/planta/{k}.png").convert("RGB").save(f"client/assets/ui/mapas/{k}.jpg", quality=84, optimize=True)
Image.open(f"{t}/tela/{k}_0.png").convert("RGB").save(f"client/assets/ui/telas/{k}.jpg", quality=88, optimize=True)
PY
  echo "$k ok"
done
rm -rf "$T"
