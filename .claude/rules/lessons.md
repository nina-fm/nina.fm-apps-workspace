# Lessons — workspace

Chargé dans toute session des cinq repos : une leçon n'est ici que si elle peut servir
n'importe quand. Le reste se scope (`paths:`, voir `github-actions.md`), va dans une
commande, un script ou `plugins/nina/LESSONS.md`. L'histoire d'une leçon reste dans
l'issue citée. `/nina:harnais` mesure et fait le tri.

## Shell (zsh)

- Tableaux indexés à **1** : itérer sur les éléments (`for t in "${arr[@]}"`), pas sur des indices
- Un mot qui commence par `=` est une expansion (`echo =====` → `==== not found`) : séparateurs entre guillemets
- `$var:x` applique le modificateur `:x` (`"$B:src/…"` substitue) : accolades, `"${B}:src/…"`
- Une variable non quotée n'est **pas** découpée en mots : `"${spec%%:*}"` / `"${spec##*:}"`, ou `${=spec}`
- `cmd | tail; echo $?` rend le code de `tail`, pas celui de `cmd` : `${pipestatus[1]}`, ou sortie redirigée vers un fichier (workspace#87)
- Une fonction qui porte le nom d'un alias (`g`, `gp`…) échoue en `parse error` : `function nom { … }` avec un nom improbable
- Un remplacement qui lit une variable absente (`perl … $ENV{SEC}`) remplace par du vide en silence : `open … or die` en tête, puis relire le fichier avant publication
- `grep -v NOM` exclut tout nom qui **contient** le motif : filtrer sur le nom exact (`find … ! -name 'README.md'`)
- `echo "$var"` interprète les `\` : un JSON passé par `echo` à `jq` casse (`Invalid escape`) ; `printf '%s' "$var"`
- Une apostrophe dans un programme `awk` ou `jq` entre guillemets simples le ferme, **commentaires compris** (`# l'ordre`) : le script casse en `commande introuvable` loin de la cause
- `perl -pi -e 's|…|…|'` : un `|` du motif ou du remplacement (`||` en JS) ferme le délimiteur et corrompt le fichier en silence ; un remplacement de code passe par l'outil Edit (faceb#89)
- Sous `set -e`, `VAR=$(cmd)` arrête le script si `cmd` échoue : `|| true` quand ne rien trouver est permis
- Le `sed` de macOS ne connaît pas `\|` en expression basique : il ne remplace rien, sans erreur ; `sed -E` et `(a|b)` (workspace#76). Ni `\s`, même sous `-E` : `[[:space:]]` (api#88) ; ni `\b`, qui ne remplace rien non plus : `perl -pi -e` (api#104)

## gh

- `-f champ=123` envoie une chaîne : `-F` pour un entier (`sub_issue_id`)
- Corps de commentaire, d'issue ou de PR : `--body-file`, écrit par heredoc `<<'EOF'` — en argument, zsh exécute les backticks et casse sur les apostrophes
- Aucun `Closes` / `Fixes` / `Resolves #N` dans un **message de commit** : il ferme l'issue au squash, quoi que dise le corps de la PR (workspace#55) ; `Refs #N`
- Une collection se lit avec `--paginate` (sinon 30 éléments) ; `--slurp` refuse `--jq` : `… --paginate --slurp | jq '.[][]'`
- `gh run list --commit <sha>` renvoie vide même quand le run existe : filtrer `--json headSha` en jq ; et la page githubstatus peut afficher une panne d'Actions après son rétablissement, les runs font foi (api#85)

## GitHub hors fichiers

Ce qui se fait par `gh api`, sans lire de fichier, ne charge aucune règle à `paths:` :

- Un push fait avec `GITHUB_TOKEN` ne franchit pas un check requis (l'app Actions ne peut pas être en bypass d'un ruleset) : un check obligatoire sur `main` casse les `release.yml` qui y poussent (website#65)
- Les secrets vivent dans chaque repo : en plan Free, un repo privé ne reçoit pas les secrets d'org, même si `gh api …/organization-secrets` les liste (mixtaper#73)

## Serveur

Avant toute commande sur le serveur, lire `~/Sites/nina/nina.fm-infra-workspace/CLAUDE.md` : lecture seule par `ninsh`, jamais `ssh` direct ; reverse proxy et DNS vivent dans `nina.fm-webserver` (website#76).

## LibreTime

Une recette d'écriture LibreTime passe par un bouchon local : `LIBRETIME_API_URL=http://127.0.0.1:<port>/api/v2/files` en variable d'environnement au lancement de l'API, avec le compte d'écriture ; hors prod, l'API refuse tout autre hôte (faceb#89, api#110).

## API partagée entre sessions

Une session parallèle peut déjà tenir `:4000` : une API lancée par-dessus meurt en `EADDRINUSE` pendant que l'autre répond, et la recette mesure un autre code. Avant de recetter, `lsof -iTCP:4000 -sTCP:LISTEN` doit montrer son propre processus (faceb#112).

## Compte créé en recette

Il vit en base **et** dans le core SuperTokens : supprimer les lignes `user` et `profile` laisse un orphelin (login en `404 User profile not found`, `401` une fois parti). `POST :3567/user/remove` avec l'id complet (`uid` du `front-token`) et la clé `API_KEYS` du conteneur `supertokens-core` ; le core répond `OK` même pour un id inconnu, le login refusé en `400` fait foi (mixtaper#89, #96).

## Recette dans Chrome

Le repère d'un clic par coordonnées varie d'un onglet à l'autre (pixels CSS ou cadre de la capture) : le « Enregistrer » d'un en-tête tombait sur la croix voisine (faceb#105), un item de menu sur celui du dessous (mixtaper#93). Cliquer par `ref` (`find`, `read_page`), sauf sur un `menuitem` Kobalte, qu'un clic par `ref` ne déclenche pas : coordonnées converties dans le cadre de la capture (`innerWidth` contre largeur de la capture). Toujours contrôler l'effet : requête réseau, état en base. Un `Select` reka-ui ne s'ouvre pas au clic par `ref` (le clic ferme le dialog parent) : `focus()` sur le `combobox` puis `keydown` `Enter`, et lire les `[role="option"]` (faceb#68).

## Chercher dans les repos

Le code de faceb est dans `app/`, celui de mixtaper dans `src/` : chercher depuis la racine (`git ls-files | xargs grep`), jamais dans un dossier supposé.

## Données de prod mixtaper

Mixtaper n'a pas encore d'utilisateurs : ses données de prod (sessions, pistes, transitions) sont des tests. Un correctif ne prévoit ni comptage ni reprise de l'existant, et le plan ne pose pas la question (api#128).

## Mutualiser

Un modèle à recopier ne porte que le **commun** : ce qui est propre à chaque repo (`env.NINA_PROJECT`) se décrit à part, avec ses valeurs (api#58).
