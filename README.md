# GLPI 10.0.x Docker Deployment

**Updated for AlmaLinux 9 + PHP 8.2 + MariaDB 10.11 + HTTPS**

This repository provides a Docker-based deployment for **GLPI 10.0.x**, the open-source IT asset management and helpdesk solution.

---

## 🚀 Quick Start

### Prerequisites
- Docker (v20.10+)
- Docker Compose (v2.0+)

### 1. Clone the Repository
```bash
git clone https://github.com/djenko-it/glpi-9.4.0.git
cd glpi-9.4.0
```

### 2. Create Environment File
Create a `.env` file to configure your database credentials:
```bash
cp .env.example .env
# Edit .env with your credentials
```

Example `.env` file:
```ini
# Database Configuration
DB_ROOT_PASSWORD=YourSecureRootPassword
DB_NAME=glpi
DB_USER=glpi
DB_PASSWORD=YourSecureUserPassword
```

### 3. Start the Stack
```bash
# For production (detached mode)
docker compose up -d

# For development (with logs)
docker compose up
```

### 4. Access GLPI
- **GLPI Application**: [https://localhost](https://localhost) or [http://localhost](http://localhost) (redirects to HTTPS)
- **PHPMyAdmin** (optional): [http://localhost:8080](http://localhost:8080)

---

## 📁 Project Structure
```
.
├── Dockerfile              # AlmaLinux 9 + Apache + PHP 8.2
├── docker-compose.yml      # Multi-container setup
├── script.sh               # Entrypoint script (GLPI installation)
├── httpd.conf              # Apache main configuration
├── glpi.conf               # GLPI VirtualHost (HTTP/HTTPS)
├── .gitignore              # Git ignore rules
├── .dockerignore           # Docker build ignore rules
└── README.md               # This file
```

---

## 🛠️ Configuration Details

### Dockerfile
- **Base Image**: AlmaLinux 9 (RHEL-compatible, long-term support)
- **Web Server**: Apache HTTPD 2.4
- **PHP**: 8.2 with required extensions for GLPI:
  - `php-mysqlnd` (MySQL/MariaDB support)
  - `php-ldap` (LDAP authentication)
  - `php-gd` (image processing)
  - `php-mbstring` (multi-byte string support)
  - `php-xml` (XML parsing)
  - `php-curl` (HTTP requests)
  - `php-opcache` (performance optimization)
  - `php-pecl-apcu` (caching)
  - `php-pecl-zip` (ZIP archive support)

### Apache Configuration
- **HTTP to HTTPS Redirect**: All HTTP traffic is automatically redirected to HTTPS
- **SSL**: Self-signed certificate (replace with Let's Encrypt for production)
- **Security**: Protected directories (`/config`, `/files`)

### GLPI Version
- **Default**: 10.0.14 (LTS - Long Term Support)
- **How to Update**: Edit `VERSION_GLPI` in `script.sh`

---

## 🌐 Docker Compose Services

| Service      | Image               | Ports          | Description                     |
|--------------|---------------------|----------------|---------------------------------|
| **mariadb**  | mariadb:10.11       | 3306           | Database server                 |
| **glpi**     | Built from Dockerfile | 80, 443       | GLPI application                 |
| **phpmyadmin** | phpmyadmin:latest  | 8080           | Database management (optional)  |

### Volumes
- `glpi_db_data`: MariaDB database files
- `glpi_data`: GLPI application files
- `glpi_httpd_conf`: Apache configuration
- `glpi_httpd_logs`: Apache logs

---

## 🔒 Security Recommendations

### 1. Change Default Credentials
Always change the default database passwords in your `.env` file:
```ini
DB_ROOT_PASSWORD=YourStrongRootPassword
DB_PASSWORD=YourStrongUserPassword
```

### 2. Use HTTPS in Production
For production environments, replace the self-signed certificate with a **Let's Encrypt** certificate:

1. **Option 1**: Use a reverse proxy (Nginx, Traefik) with Let's Encrypt
2. **Option 2**: Modify `glpi.conf` to use your own SSL certificates:
   ```apache
   SSLCertificateFile "/path/to/your/certificate.crt"
   SSLCertificateKeyFile "/path/to/your/private.key"
   SSLCertificateChainFile "/path/to/your/chain.crt"
   ```

### 3. Restrict Access
- Use a firewall to restrict access to ports 80, 443, and 3306
- Consider using Docker's internal networking for database connections

---

## 📝 GLPI Installation

After starting the containers:

1. **First Access**: Navigate to [https://localhost](https://localhost)
2. **Installation Wizard**: Follow the on-screen instructions
3. **Database Configuration**:
   - Host: `mariadb` (Docker service name)
   - Database: `glpi` (or your custom name)
   - User: `glpi` (or your custom user)
   - Password: (from your `.env` file)

---

## 🔄 Updating GLPI

To update to a newer version of GLPI:

1. Stop the containers:
   ```bash
   docker compose down
   ```

2. Edit `script.sh` and update the `VERSION_GLPI` variable:
   ```bash
   VERSION_GLPI="10.0.15"  # or newer
   ```

3. Remove the existing GLPI data (backup first!):
   ```bash
   docker volume rm glpi_data
   ```

4. Rebuild and start:
   ```bash
   docker compose up -d --build
   ```

---

## 🐛 Troubleshooting

### Common Issues

1. **Database Connection Failed**
   - Verify MariaDB is running: `docker compose ps`
   - Check credentials in `.env` file
   - Ensure the database service is healthy: `docker compose logs mariadb`

2. **GLPI Installation Stuck**
   - Check Apache logs: `docker compose logs glpi`
   - Verify PHP extensions are installed: `docker compose exec glpi php -m`

3. **Permission Issues**
   - Ensure volumes have correct permissions:
     ```bash
     docker compose exec glpi chown -R apache:apache /var/www/html/glpi
     ```

4. **HTTPS Not Working**
   - Verify SSL module is enabled in Apache
   - Check certificate paths in `glpi.conf`

---

## 📞 Support

- **GitHub Issues**: [djenko-it/glpi-9.4.0](https://github.com/djenko-it/glpi-9.4.0/issues)
- **GLPI Official Documentation**: [https://glpi-project.org/docs/](https://glpi-project.org/docs/)
- **Docker Hub**: [djenko/glpi](https://hub.docker.com/r/djenko/glpi) (if published)

---

## 📄 License

This project is open-source and available under the [GPL License](https://www.gnu.org/licenses/gpl-3.0.html).

GLPI itself is licensed under the [GPL License](https://glpi-project.org/license/).

---

## 🤝 Contributing

Contributions are welcome! Please open an issue or submit a pull request for any improvements.

---

*Last updated: June 2025*
