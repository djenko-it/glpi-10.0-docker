#!/bin/bash
# Point d'entrée du conteneur GLPI :
#   1. préparation des répertoires persistants et des permissions ;
#   2. attente de la base de données ;
#   3. installation ou mise à jour automatique du schéma GLPI ;
#   4. lancement du worker des tâches planifiées internes ;
#   5. démarrage de PHP-FPM puis d'Apache au premier plan (PID 1).
set -e -o pipefail

GLPI_HOME="/var/www/glpi"
GLPI_DATA_ROOT="/var/glpi"
APACHE_USER="apache"
DB_ATTEMPTS="${DB_ATTEMPTS:-120}"
CRON_INTERVAL="${GLPI_CRON_INTERVAL:-60}"

log() { echo "[glpi-entrypoint] $*"; }

# Exécuter une commande console GLPI en tant qu'utilisateur applicatif,
# depuis le répertoire de l'application.
run_console() {
    (cd "$GLPI_HOME" && runuser -u "$APACHE_USER" -- php bin/console "$@")
}

# --- 1. Répertoires persistants et permissions -------------------------------
log "Préparation des répertoires : ${GLPI_CONFIG_DIR}, ${GLPI_VAR_DIR}, ${GLPI_LOG_DIR}, ${GLPI_MARKETPLACE_DIR}"
mkdir -p "$GLPI_CONFIG_DIR" "$GLPI_VAR_DIR" "$GLPI_LOG_DIR" "$GLPI_MARKETPLACE_DIR" /run/php-fpm
chown -R "$APACHE_USER:$APACHE_USER" "$GLPI_DATA_ROOT"

# --- 2. Attente de la base de données -----------------------------------------
DB_CONFIG_COMPLETE=true
for var in GLPI_DB_HOST GLPI_DB_PORT GLPI_DB_NAME GLPI_DB_USER GLPI_DB_PASSWORD; do
    if [ -z "${!var:-}" ]; then
        DB_CONFIG_COMPLETE=false
    fi
done

if [ "$DB_CONFIG_COMPLETE" = true ]; then
    log "Attente de la base de données ${GLPI_DB_HOST}:${GLPI_DB_PORT}..."
    attempt=1
    until php -r '
        $c = @new mysqli();
        @$c->real_connect(getenv("GLPI_DB_HOST"), getenv("GLPI_DB_USER"),
                          getenv("GLPI_DB_PASSWORD"), "", (int) getenv("GLPI_DB_PORT"));
        exit($c->connect_error ? 1 : 0);
    ' >/dev/null 2>&1; do
        if [ "$attempt" -ge "$DB_ATTEMPTS" ]; then
            log "ERREUR : base de données injoignable après ${DB_ATTEMPTS} tentatives."
            exit 1
        fi
        attempt=$((attempt + 1))
        sleep 1
    done
    log "Base de données joignable."
else
    log "Variables GLPI_DB_* incomplètes : installation et mise à jour automatiques désactivées."
    log "L'assistant d'installation web reste disponible."
    GLPI_SKIP_AUTOINSTALL=true
    GLPI_SKIP_AUTOUPDATE=true
fi

# --- 3. Installation ou mise à jour automatique -------------------------------
# GLPI est considéré installé dès que son fichier de configuration existe.
if [ "$DB_CONFIG_COMPLETE" = true ] && [ -f "${GLPI_CONFIG_DIR}/config_db.php" ]; then
    if [ "${GLPI_SKIP_AUTOUPDATE:-false}" != "true" ]; then
        log "Installation existante détectée : application des mises à jour du schéma..."
        run_console database:update --no-interaction
        log "Mise à jour terminée."
    fi
elif [ "$DB_CONFIG_COMPLETE" = true ] && [ "${GLPI_SKIP_AUTOINSTALL:-false}" != "true" ]; then
    log "Aucune installation détectée : installation automatique de la base..."
    run_console database:install \
        --db-host="$GLPI_DB_HOST" \
        --db-port="$GLPI_DB_PORT" \
        --db-name="$GLPI_DB_NAME" \
        --db-user="$GLPI_DB_USER" \
        --db-password="$GLPI_DB_PASSWORD" \
        --default-language=fr_FR \
        --no-interaction
    log "Installation terminée."
    log "Identifiants par défaut : glpi / glpi (à modifier dès la première connexion)."
fi

# --- 4. Tâches planifiées internes de GLPI ------------------------------------
# Equivalent conteneurisé de l'entrée cron "php /var/www/glpi/front/cron.php"
# recommandée par la documentation GLPI.
if [ "${GLPI_CRONTAB_ENABLED:-1}" = "1" ]; then
    log "Démarrage du worker des tâches planifiées (toutes les ${CRON_INTERVAL} s)."
    (
        while true; do
            sleep "$CRON_INTERVAL"
            (cd "$GLPI_HOME" && runuser -u "$APACHE_USER" -- php front/cron.php) || true
        done
    ) &
fi

# --- 5. Services ---------------------------------------------------------------
log "Démarrage de PHP-FPM puis d'Apache..."
php-fpm -D
exec /usr/sbin/httpd -DFOREGROUND
