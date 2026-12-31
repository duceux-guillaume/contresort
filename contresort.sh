#!/usr/bin/env bash
# ./contresort.sh                  lance le jeu
# ./contresort.sh test [niveau]    lance les tests (unit, scene, match ; tous par défaut)
# ./contresort.sh rejouer <log>    refait un combat sans affichage et vérifie chaque empreinte
# ./contresort.sh voir <log>       regarde un combat
# ./contresort.sh web              prépare export/contresort-web.zip, à déposer sur itch.io
# ./contresort.sh dessiner-sons    synthétise les sons manquants (--tout : refait tout ; ffmpeg requis)
# ./contresort.sh dessiner-skins   dessine les images de skin manquantes (--tout : refait tout)
set -euo pipefail
ici="$(cd "$(dirname "$0")" && pwd)"
if [[ -n "${GODOT:-}" ]]; then g=("$GODOT")
elif command -v godot >/dev/null; then g=(godot)
else g=(flatpak run --filesystem=/tmp org.godotengine.Godot); fi
g+=(--path "$ici")
importer() { "${g[@]}" --headless --import >/dev/null 2>&1 || true; touch "$ici/.godot/.a_jour"; }
# Réimporte seulement si des scripts ou des sons ont changé depuis la dernière fois.
importer_si_besoin() {
  if [[ ! -f "$ici/.godot/.a_jour" || -n "$(find "$ici/src" "$ici/assets" "$ici/project.godot" -newer "$ici/.godot/.a_jour" -not -name '*.import' -print -quit)" ]]; then importer; fi
}
cmd="${1:-jouer}"; shift || true
case "$cmd" in
  jouer) importer_si_besoin; exec "${g[@]}" "$@" ;;
  test)
    importer
    sortie="$(mktemp)"; trap 'rm -f "$sortie"' EXIT
    code=0
    "${g[@]}" --headless -s res://tests/run.gd -- "$@" 2>&1 | tee "$sortie" || code=1
    # Une erreur de script interrompt un test sans le faire échouer : on la compte ici.
    if grep -qE "SCRIPT ERROR|Parse Error" "$sortie"; then echo "ECHEC : erreurs de script ci-dessus"; code=1; fi
    exit $code ;;
  rejouer) importer; exec "${g[@]}" --headless -s res://tools/replay.gd -- "$(realpath "$1")" "${@:2}" ;;
  voir) importer_si_besoin; exec "${g[@]}" -- "--voir=$(realpath "$1")" ;;
  web)
    # Les images de skin sont lues telles quelles : "keep" les garde en PNG dans l'export.
    find "$ici/skins" -name '*.png' | while read -r f; do printf '[remap]\n\nimporter="keep"\n' > "$f.import"; done
    importer
    rm -rf "$ici/export/web"; mkdir -p "$ici/export/web"
    sortie="$("${g[@]}" --headless --export-release Web "$ici/export/web/index.html" 2>&1)" || { echo "$sortie"; exit 1; }
    if grep -qE "ERROR|Parse Error" <<<"$sortie"; then echo "$sortie"; exit 1; fi
    test -s "$ici/export/web/index.pck"
    rm -f "$ici/export/contresort-web.zip"
    (cd "$ici/export/web" && python3 -m zipfile -c ../contresort-web.zip *)
    du -h "$ici/export/contresort-web.zip" ;;
  dessiner-sons)
    "${g[@]}" --headless -s res://tools/gen_audio.gd -- "$@"
    shopt -s nullglob
    for f in "$ici"/assets/musique/*.wav; do ffmpeg -v error -y -i "$f" -c:a libvorbis -q:a 5 "${f%.wav}.ogg" && rm "$f"; done ;;
  dessiner-skins) exec "${g[@]}" --headless -s res://tools/gen_skins.gd -- "$@" ;;
  *) sed -n '2,9p' "$0"; exit 2 ;;
esac
