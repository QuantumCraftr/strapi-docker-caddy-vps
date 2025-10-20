#!/bin/bash

#############################################
# Strapi 5.28 Installation Script
# Adapted for n8n-docker-caddy infrastructure
#############################################

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Helper functions
print_header() {
    echo -e "${BLUE}===================================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}===================================================${NC}"
}

print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

print_info() {
    echo -e "${BLUE}ℹ${NC} $1"
}

# Generate random base64 key
generate_key() {
    openssl rand -base64 32 | tr -d '\n'
}

# Generate APP_KEYS (4 keys separated by commas)
generate_app_keys() {
    echo "$(generate_key),$(generate_key),$(generate_key),$(generate_key)"
}

# Validate domain name format
validate_domain() {
    local domain=$1
    # Basic domain validation (allows subdomains, but not URLs)
    if [[ ! $domain =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*$ ]]; then
        return 1
    fi
    return 0
}

# Check prerequisites
check_prerequisites() {
    print_header "Checking Prerequisites"

    local has_error=0

    # Check if running as root
    if [ "$EUID" -eq 0 ]; then
        print_error "Do not run this script as root. Run as a regular user with Docker access"
        exit 1
    fi
    print_success "Not running as root"

    # Check OpenSSL
    if ! command -v openssl &> /dev/null; then
        print_error "OpenSSL is not installed. Install it with: apt install openssl (Debian/Ubuntu) or yum install openssl (CentOS/RHEL)"
        has_error=1
    else
        print_success "OpenSSL is installed"
    fi

    # Check Docker
    if ! command -v docker &> /dev/null; then
        print_error "Docker is not installed. Visit: https://docs.docker.com/engine/install/"
        has_error=1
    else
        print_success "Docker is installed ($(docker --version | cut -d' ' -f3 | tr -d ','))"
    fi

    # Check Docker Compose
    if ! command -v docker compose &> /dev/null; then
        print_error "Docker Compose is not installed. Visit: https://docs.docker.com/compose/install/"
        has_error=1
    else
        print_success "Docker Compose is installed"
    fi

    # Check if user is in docker group or has docker access
    if ! docker ps &> /dev/null; then
        print_error "Unable to access Docker. Solutions:"
        echo "  1. Add your user to docker group: sudo usermod -aG docker \$USER"
        echo "  2. Log out and log back in"
        echo "  3. Or run: newgrp docker"
        has_error=1
    else
        print_success "Docker access OK"
    fi

    # Check Docker daemon is running
    if ! docker info &> /dev/null; then
        print_error "Docker daemon is not running. Start it with: sudo systemctl start docker"
        has_error=1
    else
        print_success "Docker daemon is running"
    fi

    # Check available disk space (need at least 2GB)
    available_space=$(df -BG . | tail -1 | awk '{print $4}' | sed 's/G//')
    if [ "$available_space" -lt 2 ]; then
        print_warning "Low disk space: ${available_space}GB available (recommended: 2GB+)"
    else
        print_success "Sufficient disk space (${available_space}GB available)"
    fi

    # Check write permissions in current directory
    if [ ! -w "." ]; then
        print_error "No write permission in current directory"
        has_error=1
    else
        print_success "Write permission OK"
    fi

    # Exit if any prerequisite failed
    if [ $has_error -eq 1 ]; then
        echo ""
        print_error "Please fix the above errors before continuing"
        exit 1
    fi

    echo ""
}

