#!/bin/bash
set -e

# Este script se ejecuta como wrapper del entrypoint original de MongoDB
# 1. Copia el keyfile desde secrets con permisos correctos
# 2. Ejecuta el init script DESPUÉS de que MongoDB esté completamente iniciado

# Preparar el keyfile desde Docker secrets
if [ -f /run/secrets/mongodb_keyfile ]; then
  echo "Setting up MongoDB keyfile..."
  cp /run/secrets/mongodb_keyfile /etc/mongodb/mongodb-keyfile
  chmod 400 /etc/mongodb/mongodb-keyfile
  chown mongodb:mongodb /etc/mongodb/mongodb-keyfile
  echo "✓ Keyfile configured successfully"
else
  echo "ERROR: MongoDB keyfile not found at /run/secrets/mongodb_keyfile"
  exit 1
fi

# Ejecutar el init script en segundo plano después de que MongoDB esté listo
# Solo en el nodo primario
if [ "${IS_PRIMARY_NODE}" = "true" ]; then
  (
    # Esperar a que MongoDB esté completamente iniciado
    echo "Waiting for MongoDB to be fully started..."
    sleep 20
    
    # Verificar que MongoDB esté corriendo y respondiendo
    MAX_ATTEMPTS=30
    ATTEMPT=0
    until mongosh --quiet --eval "db.adminCommand('ping')" > /dev/null 2>&1; do
      ATTEMPT=$((ATTEMPT + 1))
      if [ $ATTEMPT -ge $MAX_ATTEMPTS ]; then
        echo "ERROR: MongoDB did not start after $MAX_ATTEMPTS attempts"
        exit 1
      fi
      echo "Waiting for MongoDB to be ready... (attempt $ATTEMPT/$MAX_ATTEMPTS)"
      sleep 2
    done
    
    echo "✓ MongoDB is ready, running initialization script..."
    if [ -f /usr/local/bin/mongo-init.sh ]; then
      /bin/bash /usr/local/bin/mongo-init.sh 2>&1 | tee /tmp/init-script.log
      EXIT_CODE=${PIPESTATUS[0]}
      if [ $EXIT_CODE -ne 0 ]; then
        echo "ERROR: Init script failed with exit code $EXIT_CODE, check /tmp/init-script.log"
        exit $EXIT_CODE
      fi
      echo "✓ Initialization script completed successfully"
    else
      echo "WARNING: Init script not found at /usr/local/bin/mongo-init.sh"
    fi
  ) &
else
  echo "Secondary node - skipping initialization script"
fi

# Ejecutar el entrypoint original de MongoDB con todos los argumentos
exec docker-entrypoint.sh "$@"