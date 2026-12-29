# GLPI 12.x sur AlmaLinux 9 (Apache httpd + PHP-FPM 8.4 via dépôt Remi)
# Image applicative : le code de GLPI est embarqué au build, seules les données
# (config, fichiers, logs, marketplace) sont externalisées dans /var/glpi.

FROM almalinux:9

# Version de GLPI embarquée (mettre à jour avec --build-arg GLPI_VERSION=12.0.x)
ARG GLPI_VERSION=12.0.3
ARG GLPI_URL="https://github.com/glpi-project/glpi/releases/download/${GLPI_VERSION}/glpi-${GLPI_VERSION}.tgz"

LABEL org.opencontainers.image.title="GLPI ${GLPI_VERSION} sur AlmaLinux 9" \
      org.opencontainers.image.description="GLPI ${GLPI_VERSION} avec Apache httpd et PHP-FPM 8.4 (dépôt Remi)" \
      org.opencontainers.image.authors="djenko-it <djenko-it@protonmail.com>" \
      org.opencontainers.image.url="https://github.com/djenko-it/glpi-10.0-docker" \
      org.opencontainers.image.source="https://github.com/djenko-it/glpi-10.0-docker" \
      org.opencontainers.image.licenses="GPL-3.0-or-later"

# 1. Dépendances système : Apache + PHP 8.4 (Remi) + extensions requises par GLPI 12.
#    Remarque : curl, exif, bz2, Phar, fileinfo, sodium, ctype, openssl et session
#    sont fournis par php-common. Le dépôt CRB et EPEL sont nécessaires à Remi.
RUN dnf install -y dnf-utils && \
    dnf config-manager --set-enabled crb && \
    dnf install -y epel-release && \
    dnf install -y "https://rpms.remirepo.net/enterprise/remi-release-9.rpm" && \
    dnf module reset -y php && \
    dnf module enable -y php:remi-8.4 && \
    dnf install -y --setopt=install_weak_deps=False \
        httpd \
        curl \
        tar \
        gzip \
        php \
        php-fpm \
        php-bcmath \
        php-gd \
        php-intl \
        php-ldap \
        php-mbstring \
        php-mysqlnd \
        php-opcache \
        php-xml \
        php-pecl-apcu \
        php-pecl-zip \
    && dnf clean all \
    && rm -rf /var/cache/dnf

# 2. Application GLPI : téléchargée au build pour une image figée et reproductible.
#    L'archive officielle de release embarque déjà les dépendances Composer (vendor/).
RUN mkdir -p /var/www/glpi && \
    curl -fsSL "${GLPI_URL}" | tar -xz --strip-components=1 -C /var/www/glpi && \
    chown -R apache:apache /var/www/glpi && \
    find /var/www/glpi -type d -exec chmod 0755 {} + && \
    find /var/www/glpi -type f -exec chmod 0644 {} + && \
    chmod +x /var/www/glpi/bin/console

# 3. Données persistantes, hors du répertoire applicatif (convention de l'image
#    officielle GLPI). Le volume "glpi_data" monte sur /var/glpi.
ENV GLPI_CONFIG_DIR=/var/glpi/config \
    GLPI_VAR_DIR=/var/glpi/files \
    GLPI_LOG_DIR=/var/glpi/logs \
    GLPI_MARKETPLACE_DIR=/var/glpi/marketplace

RUN mkdir -p /var/glpi/config /var/glpi/files /var/glpi/logs /var/glpi/marketplace && \
    chown -R apache:apache /var/glpi

# 4. Configuration applicative et point d'entrée
COPY config/glpi.conf /etc/httpd/conf.d/glpi.conf
COPY config/php/90-glpi.ini /etc/php.d/90-glpi.ini
COPY config/php-fpm/www.conf /etc/php-fpm.d/www.conf
COPY entrypoint.sh /entrypoint.sh

RUN chmod 0755 /entrypoint.sh

EXPOSE 80

STOPSIGNAL SIGTERM

WORKDIR /var/www/glpi

ENTRYPOINT ["/entrypoint.sh"]
