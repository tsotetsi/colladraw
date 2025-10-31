#!/usr/bin/env bash
set -euo pipefail

DATA_DIR="/app/spacetime_data"
PRIVATE_KEY="${DATA_DIR}/jwt_private.pem"
PUBLIC_KEY="${DATA_DIR}/jwt_public.pem"

echo "[entrypoint] Using data directory: ${DATA_DIR}"
mkdir -p "$DATA_DIR"

if [ "$(id -u)" = "0" ]; then
    echo "[entrypoint] Setting ownership for persistent data..."
    chown -R spacetime:spacetime "$DATA_DIR" 2>/dev/null || \
      echo "[entrypoint] Warning: could not change ownership of $DATA_DIR. Check USER/UID."
fi

# Generate PKCS#8 ECDSA keypair if missing
if [ ! -f "$PRIVATE_KEY" ] || [ ! -f "$PUBLIC_KEY" ]; then
    echo "[entrypoint] No JWT keypair found — generating PKCS#8 ECDSA (P-256) keypair..."
    openssl ecparam -name prime256v1 -genkey -noout -out temp_ecdsa_key.pem
    openssl pkcs8 -topk8 -in temp_ecdsa_key.pem -nocrypt -out "$PRIVATE_KEY"
    openssl ec -in temp_ecdsa_key.pem -pubout -out "$PUBLIC_KEY"
    rm temp_ecdsa_key.pem
    echo "[entrypoint] ECDSA keypair generated."
else
    echo "[entrypoint] Existing JWT keypair found."
fi

# Set proper permissions
chmod 600 "$PRIVATE_KEY"
chmod 644 "$PUBLIC_KEY"

echo "[entrypoint] Starting SpacetimeDB..."
exec spacetime start \
  --data-dir "$DATA_DIR" \
  --jwt-pub-key-path "$PUBLIC_KEY" \
  --jwt-priv-key-path "$PRIVATE_KEY" \
  --listen-addr 0.0.0.0:3000