# Collect configuration
collect_config() {
    print_header "Strapi Configuration"

    # Domain configuration with validation
    while true; do
        read -p "Domain name (default: yourdomain.com): " DOMAIN_NAME
        DOMAIN_NAME=${DOMAIN_NAME:-yourdomain.com}

        if validate_domain "$DOMAIN_NAME"; then
            break
        else
            print_error "Invalid domain format. Please enter a valid domain (e.g., example.com)"
        fi
    done

    read -p "Strapi subdomain (default: strapi): " STRAPI_SUBDOMAIN
    STRAPI_SUBDOMAIN=${STRAPI_SUBDOMAIN:-strapi}

    # Validate subdomain
    if ! validate_domain "${STRAPI_SUBDOMAIN}.${DOMAIN_NAME}"; then
        print_error "Invalid subdomain. Using default: strapi"
        STRAPI_SUBDOMAIN="strapi"
    fi

    # Timezone with validation
    read -p "Timezone (default: Europe/Paris): " TIMEZONE
    TIMEZONE=${TIMEZONE:-Europe/Paris}

    # Database configuration
    read -p "Database name (default: strapi): " DB_NAME
    DB_NAME=${DB_NAME:-strapi}

    # Validate database name (alphanumeric and underscore only)
    if [[ ! $DB_NAME =~ ^[a-zA-Z0-9_]+$ ]]; then
        print_warning "Invalid database name. Using default: strapi"
        DB_NAME="strapi"
    fi

    read -p "Database user (default: strapi): " DB_USER
    DB_USER=${DB_USER:-strapi}

    # Validate database user (alphanumeric and underscore only)
    if [[ ! $DB_USER =~ ^[a-zA-Z0-9_]+$ ]]; then
        print_warning "Invalid database user. Using default: strapi"
        DB_USER="strapi"
    fi

    print_info "Generating secure database password..."
    DB_PASSWORD=$(generate_key)

    echo ""
    print_success "Configuration collected:"
    echo "  - URL: https://${STRAPI_SUBDOMAIN}.${DOMAIN_NAME}"
    echo "  - Database: ${DB_NAME}"
    echo "  - User: ${DB_USER}"
    echo ""

    # Ask for confirmation
    read -p "Is this configuration correct? (Y/n): " CONFIRM
    if [ "$CONFIRM" = "n" ] || [ "$CONFIRM" = "N" ]; then
        print_info "Restarting configuration..."
        collect_config
        return
    fi
}

# Generate .env file
generate_env() {
    print_header "Generating .env File"

    if [ -f .env ]; then
        print_warning ".env file already exists"
        read -p "Do you want to replace it? (y/N): " REPLACE
        if [ "$REPLACE" != "y" ] && [ "$REPLACE" != "Y" ]; then
            print_info "Keeping existing .env file"
            return
        fi
        backup_file=".env.backup.$(date +%Y%m%d_%H%M%S)"
        mv .env "$backup_file"
        print_info "Old .env backed up to: $backup_file"
    fi

    print_info "Generating security keys..."

    APP_KEYS=$(generate_app_keys)
    API_TOKEN_SALT=$(generate_key)
    ADMIN_JWT_SECRET=$(generate_key)
    TRANSFER_TOKEN_SALT=$(generate_key)
    JWT_SECRET=$(generate_key)
    PREVIEW_SECRET=$(generate_key)

    cat > .env << EOF
# Domain Configuration
DOMAIN_NAME=${DOMAIN_NAME}
STRAPI_SUBDOMAIN=${STRAPI_SUBDOMAIN}
GENERIC_TIMEZONE=${TIMEZONE}

# Database Configuration
DATABASE_NAME=${DB_NAME}
DATABASE_USERNAME=${DB_USER}
DATABASE_PASSWORD=${DB_PASSWORD}

# Strapi Security Keys (Auto-generated - DO NOT SHARE)
APP_KEYS=${APP_KEYS}
API_TOKEN_SALT=${API_TOKEN_SALT}
ADMIN_JWT_SECRET=${ADMIN_JWT_SECRET}
TRANSFER_TOKEN_SALT=${TRANSFER_TOKEN_SALT}
JWT_SECRET=${JWT_SECRET}
STRAPI_ADMIN_CLIENT_PREVIEW_SECRET=${PREVIEW_SECRET}

# Generated on: $(date)
EOF

    if [ $? -ne 0 ]; then
        print_error "Failed to create .env file"
        exit 1
    fi

    chmod 600 .env
    print_success ".env file created with secure keys (permissions: 600)"
    echo ""
}

