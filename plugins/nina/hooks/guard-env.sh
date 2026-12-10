#!/usr/bin/env bash
# Garde .env : protège les fichiers .env*, sauf .env.example qui ne porte que la liste
# des variables attendues.
# - Read, Glob, Grep : refus (deny) quand le fichier, le motif ou le chemin en désigne un.
# - Bash : confirmation (ask) quand un mot de la commande en désigne un. Une demande plutôt
#   qu'un refus, à cause des faux positifs légitimes (`cp .env.example .env`,
#   `docker compose --env-file .env`) (workspace#18).
# Elle prévient une lecture involontaire, pas un contournement délibéré : `cat .e""nv`,
# `cat $(echo .env)` ou `grep -r SECRET .` passent.
# Sort toujours en 0 : la décision passe par le JSON permissionDecision, pas par le code.

# Vrai si un nom de fichier (ou un segment de motif) désigne un fichier de secrets
is_secret_name() {
  [[ "$1" == .env* && "$1" != .env.example ]]
}

# Vrai si un segment d'un motif ou d'un chemin découpé sur les / désigne un fichier de secrets
has_secret_segment() {
  local segment segments
  IFS=/ read -ra segments <<<"$1"
  for segment in "${segments[@]}"; do
    is_secret_name "$segment" && return 0
  done
  return 1
}

# Vrai si un mot de la commande, réduit à son nom de base, désigne un fichier de secrets.
# Les mots sont séparés par les blancs, les quotes, les opérateurs du shell et le = d'une
# option (`--env-file=.env`).
command_names_secret() {
  # Classe dans une variable : écrit dans l'expansion, son } fermerait ${1//…}
  local word words separators='[[:space:]'\''"`;|&<>(){},:=]'
  read -ra words <<<"${1//$separators/ }"
  for word in "${words[@]}"; do
    is_secret_name "${word##*/}" && return 0
  done
  return 1
}

input=$(cat)
tool=$(jq -r '.tool_name // empty' <<<"$input")
decision=""

case "$tool" in
  Read)
    file=$(jq -r '.tool_input.file_path // empty' <<<"$input")
    is_secret_name "${file##*/}" && decision=deny
    ;;
  Glob)
    pattern=$(jq -r '.tool_input.pattern // empty' <<<"$input")
    has_secret_segment "$pattern" && decision=deny
    ;;
  Grep)
    path=$(jq -r '.tool_input.path // empty' <<<"$input")
    glob=$(jq -r '.tool_input.glob // empty' <<<"$input")
    if is_secret_name "${path##*/}" || has_secret_segment "$glob"; then decision=deny; fi
    ;;
  Bash)
    command=$(jq -r '.tool_input.command // empty' <<<"$input")
    command_names_secret "$command" && decision=ask
    ;;
esac

case "$decision" in
  deny) echo '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Fichiers .env bloqués par la garde du plugin nina"}}' ;;
  ask) echo '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"La commande cite un fichier .env : garde du plugin nina, à confirmer"}}' ;;
esac
exit 0
