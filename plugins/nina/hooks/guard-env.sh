#!/usr/bin/env bash
# Garde .env : protège les fichiers .env*, sauf .env.example qui ne porte que la liste
# des variables attendues.
# - Read, Glob, Grep : refus (deny) quand le fichier, le motif ou le chemin en désigne un.
# - Bash : confirmation (ask) quand un mot de la commande en désigne un, hors corps d'un
#   heredoc à délimiteur quoté (`<<'EOF'`), qui est du texte écrit, pas un fichier lu.
#   Une demande plutôt qu'un refus, à cause des faux positifs légitimes
#   (`cp .env.example .env`, `docker compose --env-file .env`, `git commit -m "… .env …"`)
#   (workspace#18).
# Elle prévient une lecture involontaire, pas un contournement délibéré : `cat .e""nv`,
# `cat $(echo .env)`, un glob `.e*` ou `grep -r SECRET .` passent.
# Sort toujours en 0 : la décision passe par le JSON permissionDecision, pas par le code.

# Vrai si un nom de fichier (ou un segment de motif) désigne un fichier de secrets
is_secret_name() {
  [[ "$1" == .env* && "$1" != .env.example ]]
}

# Vrai si un mot d'un motif, d'un chemin ou d'une commande désigne un fichier de secrets.
# Les mots sont séparés par les blancs, les /, les quotes, les opérateurs du shell, les
# accolades et virgules d'un glob (`{.env,x}`) et le = d'une option (`--env-file=.env`).
has_secret_word() {
  # Classe dans une variable : écrite dans l'expansion, son } fermerait ${1//…}
  local word words separators='[[:space:]/'\''"`;|&<>(){},:=]'
  read -ra words <<<"${1//$separators/ }"
  for word in "${words[@]}"; do
    is_secret_name "$word" && return 0
  done
  return 1
}

# Retire d'une commande le corps des heredocs à délimiteur quoté (`<<'EOF'`, `<<-"EOF"`) :
# rien ne s'y expanse. Un seul heredoc reconnu par ligne.
strip_quoted_heredocs() {
  local line trimmed delim="" re="<<-?[[:space:]]*['\"]([^'\"]+)['\"]"
  while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ -n "$delim" ]]; then
      trimmed=$line
      while [[ "$trimmed" == $'\t'* ]]; do trimmed=${trimmed#$'\t'}; done
      [[ "$trimmed" == "$delim" ]] && delim=""
      continue
    fi
    printf '%s\n' "$line"
    [[ "$line" =~ $re ]] && delim=${BASH_REMATCH[1]}
  done <<<"$1"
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
    has_secret_word "$pattern" && decision=deny
    ;;
  Grep)
    path=$(jq -r '.tool_input.path // empty' <<<"$input")
    glob=$(jq -r '.tool_input.glob // empty' <<<"$input")
    if is_secret_name "${path##*/}" || has_secret_word "$glob"; then decision=deny; fi
    ;;
  Bash)
    command=$(jq -r '.tool_input.command // empty' <<<"$input")
    has_secret_word "$(strip_quoted_heredocs "$command")" && decision=ask
    ;;
esac

case "$decision" in
  deny) echo '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Fichiers .env bloqués par la garde du plugin nina"}}' ;;
  ask) echo '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"La commande cite un fichier .env : garde du plugin nina, à confirmer"}}' ;;
esac
exit 0
