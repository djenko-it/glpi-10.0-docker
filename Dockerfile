FROM almalinux:9

# Maintainer
LABEL maintainer="djenko-it <djenko-it@protonmail.com>"

# Install required packages and repositories
RUN dnf install -y dnf-utils && \
    dnf config-manager --set-enabled crb && \
    dnf install -y epel-release && \
    dnf install -y httpd && \
    dnf install -y --nobest php php-cli php-common php-mysqlnd php-ldap php-xmlrpc php-imap php-curl php-gd php-mbstring php-xml php-opcache php-pear php-pecl-apcu php-pecl-zip && \
    dnf install -y wget tar gzip && \
    dnf clean all -y && \
    rm -rf /var/cache/dnf

# Create a non-root user for Apache
RUN useradd -r -u 1000 -g apache apacheuser && \
    mkdir -p /var/www/html/glpi && \
    chown -R apacheuser:apache /var/www/html/glpi

# Copy configuration files
COPY script.sh /script.sh
COPY httpd.conf /opt/httpd.conf
COPY glpi.conf /opt/glpi.conf

# Set permissions
RUN chmod +x /script.sh && \
    chown apacheuser:apache /script.sh

# Expose ports
EXPOSE 80
EXPOSE 443

# Set working directory
WORKDIR /var/www/html

# Switch to non-root user
USER apacheuser

# Entrypoint
CMD ["/script.sh"]
