# Strapi Docker Caddy VPS

A production-ready Docker Compose setup for deploying [Strapi CMS](https://strapi.io/) with PostgreSQL database, designed to work seamlessly with Caddy reverse proxy.

## Overview

This project provides a complete Strapi deployment configuration that can be used:

1. **As part of an existing infrastructure** - Integrate with the [n8n-docker-caddy-easyinstall](https://github.com/QuantumCraftr/n8n-docker-caddy-easyinstall) stack or any existing Docker + Caddy setup
2. **As a standalone deployment** - Deploy Strapi independently on any VPS with Docker

## Features

- **Strapi 5.2.8** - Latest stable version
- **PostgreSQL 16** - Reliable and performant database
- **Production-ready** - Optimized configuration for production environments
- **Security-first** - Automatic generation of secure keys and secrets
- **Caddy integration** - Pre-configured for seamless Caddy reverse proxy setup
- **Auto-updates** - Watchtower labels for automatic container updates
- **Health checks** - Built-in health monitoring for both Strapi and PostgreSQL
- **Persistent storage** - Docker volumes for data persistence
- **Backup script** - Automated backup solution included

## Prerequisites

- Docker Engine (20.10+)
- Docker Compose (2.0+)
- A domain name with DNS configured
- (Optional) Existing Caddy setup for reverse proxy

## Quick Start

### Option 1: Automated Setup (Recommended)

Run the interactive setup script:

```bash
chmod +x setup.sh
./setup.sh
```

The script will:
- Verify prerequisites
- Collect configuration (domain, timezone, etc.)
- Generate secure credentials and keys
- Create necessary Docker volumes
- Set up directory structure
- Create backup script
- Save credentials securely

### Option 2: Manual Setup

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd strapi-docker-caddy-vps
   ```

2. **Copy and configure environment file**
   ```bash
   cp .env.example .env
   ```

3. **Edit `.env` and set your values**
   ```bash
   nano .env
   ```

   Update these variables:
   - `DOMAIN_NAME` - Your domain (e.g., `yourdomain.com`)
   - `STRAPI_SUBDOMAIN` - Subdomain for Strapi (e.g., `strapi`)
   - `GENERIC_TIMEZONE` - Your timezone (e.g., `Europe/Paris`)
   - `DATABASE_PASSWORD` - Secure database password
   - `APP_KEYS` - Generate 4 base64 keys: `openssl rand -base64 32` (repeat 4 times, comma-separated)
   - `API_TOKEN_SALT` - Generate: `openssl rand -base64 32`
   - `ADMIN_JWT_SECRET` - Generate: `openssl rand -base64 32`
   - `TRANSFER_TOKEN_SALT` - Generate: `openssl rand -base64 32`
   - `JWT_SECRET` - Generate: `openssl rand -base64 32`
   - `STRAPI_ADMIN_CLIENT_PREVIEW_SECRET` - Generate: `openssl rand -base64 32`

4. **Create Docker volumes**
   ```bash
   docker volume create strapi_data
   docker volume create strapi_db_data
   ```

5. **Create required directories**
   ```bash
   mkdir -p config src public/uploads backups
   ```

## Deployment

### Integration with Existing Caddy Setup

If you're using the [n8n-docker-caddy-easyinstall](https://github.com/QuantumCraftr/n8n-docker-caddy-easyinstall) stack or have an existing Caddy setup:

1. **Add to the same Docker network**

   Edit `docker-compose.yml` and add to the `strapi` service:
   ```yaml
   networks:
     - caddy_network  # or your existing network name
   ```

   And at the bottom of the file:
   ```yaml
   networks:
     caddy_network:
       external: true
   ```

2. **Add Strapi configuration to your Caddyfile**

   Copy the configuration from `Caddyfile.strapi` to your main Caddyfile, or add this block:

   ```
   strapi.yourdomain.com {
       reverse_proxy strapi:1337 {
           header_up Host {host}
           header_up X-Real-IP {remote}
           header_up X-Forwarded-For {remote}
           header_up X-Forwarded-Proto {scheme}
           flush_interval -1
           transport http {
               read_timeout 300s
               write_timeout 300s
           }
       }
       request_body {
           max_size 100MB
       }
   }
   ```

3. **Start Strapi**
   ```bash
   docker compose up -d
   ```

4. **Reload Caddy**
   ```bash
   docker exec <caddy-container-name> caddy reload --config /etc/caddy/Caddyfile
   ```

### Standalone Deployment

If deploying Strapi standalone (without existing Caddy):

1. **Deploy Caddy** (if not already running)
   ```bash
   docker run -d \
     --name caddy \
     --network caddy_network \
     -p 80:80 -p 443:443 \
     -v caddy_data:/data \
     -v caddy_config:/config \
     -v /path/to/Caddyfile:/etc/caddy/Caddyfile \
     caddy:latest
   ```

2. **Follow the "Integration with Existing Caddy Setup" steps above**

## Accessing Strapi

After deployment (wait ~30 seconds for Strapi to start):

1. **Access the admin panel**: `https://strapi.yourdomain.com/admin`
2. **Create your admin account** on first visit
3. **Start building your content types and API**

## Configuration Details

### Environment Variables

| Variable | Description | Example |
|----------|-------------|---------|
| `DOMAIN_NAME` | Your main domain | `yourdomain.com` |
| `STRAPI_SUBDOMAIN` | Subdomain for Strapi | `strapi` |
| `GENERIC_TIMEZONE` | Server timezone | `Europe/Paris` |
| `DATABASE_NAME` | PostgreSQL database name | `strapi` |
| `DATABASE_USERNAME` | PostgreSQL username | `strapi` |
| `DATABASE_PASSWORD` | PostgreSQL password | *secure password* |
| `APP_KEYS` | Strapi app keys (4 keys, comma-separated) | *auto-generated* |
| `API_TOKEN_SALT` | API token salt | *auto-generated* |
| `ADMIN_JWT_SECRET` | Admin JWT secret | *auto-generated* |
| `TRANSFER_TOKEN_SALT` | Transfer token salt | *auto-generated* |
| `JWT_SECRET` | JWT secret | *auto-generated* |
| `STRAPI_ADMIN_CLIENT_PREVIEW_SECRET` | Preview secret | *auto-generated* |

### Ports

- Strapi: `1337` (exposed only to localhost by default)
- PostgreSQL: `5432` (exposed only to localhost by default)

Public access is handled through Caddy reverse proxy with automatic HTTPS.

### Volumes

- `strapi_data` - Strapi application data, plugins, and uploaded files
- `strapi_db_data` - PostgreSQL database

Additional bind mounts:
- `./config` - Strapi configuration files
- `./src` - Custom Strapi code
- `./public/uploads` - Uploaded media files

## Backup & Restore

### Automated Backups

The setup script creates `backup-strapi.sh` for automated backups:

```bash
./backup-strapi.sh
```

This backs up:
- PostgreSQL database (compressed SQL dump)
- Uploaded files
- Environment configuration

Backups are stored in `~/backups/strapi` and automatically cleaned (keeps last 7 days).

**Schedule automatic backups** with cron:
```bash
crontab -e
# Add: 0 2 * * * /path/to/strapi-docker-caddy-vps/backup-strapi.sh
```

### Manual Backup

**Database:**
```bash
docker compose exec -T strapi-db pg_dump -U strapi strapi | gzip > backup-$(date +%Y%m%d).sql.gz
```

**Volumes:**
```bash
docker run --rm -v strapi_data:/data -v $(pwd):/backup alpine tar czf /backup/strapi-data-backup.tar.gz -C /data .
docker run --rm -v strapi_db_data:/data -v $(pwd):/backup alpine tar czf /backup/strapi-db-backup.tar.gz -C /data .
```

### Restore

**Database:**
```bash
gunzip < backup.sql.gz | docker compose exec -T strapi-db psql -U strapi strapi
```

**Volumes:**
```bash
docker run --rm -v strapi_data:/data -v $(pwd):/backup alpine sh -c "cd /data && tar xzf /backup/strapi-data-backup.tar.gz"
```

## Monitoring & Logs

**View Strapi logs:**
```bash
docker compose logs -f strapi
```

**View database logs:**
```bash
docker compose logs -f strapi-db
```

**Check health status:**
```bash
docker compose ps
```

**Health check endpoints:**
- Strapi: `http://localhost:1337/_health`
- PostgreSQL: automatic with `pg_isready`

## Troubleshooting

### Strapi won't start
- Check logs: `docker compose logs strapi`
- Verify environment variables in `.env`
- Ensure PostgreSQL is healthy: `docker compose ps strapi-db`

### Database connection issues
- Verify `DATABASE_PASSWORD` matches in `.env`
- Check if database container is running: `docker compose ps strapi-db`
- Check database logs: `docker compose logs strapi-db`

### Cannot access via domain
- Verify DNS is configured correctly: `dig strapi.yourdomain.com`
- Check Caddy logs for errors
- Ensure Caddy configuration is correct
- Verify containers are on the same network: `docker network inspect caddy_network`

### Uploads failing
- Check `request_body.max_size` in Caddyfile
- Verify permissions on `./public/uploads`
- Check available disk space

## Security Considerations

- All secrets are auto-generated using `openssl rand -base64 32`
- Database and Strapi ports are only exposed to localhost
- HTTPS is enforced through Caddy
- Environment file is set to `chmod 600` (owner read/write only)
- Security headers are configured in Caddy
- Regular updates via Watchtower labels

**Important:**
- Never commit `.env` or `credentials.txt` to version control
- Regularly update your Strapi and PostgreSQL images
- Keep backups in a secure location
- Use strong passwords for the admin account

## Updating

**Update Strapi version:**
1. Edit `docker-compose.yml` and change the image tag
2. Backup your data first!
3. Run: `docker compose pull && docker compose up -d`

**Automatic updates with Watchtower:**
The containers are labeled for Watchtower. If you have Watchtower running:
```bash
docker run -d \
  --name watchtower \
  -v /var/run/docker.sock:/var/run/docker.sock \
  containrrr/watchtower \
  --label-enable --cleanup
```

## Customization

### Custom Strapi Configuration

Place your custom configuration in:
- `./config/` - Server, database, middleware configuration
- `./src/` - Custom API code, plugins, services

### Upload Size Limits

Edit `Caddyfile` and adjust:
```
request_body {
    max_size 500MB  # Adjust as needed
}
```

### Database Tuning

For high-traffic sites, consider tuning PostgreSQL in `docker-compose.yml`:
```yaml
command: postgres -c max_connections=200 -c shared_buffers=256MB
```

## Related Projects

- [n8n-docker-caddy-easyinstall](https://github.com/QuantumCraftr/n8n-docker-caddy-easyinstall) - Complete n8n + Caddy + PostgreSQL stack
- [Strapi Documentation](https://docs.strapi.io/)
- [Caddy Server](https://caddyserver.com/)

## License

MIT License - see [LICENSE](LICENSE) file for details

## Support

For issues, questions, or contributions, please open an issue on GitHub.

---

**Note:** This setup is production-ready but should be reviewed and adapted to your specific security and performance requirements.
