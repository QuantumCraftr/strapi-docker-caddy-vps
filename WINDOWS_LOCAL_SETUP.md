# Windows Local Development Setup

Quick guide to run Strapi locally on Windows with Docker Desktop.

## Prerequisites

- ✅ Docker Desktop for Windows (installed and running)
- ✅ Git for Windows

## Quick Start

### 1. Create Docker Volume

Open **PowerShell** or **Command Prompt** and run:

```powershell
docker volume create strapi_db_data
```

**Note:** Only the database volume is needed. Strapi application code is built into the Docker image.

### 2. Create Required Directories

Still in PowerShell/CMD, from the project directory:

```powershell
# Create directories (src/ and config/ already exist from Strapi project)
New-Item -ItemType Directory -Force -Path public\uploads
New-Item -ItemType Directory -Force -Path database\migrations
New-Item -ItemType Directory -Force -Path backups
```

Or if you prefer using CMD:

```cmd
mkdir public\uploads
mkdir database\migrations
mkdir backups
```

**Note:** The `src/` and `config/` directories already exist as part of the Strapi 5.28.0 project files.

### 3. Environment File

A `.env` file has been created for you with secure credentials already generated.

**Location:** `.env` in the project root

You can modify:
- `GENERIC_TIMEZONE` - Change to your timezone if needed
- Other values are pre-configured for local development

### 4. Build and Start Strapi

**First time setup** - Build the Docker image (takes 3-5 minutes):

```powershell
docker compose up -d --build
```

**Subsequent starts** - Just start without building:

```powershell
docker compose up -d
```

### 5. Wait for Build and Initialization

First build and startup takes ~3-5 minutes. Monitor the progress:

```powershell
docker compose logs -f strapi
```

Look for:
```
Server started on port 1337
```

Press `Ctrl+C` to exit logs.

### 6. Access Strapi

Open your browser:

**Admin Panel:** http://localhost:1337/admin

On first visit, you'll be prompted to create your admin account.

## Common Commands

### View Logs
```powershell
docker compose logs -f strapi          # Strapi logs
docker compose logs -f strapi-db       # Database logs
```

### Stop Strapi
```powershell
docker compose down
```

### Rebuild and Restart (after code changes to src/ or config/)
```powershell
docker compose up -d --build
```

### Restart Only (after .env changes)
```powershell
docker compose restart strapi
```

### Check Status
```powershell
docker compose ps
```

### Access Strapi Container Shell
```powershell
docker compose exec strapi sh
```

### Access Database
```powershell
docker compose exec strapi-db psql -U strapi strapi
```

## Development Workflow

### Making Changes to Strapi

1. **Edit files in these directories:**
   - `./src/` - Your custom APIs, controllers, services
   - `./config/` - Strapi configuration
   - `./public/uploads/` - Uploaded media

2. **Restart Strapi to apply changes:**
   ```powershell
   docker compose restart strapi
   ```

3. **Changes are immediately visible** - These directories are bind-mounted into the container

### Creating Content Types

**Option 1: Via Admin Panel (Easy)**
1. Go to http://localhost:1337/admin
2. Click "Content-Type Builder"
3. Create your content types visually

**Option 2: Via Code**

Create a file like `src/api/article/content-types/article/schema.json`:

```json
{
  "kind": "collectionType",
  "collectionName": "articles",
  "info": {
    "singularName": "article",
    "pluralName": "articles",
    "displayName": "Article"
  },
  "options": {
    "draftAndPublish": true
  },
  "attributes": {
    "title": {
      "type": "string",
      "required": true
    },
    "content": {
      "type": "richtext"
    }
  }
}
```

Then restart:
```powershell
docker compose restart strapi
```

## Troubleshooting

### Port 1337 Already in Use
```powershell
# Find process using port 1337
netstat -ano | findstr :1337

# Kill process (replace PID with actual process ID)
taskkill /PID <PID> /F
```

### Database Connection Issues
```powershell
# Check if database is running
docker compose ps strapi-db

# Check database logs
docker compose logs strapi-db

# Restart database
docker compose restart strapi-db
```

### Strapi Won't Start
```powershell
# Check logs for errors
docker compose logs strapi

# Try clean restart
docker compose down
docker compose up -d
```

### Reset Everything (Clean Slate)
```powershell
# Stop containers
docker compose down

# Remove volumes (WARNING: deletes all data!)
docker volume rm strapi_data
docker volume rm strapi_db_data

# Recreate volumes
docker volume create strapi_data
docker volume create strapi_db_data

# Start again
docker compose up -d
```

## File Paths in Windows

Docker Desktop handles Windows paths automatically. Your directories:
- `C:\dev\intelligentiae\strapi-docker-caddy-vps\src` → `/srv/app/src` (in container)
- `C:\dev\intelligentiae\strapi-docker-caddy-vps\config` → `/srv/app/config` (in container)
- `C:\dev\intelligentiae\strapi-docker-caddy-vps\public\uploads` → `/srv/app/public/uploads` (in container)

## Performance Tips

### WSL2 Backend (Recommended)

Make sure Docker Desktop is using WSL2 backend:
1. Open Docker Desktop
2. Settings → General
3. Check "Use the WSL 2 based engine"

### Volume Performance

For better performance on Windows, consider:
1. Place project in WSL2 filesystem (e.g., `\\wsl$\Ubuntu\home\user\projects\`)
2. Or keep in Windows but ensure WSL2 integration is enabled

## Next Steps

1. **Create your first admin account** at http://localhost:1337/admin
2. **Explore the Content-Type Builder** to create your data models
3. **Check the main README.md** for production deployment to VPS
4. **Read "Development & Customization"** section in README.md for advanced workflows

## Backup Your Local Work

### Manual Backup (PowerShell)

```powershell
# Backup database
docker compose exec -T strapi-db pg_dump -U strapi strapi | Out-File -Encoding utf8 backup-$(Get-Date -Format 'yyyyMMdd').sql

# Or with gzip (requires gzip.exe in PATH)
docker compose exec -T strapi-db pg_dump -U strapi strapi | gzip > backup-$(Get-Date -Format 'yyyyMMdd').sql.gz
```

### Backup to Git

```powershell
git add src/ config/
git commit -m "Add new content types"
git push
```

## Resources

- [Strapi Documentation](https://docs.strapi.io/)
- [Docker Desktop for Windows](https://docs.docker.com/desktop/windows/)
- [Main README](README.md) - Full documentation

---

**Happy coding!** 🚀