# Create Docker volumes
create_volumes() {
    print_header "Creating Docker Volumes"

    # Check if volumes exist
    if docker volume ls | grep -q "strapi_data"; then
        print_warning "strapi_data volume already exists"
    else
        if docker volume create strapi_data &> /dev/null; then
            print_success "strapi_data volume created"
        else
            print_error "Failed to create strapi_data volume"
            exit 1
        fi
    fi

    if docker volume ls | grep -q "strapi_db_data"; then
        print_warning "strapi_db_data volume already exists"
    else
        if docker volume create strapi_db_data &> /dev/null; then
            print_success "strapi_db_data volume created"
        else
            print_error "Failed to create strapi_db_data volume"
            exit 1
        fi
    fi

    # Verify volumes were created
    if ! docker volume inspect strapi_data &> /dev/null; then
        print_error "strapi_data volume verification failed"
        exit 1
    fi

    if ! docker volume inspect strapi_db_data &> /dev/null; then
        print_error "strapi_db_data volume verification failed"
        exit 1
    fi

    echo ""
}

# Create directories
create_directories() {
    print_header "Creating Directories"

    # Create directories with error checking
    for dir in config src public/uploads backups; do
        if ! mkdir -p "$dir" 2>/dev/null; then
            print_error "Failed to create directory: $dir"
            exit 1
        fi
    done

    # Set appropriate permissions for uploads directory
    # This ensures the Strapi container (usually runs as node user with UID 1000) can write
    chmod 755 public/uploads 2>/dev/null || print_warning "Could not set permissions on public/uploads"

    print_success "Directories created"
    print_info "Directory structure:"
    echo "  - ./config (Strapi configuration)"
    echo "  - ./src (Custom Strapi code)"
    echo "  - ./public/uploads (Upload directory - writable by container)"
    echo "  - ./backups (Backup storage)"
    echo ""
}

# Save credentials
save_credentials() {
    print_header "Saving Credentials"

    CREDENTIALS_FILE="credentials.txt"

    cat > $CREDENTIALS_FILE << EOF
=================================================
STRAPI DEPLOYMENT CREDENTIALS
=================================================

Deployment Date: $(date)

URL: https://${STRAPI_SUBDOMAIN}.${DOMAIN_NAME}
Admin Panel: https://${STRAPI_SUBDOMAIN}.${DOMAIN_NAME}/admin

Database Information:
  - Host: strapi-db (Docker network)
  - Port: 5432
  - Database: ${DB_NAME}
  - Username: ${DB_USER}
  - Password: ${DB_PASSWORD}

IMPORTANT NOTES:
  1. Create your admin account on first visit to /admin
  2. Store these credentials securely
  3. Never commit .env or credentials.txt to git
  4. Make regular backups using ./backup-strapi.sh

Security Keys (stored in .env):
  - APP_KEYS: Generated
  - API_TOKEN_SALT: Generated
  - ADMIN_JWT_SECRET: Generated
  - TRANSFER_TOKEN_SALT: Generated
  - JWT_SECRET: Generated
  - PREVIEW_SECRET: Generated

=================================================
EOF

    if [ $? -ne 0 ]; then
        print_error "Failed to create credentials file"
        exit 1
    fi

    chmod 600 $CREDENTIALS_FILE
    print_success "Credentials saved to $CREDENTIALS_FILE (permissions: 600)"
    echo ""
}

