# Kubernetes Cluster Runtime Custom Notes

## Issue: `./scripts/10-create-kind.sh` fails

### Root Cause

The script fails because the `DOCKER_HOST` environment variable is set to Podman's socket path, but Podman is not running.

In `~/.bashrc` line 125:
```bash
export DOCKER_HOST="unix://$XDG_RUNTIME_DIR/podman/podman.sock"
```

This causes Docker CLI (and by extension, `kind`) to attempt connecting to `/run/user/1000/podman/podman.sock`, which does not exist. Meanwhile, the Docker daemon is running correctly at `/run/docker.sock`.

### Fix Options

**Option 1 - Quick fix (run script once):**
```bash
unset DOCKER_HOST && ./scripts/10-create-kind.sh
```

**Option 2 - Permanent fix (recommended):**
Comment out or remove line 125 from `~/.bashrc`:
```bash
sed -i '125s/^/# /' ~/.bashrc
source ~/.bashrc
```
Then run the script normally:
```bash
./scripts/10-create-kind.sh
```

**Option 3 - Explicitly use Docker socket:**
```bash
export DOCKER_HOST="unix:///run/docker.sock"
./scripts/10-create-kind.sh
```

### Verification

After applying the fix, verify Docker is accessible:
```bash
docker info --format '{{.ServerVersion}}'
```
Should return the Docker server version (e.g., `29.10.1`).

The script creates a `kind` cluster named `gitops-workshop` with port 30080 exposed on the host, which is required for subsequent workshop steps.
