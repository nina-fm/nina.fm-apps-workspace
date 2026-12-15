#!/usr/bin/env bash
# Refuse toute action externe qui n'est pas épinglée au SHA complet (workspace#61).
#
#   bash .github/scripts/actions-epinglees.sh [dossier…]   (défaut : .github/workflows .github/actions)
#
# Un tag (`@v6`, même `@v6.1.0`) se déplace : le code exécuté change sans diff, et un
# compte d'auteur compromis suffit à faire tourner autre chose avec nos secrets. Le SHA
# ne bouge pas ; Dependabot (`.github/dependabot.yml`) propose les montées.
#
# Sont ignorés : les chemins locaux (`./…`), nos propres workflows (`nina-fm/…`, appelés
# en `@main` à dessein), et les images (`docker://…`), hors du périmètre de Dependabot ici.
# Sort en 1 et liste les lignes fautives s'il y en a, en 0 sinon.
set -uo pipefail

dirs=("$@")
[ "${#dirs[@]}" -gt 0 ] || dirs=(.github/workflows .github/actions)

existing=()
for d in "${dirs[@]}"; do [ -d "$d" ] && existing+=("$d"); done
[ "${#existing[@]}" -gt 0 ] || exit 0

# `uses:` en clé de step (`uses:`) ou en tête de step (`- uses:`), valeur éventuellement
# entre guillemets, commentaire de fin toléré.
bad=$(grep -rnE --include='*.yml' --include='*.yaml' \
  '^[[:space:]]*(-[[:space:]]+)?uses:[[:space:]]*' "${existing[@]}" |
  while IFS= read -r line; do
    ref=$(printf '%s' "$line" | sed -E 's/^[^:]+:[0-9]+:[[:space:]]*(-[[:space:]]+)?uses:[[:space:]]*["'\'']?([^"'\''[:space:]#]+).*/\2/')
    case "$ref" in
      ./* | nina-fm/* | docker://*) continue ;;
    esac
    [[ "$ref" =~ @[0-9a-f]{40}$ ]] || printf '%s\n' "$line"
  done)

if [ -n "$bad" ]; then
  printf '%s\n' "$bad"
  n=$(printf '%s\n' "$bad" | wc -l | tr -d ' ')
  echo "::error::$n action(s) externe(s) non épinglée(s) au SHA : écrire \`owner/action@<sha de 40 caractères> # vX.Y.Z\`."
  exit 1
fi
exit 0
