#!/usr/bin/env bash
# Test de non-régression de guard-env.sh : bash plugins/nina/hooks/guard-env.test.sh
# Les $ des commandes testées sont du texte, pas des expansions
# shellcheck disable=SC2016

script="$(dirname "$0")/guard-env.sh"
failures=0

# expect <allow|deny|ask> <entrée JSON>
expect() {
  local expected=$1 input=$2 output code actual
  output=$(printf '%s' "$input" | bash "$script")
  code=$?
  if [[ "$output" == *'"permissionDecision":"deny"'* ]]; then actual=deny; elif [[ "$output" == *'"permissionDecision":"ask"'* ]]; then actual=ask; elif [[ -z "$output" ]]; then actual=allow; else actual="sortie inattendue"; fi
  if [[ $code -ne 0 || "$actual" != "$expected" ]]; then
    echo "ÉCHEC $input : attendu $expected en code 0, obtenu $actual en code $code"
    failures=$((failures + 1))
  fi
}

expect allow '{"tool_name":"Read","tool_input":{"file_path":"/x/foo.ts"}}'
expect allow '{"tool_name":"Read","tool_input":{"file_path":"/x/.env.example"}}'
expect allow '{"tool_name":"Read","tool_input":{"file_path":"/x/.envrc.md/notes.ts"}}'
expect deny '{"tool_name":"Read","tool_input":{"file_path":"/x/.env"}}'
expect deny '{"tool_name":"Read","tool_input":{"file_path":"/x/.env.local"}}'
expect deny '{"tool_name":"Read","tool_input":{"file_path":".env.production"}}'

expect allow '{"tool_name":"Glob","tool_input":{"pattern":"src/**/*.ts"}}'
expect allow '{"tool_name":"Glob","tool_input":{"pattern":"**/.env.example"}}'
expect deny '{"tool_name":"Glob","tool_input":{"pattern":"**/.env*"}}'
expect deny '{"tool_name":"Glob","tool_input":{"pattern":".env"}}'
expect deny '{"tool_name":"Glob","tool_input":{"pattern":"nina.fm-api/.env.local"}}'
expect deny '{"tool_name":"Glob","tool_input":{"pattern":"**/{.env,.env.local}"}}'

expect allow '{"tool_name":"Grep","tool_input":{"pattern":"FOO","path":"src"}}'
expect allow '{"tool_name":"Grep","tool_input":{"pattern":"FOO","path":"/x/.env.example"}}'
expect allow '{"tool_name":"Grep","tool_input":{"pattern":"FOO","glob":"**/*.ts"}}'
expect deny '{"tool_name":"Grep","tool_input":{"pattern":"FOO","path":"/x/.env"}}'
expect deny '{"tool_name":"Grep","tool_input":{"pattern":"FOO","path":"nina.fm-api/.env.local"}}'
expect deny '{"tool_name":"Grep","tool_input":{"pattern":"FOO","glob":"**/.env*"}}'
expect deny '{"tool_name":"Grep","tool_input":{"pattern":"FOO","glob":"{.env,.env.local}"}}'
expect deny '{"tool_name":"Grep","tool_input":{"pattern":"FOO","glob":"*.ts,.env"}}'
expect allow '{"tool_name":"Grep","tool_input":{"pattern":"FOO","glob":"{*.ts,.env.example}"}}'

expect allow '{"tool_name":"Bash","tool_input":{"command":"ls"}}'
expect allow '{"tool_name":"Bash","tool_input":{"command":"git status"}}'
expect allow '{"tool_name":"Bash","tool_input":{"command":"cat .env.example"}}'
expect allow '{"tool_name":"Bash","tool_input":{"command":"grep -rn envoi src/"}}'
expect allow '{"tool_name":"Bash","tool_input":{"command":"cat src/env.ts"}}'
expect ask '{"tool_name":"Bash","tool_input":{"command":"cat .env"}}'
expect ask '{"tool_name":"Bash","tool_input":{"command":"source nina.fm-api/.env.local"}}'
expect ask '{"tool_name":"Bash","tool_input":{"command":"rtk cat \"$HOME/.env\""}}'
expect ask '{"tool_name":"Bash","tool_input":{"command":"docker compose --env-file=.env up"}}'
expect ask '{"tool_name":"Bash","tool_input":{"command":"grep FOO .env|wc -l"}}'
expect ask '{"tool_name":"Bash","tool_input":{"command":"echo $(<.env)"}}'
expect ask '{"tool_name":"Bash","tool_input":{"command":"ls\ncat '"'"'.env'"'"'"}}'
expect ask '{"tool_name":"Bash","tool_input":{"command":"cat <<\"EOF\"\nx\nEOF\ncat .env"}}'
expect ask '{"tool_name":"Bash","tool_input":{"command":"cat <<EOF\n$(cat .env)\nEOF"}}'
# Corps d'un heredoc quoté : texte écrit, pas un fichier lu
expect allow '{"tool_name":"Bash","tool_input":{"command":"cat > b.md <<'"'"'EOF'"'"'\nprotège les .env\nEOF\ngh pr edit --body-file b.md"}}'
expect allow '{"tool_name":"Bash","tool_input":{"command":"cat <<-\"FIN\"\n\t.env.local\n\tFIN"}}'
# Faux positifs assumés : d'où ask plutôt que deny côté Bash
expect ask '{"tool_name":"Bash","tool_input":{"command":"cp .env.example .env"}}'
expect ask '{"tool_name":"Bash","tool_input":{"command":"git commit -m \"fix: garde .env\""}}'
expect allow '{}'

if [[ $failures -gt 0 ]]; then
  echo "$failures cas en échec"
  exit 1
fi
echo "Tous les cas passent"
