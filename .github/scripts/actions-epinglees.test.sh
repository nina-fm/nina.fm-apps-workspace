#!/usr/bin/env bash
# Test de non-régression d'actions-epinglees.sh : bash .github/scripts/actions-epinglees.test.sh

script="$(cd "$(dirname "$0")" && pwd)/actions-epinglees.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failures=0
SHA=d23441a48e516b6c34aea4fa41551a30e30af803

fail() {
  echo "ÉCHEC $1"
  failures=$((failures + 1))
}

# case <nom> <code attendu> <lignes fautives attendues> <contenu du workflow>
case_() {
  local name=$1 want_code=$2 want_lines=$3 content=$4 dir="$work/$1"
  mkdir -p "$dir"
  printf '%s\n' "$content" >"$dir/w.yml"
  out=$(bash "$script" "$dir" 2>&1)
  code=$?
  lines=$(printf '%s\n' "$out" | grep -c '/w.yml:' || true)
  [ "$code" -eq "$want_code" ] || fail "$name : code $code au lieu de $want_code"
  [ "$lines" -eq "$want_lines" ] || fail "$name : $lines ligne(s) relevée(s) au lieu de $want_lines — $out"
}

case_ tag-majeur 1 1 '      - uses: actions/checkout@v6'
case_ tag-patch 1 1 '        uses: appleboy/ssh-action@v1.2.5'
case_ sha-court 1 1 '      - uses: actions/checkout@d23441a'
case_ sans-ref 1 1 '      - uses: actions/checkout'
case_ sha-commente 0 0 "      - uses: actions/checkout@$SHA # v6.1.0"
case_ tag-guillemets-doubles 1 1 '      - uses: "actions/checkout@v6"'
case_ sha-guillemets 0 0 "        uses: 'docker/login-action@$SHA'"
case_ locaux-ignores 0 0 '      - uses: ./.github/actions/ghcr-pull
    uses: nina-fm/nina.fm-apps-workspace/.github/workflows/build-release.yml@main
      - uses: docker://alpine:3.20'
case_ melange 1 2 "      - uses: actions/checkout@$SHA # v6.1.0
      - uses: pnpm/action-setup@v6
        uses: codecov/codecov-action@v7"
case_ commentaire-ignore 0 0 "      # uses: actions/checkout@v6 n'est pas un step"

# Un dossier sans workflow passe, un dossier absent aussi
mkdir -p "$work/vide"
bash "$script" "$work/vide" >/dev/null 2>&1 || fail "dossier vide : échec"
bash "$script" "$work/absent" >/dev/null 2>&1 || fail "dossier absent : échec"

# Le message d'erreur annonce le compte
out=$(bash "$script" "$work/melange" 2>&1)
printf '%s' "$out" | grep -qF '2 action(s) externe(s) non épinglée(s)' || fail "message : compte absent — $out"

if [ "$failures" -eq 0 ]; then
  echo "OK actions-epinglees"
else
  echo "$failures échec(s)"
  exit 1
fi
