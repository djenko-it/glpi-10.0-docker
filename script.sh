#!/bin/bash

# GLPI version (update this to change the version)
VERSION_GLPI="10.0.14"

# Download URL
SRC_GLPI="https://github.com/glpi-project/glpi/releases/download/${VERSION_GLPI}/glpi-${VERSION_GLPI}.tgz"
TAR="glpi-${VERSION_GLPI}.tgz"
FOLDER_GLPI="glpi"
FOLDER_HTML="/var/www/html/"

# Apache configuration
APACHE_CONF_DIR="/etc/httpd/conf"
APACHE_CONF_D_DIR="/etc/httpd/conf.d"

# Create GLPI directory if it doesn't exist
if [ ! -d "${FOLDER_HTML}${FOLDER_GLPI}" ]; then
    echo "Downloading GLPI ${VERSION_GLPI}..."
    wget -P ${FOLDER_HTML} ${SRC_GLPI} || { echo "Failed to download GLPI"; exit 1; }
    
    echo "Extracting GLPI..."
    cd ${FOLDER_HTML} || exit 1
    tar -xzf ${TAR} || { echo "Failed to extract GLPI"; exit 1; }
    rm ${TAR}
    
    echo "Configuring Apache..."
    # Backup original httpd.conf
    if [ -f "${APACHE_CONF_DIR}/httpd.conf" ]; then
        mv ${APACHE_CONF_DIR}/httpd.conf ${APACHE_CONF_DIR}/httpd.conf.bak
    fi
    
    # Copy custom configurations
    cp /opt/httpd.conf ${APACHE_CONF_DIR}/ || { echo "Failed to copy httpd.conf"; exit 1; }
    cp /opt/glpi.conf ${APACHE_CONF_D_DIR}/ || { echo "Failed to copy glpi.conf"; exit 1; }
    
    # Set permissions
    chown -R apache:apache ${APACHE_CONF_DIR}/httpd.conf
    chown -R apache:apache ${APACHE_CONF_D_DIR}/glpi.conf
    
    echo "GLPI ${VERSION_GLPI} installed and configured successfully."
else
    echo "GLPI directory already exists at ${FOLDER_HTML}${FOLDER_GLPI}"
fi

# Set permissions for GLPI files
chown -R apache:apache ${FOLDER_HTML}${FOLDER_GLPI}

# Start Apache in foreground
echo "Starting Apache..."
exec /usr/sbin/apachectl -DFOREGROUND
