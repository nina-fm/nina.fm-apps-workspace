---
paths:
  - "**/docker-compose*.yml"
  - "**/Dockerfile"
---

# Docker Compose (prod)

- Sur `nina-network`, partagé par toutes les stacks, chaque nom de service devient un alias DNS, et deux stacks qui portent le même nom de service se répondent au hasard. Joindre un conteneur par son `container_name`, nommer le service d'une app comme son conteneur (`nina-api`, pas `api` : le nginx de LibreTime joint `api:9001`), et laisser une base hors de `nina-network`, sur un réseau privé de la stack (`internal: true`) (auth#17 : 3 min 30 de démarrage du core ; api#111)
- Un réseau `internal: true` ne publie aucun port : un conteneur qui n'est que sur lui perd ses `ports:`. Un conteneur branché aussi sur `nina-network` garde sa sortie internet, qui passe par la passerelle de ce dernier. Partagé entre deux projets Compose, le réseau prend un `name:` fixe, et l'autre projet le déclare `external` (api#111)
- Passé le `start_period`, Docker ne vérifie plus qu'à chaque `interval` (2 min) : le `start_period` couvre toute l'attente du déploiement, sinon un démarrage un peu lent reste `starting` et le déploiement échoue alors que le service est prêt (auth#16, api#81)
- Au redémarrage du démon Docker, `restart:` relance tous les conteneurs en même temps, sans `depends_on` : un service doit savoir réessayer sa dépendance
- `name: nina-<app>` en tête de chaque compose : sans lui, Compose tire le projet du nom du dossier, et les stacks lancées depuis un dossier `deploy` partagent un projet où elles se voient en orphelines, qu'un `--remove-orphans` supprime (un `down` seul ne retire que les siennes). Changer le nom exige `docker stop` / `docker rm` du `container_name` avant `up`, sinon `up` échoue en conflit de nom (workspace#87) ; pour une base, seulement si son label `com.docker.compose.project` diffère du projet attendu, sinon chaque déploiement la recrée (api#111). Avant de le changer, chercher aussi dans les repos infra qui joint la stack par son projet (`-p <ancien>`, label) : le backup nocturne visait `-p auth` (auth#19, backup#20)
- Changer un healthcheck, un réseau ou une variable recrée le conteneur au déploiement : quelques secondes de coupure du service, à annoncer dans la PR
