#!/bin/bash
set -e

# Read secrets from files
if [ ! -z "$MONGO_INITDB_ROOT_PASSWORD_FILE" ] && [ -f "$MONGO_INITDB_ROOT_PASSWORD_FILE" ]; then
    MONGO_INITDB_ROOT_PASSWORD=$(cat "$MONGO_INITDB_ROOT_PASSWORD_FILE")
fi

if [ ! -z "$DB_PASSWORD_FILE" ] && [ -f "$DB_PASSWORD_FILE" ]; then
    DB_PASSWORD=$(cat "$DB_PASSWORD_FILE")
fi

if [ ! -z "$DB_EXPORTER_PASSWORD_FILE" ] && [ -f "$DB_EXPORTER_PASSWORD_FILE" ]; then
    DB_EXPORTER_PASSWORD=$(cat "$DB_EXPORTER_PASSWORD_FILE")
fi

# Validate required environment variables
if [ -z "$MONGO_INITDB_ROOT_USERNAME" ]; then
    echo "ERROR: MONGO_INITDB_ROOT_USERNAME is not set"
    exit 1
fi

if [ -z "$MONGO_INITDB_ROOT_PASSWORD" ]; then
    echo "ERROR: MONGO_INITDB_ROOT_PASSWORD is not set"
    exit 1
fi

if [ -z "$MONGO_DB_NAME" ]; then
    echo "ERROR: MONGO_DB_NAME is not set"
    exit 1
fi

if [ -z "$DB_USER" ]; then
    echo "ERROR: DB_USER is not set"
    exit 1
fi

if [ -z "$DB_PASSWORD" ]; then
    echo "ERROR: DB_PASSWORD is not set"
    exit 1
fi

echo "✓ All required environment variables are set"
echo "  - MONGO_DB_NAME: $MONGO_DB_NAME"
echo "  - MONGO_DB_LOGS: ${MONGO_DB_LOGS:-not set}"

STATE_FILE="/data/db/.mongo_init_state"

step_completed() {
  grep -q "^$1=done$" "$STATE_FILE" 2>/dev/null
}

mark_step_done() {
  echo "$1=done" >> "$STATE_FILE"
  echo "✓ Step completed: $1"
}

echo "Waiting for MongoDB to be ready..."
sleep 10

# Initialize replica set only on the primary node
if [ ! -z "$MONGO_REPLICA_HOST_1" ] && [ "$(hostname)" = "$MONGO_REPLICA_HOST_1" ]; then

  if ! step_completed "replica_init"; then
    echo "Initializing replica set on primary node: $(hostname)"

    if mongosh --username "$MONGO_INITDB_ROOT_USERNAME" --password "$MONGO_INITDB_ROOT_PASSWORD" --quiet --eval "rs.status().ok" 2>/dev/null | grep -q "1"; then
      echo "Replica set already initialized, skipping..."
      mark_step_done "replica_init"
    else
      mongosh --username "$MONGO_INITDB_ROOT_USERNAME" --password "$MONGO_INITDB_ROOT_PASSWORD" <<EOF