# Create backup script
create_backup_script() {
    print_header "Creating Backup Script"

    cat > backup-strapi.sh << 'EOF'
#!/bin/bash

BACKUP_DIR=~/backups/strapi
DATE=$(date +%Y%m%d_%H%M%S)
mkdir -p $BACKUP_DIR

echo "Starting Strapi backup at $(date)"

# Backup database
echo "Backing up database..."
docker compose exec -T strapi-db pg_dump -U strapi strapi | gzip > $BACKUP_DIR/strapi-db-$DATE.sql.gz

# Backup uploads
echo "Backing up uploads..."
docker run --rm -v strapi_data:/data -v $BACKUP_DIR:/backup alpine tar czf /backup/strapi-uploads-$DATE.tar.gz -C /data public/uploads 2>/dev/null || true

# Backup .env
echo "Backing up configuration..."
cp .env $BACKUP_DIR/env-$DATE.txt

# Keep only last 7 days
echo "Cleaning old backups..."
find $BACKUP_DIR -name "strapi-*" -mtime +7 -delete
find $BACKUP_DIR -name "env-*" -mtime +7 -delete

echo "Backup completed: $BACKUP_DIR"
ls -lh $BACKUP_DIR/*$DATE*
EOF

    if [ $? -ne 0 ]; then
        print_error "Failed to create backup script"
        exit 1
    fi

    chmod +x backup-strapi.sh
    print_success "Backup script created (backup-strapi.sh)"
    echo ""
}

# Verify docker-compose.yml exists
verify_docker_compose() {
    print_header "Verifying Docker Compose Configuration"

    if [ ! -f "docker-compose.yml" ]; then
        print_error "docker-compose.yml not found in current directory"
        print_info "Make sure you're running this script from the project directory"
        exit 1
    fi

    print_success "docker-compose.yml found"

    # Validate docker-compose.yml syntax
    if docker compose config &> /dev/null; then
        print_success "docker-compose.yml syntax is valid"
    else
        print_error "docker-compose.yml has syntax errors"
        print_info "Run 'docker compose config' to see details"
        exit 1
    fi

    echo ""
}

# Display next steps
display_next_steps() {
    print_header "Installation Complete!"

    echo -e "${GREEN}Strapi is ready to deploy!${NC}"
    echo ""
    echo "Next steps:"
    echo ""
    echo "1. Verify DNS configuration:"
    echo -e "   ${YELLOW}dig ${STRAPI_SUBDOMAIN}.${DOMAIN_NAME}${NC}"
    echo ""
    echo "2. Configure Caddy (see README.md 'Integration with Existing Caddy Setup' section)"
    echo "   Add this configuration to your Caddyfile:"
    echo ""
    echo -e "${YELLOW}"
    cat << EOF
${STRAPI_SUBDOMAIN}.${DOMAIN_NAME} {
    reverse_proxy strapi:1337 {
        header_up Host {host}
        header_up X-Real-IP {remote}
        header_up X-Forwarded-For {remote}
        header_up X-Forwarded-Proto {scheme}
        flush_interval -1
    }
    request_body {
        max_size 100MB
    }
}
EOF
    echo -e "${NC}"
    echo ""
    echo "3. Start Strapi:"
    echo -e "   ${YELLOW}docker compose up -d${NC}"
    echo ""
    echo "4. Check logs:"
    echo -e "   ${YELLOW}docker compose logs -f strapi${NC}"
    echo ""
    echo "5. Reload Caddy:"
    echo -e "   ${YELLOW}docker exec <caddy-container> caddy reload --config /etc/caddy/Caddyfile${NC}"
    echo ""
    echo "6. Access Strapi (after ~30 seconds):"
    echo -e "   ${GREEN}https://${STRAPI_SUBDOMAIN}.${DOMAIN_NAME}/admin${NC}"
    echo ""
    echo "7. Configure automatic backups (optional):"
    echo -e "   ${YELLOW}crontab -e${NC}"
    echo "   Add: 0 2 * * * $(pwd)/backup-strapi.sh"
    echo ""
    print_info "See README.md for detailed information"
    echo ""
    print_success "Credentials saved in: credentials.txt"
    print_warning "IMPORTANT: Keep credentials.txt and .env secure and never commit them to git!"
    echo ""
}

# Main execution
main() {
    clear
    print_header "Strapi 5.28 Setup Script"
    echo ""

    # Check if we're in the right directory
    if [ ! -f "setup.sh" ]; then
        print_error "Please run this script from the project directory"
        exit 1
    fi

    check_prerequisites
    verify_docker_compose
    collect_config
    generate_env
    create_volumes
    create_directories
    save_credentials
    create_backup_script
    display_next_steps
}

# Run main function
main
