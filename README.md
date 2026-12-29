# GLPI 12 sur Docker

Déploiement Docker de [GLPI](https://glpi-project.org) 12, la solution libre de gestion de parc et de helpdesk IT.

La stack embarque GLPI 12.0.3 sur AlmaLinux 9 avec Apache httpd, PHP-FPM 8.4 (dépôt Remi) et MariaDB 11.4 LTS. Le conteneur installe GLPI tout seul au premier démarrage et applique les mises à jour du schéma à chaque démarrage suivant.

## Démarrage rapide

Prérequis : Docker 23+ et le plugin Compose v2.

1. Récupérer le dépôt :

   ```bash
   git clone https://github.com/djenko-it/glpi-10.0-docker.git
   cd glpi-10.0-docker
   ```

2. Créer le fichier `.env` et renseigner des mots de passe forts (obligatoires, le lancement échoue sinon) :

   ```bash
   cp .env.example .env
   ```

3. Construire et démarrer :

   ```bash
   docker compose up -d --build
   ```

GLPI est alors accessible sur `http://localhost`. L'installation de la base est automatique : au premier accès, connectez-vous avec `glpi` / `glpi` et changez ces identifiants immédiatement.

phpMyAdmin est fourni en option, il n'est pas démarré par défaut :

```bash
docker compose --profile tools up -d
```

## Contenu de la stack

| Composant    | Version                | Rôle                                  |
|--------------|------------------------|---------------------------------------|
| GLPI         | 12.0.3                 | Application (embarquée dans l'image)  |
| Base OS      | AlmaLinux 9            | Image applicative                     |
| Apache httpd | 2.4 (dépôts AlmaLinux) | Serveur web, sert uniquement `/public`|
| PHP-FPM      | 8.4 (dépôt Remi)       | Interpréteur PHP                      |
| MariaDB      | 11.4 LTS               | Base de données (conteneur dédié)     |

PHP 8.4 est installé avec les extensions exigées par GLPI 12 : mysqli, gd, intl, ldap, mbstring, xml, curl, bcmath, zip, opcache, APCu, exif, bz2.

## Configuration

Tout se règle dans le fichier `.env` (voir `.env.example`) :

| Variable            | Défaut     | Description                                            |
|---------------------|------------|--------------------------------------------------------|
| `TZ`                | Europe/Paris | Fuseau horaire des conteneurs                        |
| `GLPI_VERSION`      | 12.0.3     | Version de GLPI construite dans l'image               |
| `HTTP_PORT`         | 80         | Port HTTP exposé sur l'hôte                           |
| `DB_NAME`           | glpi       | Base de données                                        |
| `DB_USER`           | glpi       | Utilisateur applicatif                                |
| `DB_PASSWORD`       | (requis)   | Mot de passe applicatif                                |
| `DB_ROOT_PASSWORD`  | (requis)   | Mot de passe root MariaDB                              |
| `GLPI_SKIP_AUTOINSTALL` | false  | Désactive l'installation automatique (assistant web)  |
| `GLPI_SKIP_AUTOUPDATE`  | false  | Désactive la mise à jour automatique du schéma        |
| `GLPI_CRONTAB_ENABLED`  | 1      | Active le worker des tâches planifiées                |
| `PMA_PORT`          | 8081       | Port de phpMyAdmin (profil `tools`)                    |

## Fonctionnement du conteneur applicatif

Le point d'entrée `entrypoint.sh` effectue au démarrage :

1. création des répertoires persistants et application des permissions ;
2. attente de la disponibilité de la base (jusqu'à 120 s) ;
3. si GLPI n'est pas installé : `bin/console database:install` avec les identifiants de `.env` (langue par défaut : français) ; s'il est installé : `bin/console database:update` ;
4. démarrage d'une boucle exécutant `front/cron.php` toutes les 60 s (tâches planifiées internes de GLPI) ;
5. démarrage de PHP-FPM puis d'Apache au premier plan.

Seules les données vivent dans des volumes, le code applicatif est figé dans l'image :

| Volume       | Point de montage | Contenu                                        |
|--------------|------------------|------------------------------------------------|
| `glpi_data`  | `/var/glpi`      | config, fichiers, logs et marketplace de GLPI  |
| `db_data`    | `/var/lib/mysql` | Données MariaDB                                |

Apache ne sert que le répertoire `public` de GLPI. Les répertoires sensibles (`config`, `files`, `install`, `vendor`, etc.) ne sont pas exposés, même si la configuration Apache était modifiée.

## Mise à jour de GLPI

La version est figée à la construction de l'image :

1. mettre à jour `GLPI_VERSION` dans `.env` (dernière version : [releases GLPI](https://github.com/glpi-project/glpi/releases)) ;
2. reconstruire et redémarrer :

   ```bash
   docker compose up -d --build
   ```

Au démarrage suivant, `database:update` applique les migrations automatiquement. Faites une sauvegarde de la base avant toute montée de version majeure.

## Sauvegarde et restauration

Sauvegarde de la base :

```bash
docker compose exec db mariadb-dump -u root -p glpi > backup_glpi_$(date +%F).sql
```

Restauration :

```bash
cat backup_glpi_2026-12-29.sql | docker compose exec -T db mariadb -u root -p glpi
```

Les fichiers GLPI (documents, pièces jointes) sont dans le volume `glpi_data` : sauvegardez-le avec vos outils habituels (`docker run --rm -v glpi_glpi_data:/data -v $(pwd):/backup alpine tar czf /backup/glpi_data.tar.gz -C /data .`).

## Support des fuseaux horaires

Pour activer les fuseaux horaires dans GLPI (dates/heures exactes dans l'application) :

```bash
docker compose exec db mariadb -u root -p -e "GRANT SELECT ON mysql.time_zone_name TO 'glpi'@'%'; FLUSH PRIVILEGES;"
docker compose exec glpi php bin/console database:enable_timezones
```

## Sécurité

- Les mots de passe sont obligatoires dans `.env` : aucun mot de passe par défaut n'est embarqué, la stack refuse de démarrer sans eux.
- La base de données n'est pas exposée sur l'hôte. En cas de besoin, l'accès local est possible en décommentant la section `ports` du service `db`.
- Le conteneur applicatif n'écoute qu'en HTTP sur le port 80. Pour le HTTPS, placez un reverse proxy (Traefik, Caddy, Nginx) devant avec Let's Encrypt, c'est la pratique recommandée pour les conteneurs.
- Le compte `glpi` / `glpi` doit être changé dès la première connexion, ainsi que les mots de passe par défaut des comptes `post-only`, `tech` et `normal`.
- PHP est durci : cookies de session `HttpOnly` et `SameSite=Lax`, `expose_php` désactivé, version PHP masquée dans les en-têtes Apache.

## Dépannage

Suivre les logs :

```bash
docker compose logs -f glpi
docker compose logs -f db
```

Vérifier l'état des services et des healthchecks :

```bash
docker compose ps
```

Lancer une commande console GLPI dans le conteneur :

```bash
docker compose exec glpi php bin/console list
docker compose exec glpi php bin/console db:check
```

Si la page reste en erreur 500 après une mise à jour, vérifier les logs applicatifs dans le volume : `docker compose exec glpi tail -n 100 /var/glpi/logs/`.

## Licence

Ce dépôt est publié sous licence [GPL-3.0](https://www.gnu.org/licenses/gpl-3.0.html). GLPI lui-même est un logiciel libre sous licence GPL-3.0, édité par [Teclib'](https://www.teclib.com).
