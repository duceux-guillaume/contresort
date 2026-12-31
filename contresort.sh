#!/usr/bin/env bash
# ./contresort.sh                  lance le jeu
# ./contresort.sh test [niveau]    lance les tests (unit, scene, match ; tous par défaut)
# ./contresort.sh verifier          analyse statique : aucun avertissement toléré
# ./contresort.sh rejouer <log>    refait un combat sans affichage et vérifie chaque empreinte
# ./contresort.sh voir <log>       regarde un combat
# ./contresort.sh banc [duels]     bots contre bots, tous les bonus deux à deux (120 duels par opposition)
# ./contresort.sh web              prépare export/contresort-web.zip, à déposer sur itch.io
# ./contresort.sh publier          fabrique la version web et l'envoie sur itch.io (butler)
# ./contresort.sh dessiner-sons    synthétise les sons manquants (--tout : refait tout ; ffmpeg requis)
# ./contresort.sh exporter-skins   skins/mage.aseprite vers les images du jeu, après une retouche dans Aseprite
# ./contresort.sh dessiner-skins   redessine skins/mage.aseprite de zéro (--tout : même s'il existe, tes retouches sont perdues)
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
# Avertissements de Godot (réglés en erreurs dans project.godot), puis mise en forme.
verifier() {
  local sortie code=0
  sortie="$("${g[@]}" --headless -s res://tools/lint.gd 2>&1)"
  if grep -qE "ERROR|Parse Error" <<<"$sortie"; then echo "$sortie"; code=1; fi
  if grep -rnE --include='*.gd' '[[:space:]]+$|^ +[^ ]' "$ici/src" "$ici/tests" "$ici/tools"; then echo "ECHEC : espaces en fin de ligne ou en indentation"; code=1; fi
  if ((code == 0)); then echo "Analyse statique : aucun avertissement"; fi
  return $code
}
exporter_skins() {
  aseprite -b --script-param source="$ici/skins/mage.aseprite" --script-param pieces="$ici/skins/pieces" --script "$ici/tools/exporter_skins.lua"
}
cmd="${1:-jouer}"; shift || true
case "$cmd" in
  jouer) importer_si_besoin; exec "${g[@]}" "$@" ;;
  verifier) importer; verifier ;;
  test)
    importer
    verifier || exit 1
    sortie="$(mktemp)"; trap 'rm -f "$sortie"' EXIT
    code=0
    "${g[@]}" --headless -s res://tests/run.gd -- "$@" 2>&1 | tee "$sortie" || code=1
    # Une erreur de script interrompt un test sans le faire échouer : on la compte ici.
    if grep -qE "SCRIPT ERROR|Parse Error" "$sortie"; then echo "ECHEC : erreurs de script ci-dessus"; code=1; fi
    exit $code ;;
  rejouer) importer; exec "${g[@]}" --headless -s res://tools/replay.gd -- "$(realpath "$1")" "${@:2}" ;;
  banc)
    importer
    parts="$(mktemp -d)"; trap 'rm -rf "$parts"' EXIT
    n="$(nproc)"
    for ((k = 0; k < n; k++)); do "${g[@]}" --headless -s res://tools/bench.gd -- part "$k" "$n" "${1:-120}" "$parts/$k.json" >/dev/null & done
    wait
    "${g[@]}" --headless -s res://tools/bench.gd -- reunir "$parts" ;;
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
  publier)
    "$ici/contresort.sh" web
    version="$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$ici/project.godot")"
    butler push "$ici/export/web" papadork/contresort:html5 --userversion "$version" ;;
  dessiner-sons)
    "${g[@]}" --headless -s res://tools/gen_audio.gd -- "$@"
    shopt -s nullglob
    for f in "$ici"/assets/musique/*.wav; do ffmpeg -v error -y -i "$f" -c:a libvorbis -q:a 5 "${f%.wav}.ogg" && rm "$f"; done ;;
  exporter-skins) exporter_skins ;;
  dessiner-skins)
    if [[ -f "$ici/skins/mage.aseprite" && "${1:-}" != "--tout" ]]; then
      echo "skins/mage.aseprite existe déjà : --tout pour le remplacer et perdre ses retouches"; exit 1
    fi
    aseprite -b --script-param sortie="$ici/skins/mage.aseprite" --script "$ici/tools/dessiner_mage.lua"
    exporter_skins ;;
  *) sed -n '2,13p' "$0"; exit 2 ;;
esac