rs.initiate({
  _id: "$MONGO_REPLICA_SET_NAME",
  members: [
    { _id: 0, host: "$MONGO_REPLICA_HOST_1:27017", priority: 2 },
    { _id: 1, host: "$MONGO_REPLICA_HOST_2:27017", priority: 1 }
  ]
})
EOF
      mark_step_done "replica_init"
    fi
  else
    echo "✓ Replica set initialization already completed, skipping..."
  fi

  if ! step_completed "replica_ready"; then
    echo "Waiting for replica set to be ready..."
    for i in {1..24}; do
      if mongosh --username "$MONGO_INITDB_ROOT_USERNAME" --password "$MONGO_INITDB_ROOT_PASSWORD" --quiet --eval "rs.status().ok" 2>/dev/null | grep -q "1"; then
        echo "Replica set is ready!"
        mark_step_done "replica_ready"
        break
      fi
      echo "Attempt $i/24: Replica set not ready yet, waiting 5 seconds..."
      sleep 5
    done
  else
    echo "✓ Replica set already ready, skipping wait..."
  fi

  if ! step_completed "node_primary"; then
    echo "Waiting for this node to become PRIMARY..."
    for i in {1..24}; do
      PRIMARY_STATUS=$(mongosh --username "$MONGO_INITDB_ROOT_USERNAME" --password "$MONGO_INITDB_ROOT_PASSWORD" --quiet --eval "rs.status().members.find(m => m.name.includes('$(hostname)')).stateStr" 2>/dev/null || echo "")
      if echo "$PRIMARY_STATUS" | grep -q "PRIMARY"; then
        echo "This node is now PRIMARY!"
        mark_step_done "node_primary"
        break
      fi
      echo "Attempt $i/24: This node is $PRIMARY_STATUS, waiting 5 seconds..."
      sleep 5
    done
  else
    echo "✓ This node is already PRIMARY, skipping wait..."
  fi

  # Create application user
  if ! step_completed "app_user"; then
    echo "Creating application user on PRIMARY node for database: $MONGO_DB_NAME"

    CONN_STRING="mongodb://$MONGO_INITDB_ROOT_USERNAME:$MONGO_INITDB_ROOT_PASSWORD@localhost:27017/admin?directConnection=true"
    if mongosh "$CONN_STRING" --quiet --eval "db.getSiblingDB('$MONGO_DB_NAME').getUser('$DB_USER')" 2>/dev/null | grep -q "user.*$DB_USER"; then
      echo "User $DB_USER already exists, skipping..."
      mark_step_done "app_user"
    else
      mongosh "mongodb://$MONGO_INITDB_ROOT_USERNAME:$MONGO_INITDB_ROOT_PASSWORD@localhost:27017/$MONGO_DB_NAME?authSource=admin&directConnection=true" --eval "db.createUser({user: '$DB_USER', pwd: '$DB_PASSWORD', roles: [{role: 'readWrite', db: '$MONGO_DB_NAME'}]})"
      echo "User $DB_USER created on database $MONGO_DB_NAME with readWrite role"
      mark_step_done "app_user"
    fi
  else
    echo "✓ Application user already created, skipping..."
  fi

  # Create monitoring/exporter user
  if ! step_completed "exporter_user"; then
    echo "Creating monitoring exporter user on PRIMARY node..."
    CONN_STRING="mongodb://$MONGO_INITDB_ROOT_USERNAME:$MONGO_INITDB_ROOT_PASSWORD@localhost:27017/admin?directConnection=true"
    if mongosh "$CONN_STRING" --quiet --eval "db.getUser('$DB_EXPORTER_USER')" 2>/dev/null | grep -q "user.*$DB_EXPORTER_USER"; then
      echo "Exporter user $DB_EXPORTER_USER already exists, skipping..."
      mark_step_done "exporter_user"
    else
      mongosh "$CONN_STRING" --eval "
        db.createUser({
          user: '$DB_EXPORTER_USER',
          pwd: '$DB_EXPORTER_PASSWORD',
          roles: [
            { role: 'clusterMonitor', db: 'admin' },
            { role: 'readAnyDatabase', db: 'admin' },
            { role: 'read', db: 'local' }
          ]
        })
      "
      echo "Exporter user $DB_EXPORTER_USER created"
      mark_step_done "exporter_user"
    fi
  else
    echo "✓ Exporter user already created, skipping..."
  fi

else
  echo "This node is SECONDARY, skipping user creation"
fi

# ✅ CORREGIDO: Crear colecciones de logs reemplazando nombres hardcodeados
if [ ! -z "$MONGO_DB_LOGS" ]; then
  if ! step_completed "logs_collections"; then
    echo "Creando colecciones e índices de logs..."
    echo "  - Base de datos principal: $MONGO_DB_NAME"
    echo "  - Base de datos de logs: $MONGO_DB_LOGS"

    # ✅ Crear versión personalizada del script con los nombres correctos de BD
    # Reemplazar 'viewlogs' por el valor de MONGO_DB_LOGS
    # Reemplazar 'dev_curso_spring' por el valor de MONGO_DB_NAME
    sed -e "s/db\.getSiblingDB('viewlogs')/db.getSiblingDB('$MONGO_DB_LOGS')/g" \
        -e "s/db\.getSiblingDB('dev_curso_spring')/db.getSiblingDB('$MONGO_DB_NAME')/g" \
        -e "s/print('Database: dev_curso_spring')/print('Database: $MONGO_DB_NAME')/g" \
        -e "s/print('✅ Colecciones e índices de logs inicializados correctamente en viewlogs')/print('✅ Colecciones e índices de logs inicializados correctamente en $MONGO_DB_LOGS')/g" \
        /usr/local/bin/init-logs-collections.js > /tmp/init-custom.js

    # Ejecutar el script personalizado
    mongosh "mongodb://$MONGO_INITDB_ROOT_USERNAME:$MONGO_INITDB_ROOT_PASSWORD@localhost:27017/admin?authSource=admin&directConnection=true" /tmp/init-custom.js

    # Limpiar archivo temporal
    rm -f /tmp/init-custom.js

    mark_step_done "logs_collections"
  else
    echo "✓ Colecciones de logs ya inicializadas, omitiendo..."
  fi
else
  echo "⚠️ MONGO_DB_LOGS no está definido, omitiendo creación de colecciones de logs"
fi

echo "=== MongoDB initialization completed successfully ==="
echo "State file: $STATE_FILE"
cat "$STATE_FILE"