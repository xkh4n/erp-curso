#!/bin/bash
set -e

echo "🔄 Iniciando entrypoint de Réplica PostgreSQL..."

# Función para leer secrets
read_secret() {
    local file=$1
    if [ -f "$file" ] && [ -s "$file" ]; then
        cat "$file" | tr -d '\n\r'
    else
        echo "❌ Error: Secret file not found or empty: $file" >&2
        return 1
    fi
}

# Esperar al primario
wait_for_primary() {
    local host="${1:-primary}"
    local user="${2:-postgres}"
    echo "⏳ Esperando al primario en ${host}..."
    
    for i in {1..30}; do
        if pg_isready -h "$host" -U "$user" -q 2>/dev/null; then
            echo "✅ Primario disponible. $host - $user"
            return 0
        fi
        echo "⏱ Intento $i/30 - Esperando..."
        sleep 2
    done
    echo "❌ Error: No se pudo conectar al primario" >&2
    return 1
}

# Variables de entorno
export SUFFIX="${SUFFIX:-}"
echo "📌 Suffix de ambiente: '${SUFFIX}'"

export PRIMARY_HOST="${PRIMARY_HOST:-pgvoyager01${SUFFIX}}"
export PRIMARY_PORT="${PRIMARY_PORT:-5432}"

# Usuario replicador (YA VIENE CON SUFFIX desde docker-compose)
export REPLICATOR_USER="${PG_REPLICATOR}"
echo "🔐 Usuario de replicación: ${REPLICATOR_USER}"

# Leer contraseña del replicador
if [ -n "$PG_REPLICATOR_PASS_FILE" ] && [ -f "$PG_REPLICATOR_PASS_FILE" ]; then
    export PGPASSWORD=$(read_secret "$PG_REPLICATOR_PASS_FILE")
else
    echo "❌ Error: PG_REPLICATOR_PASS_FILE no definida" >&2
    exit 1
fi


# Lógica de clonación
PG_DATA_DIR="/var/lib/postgresql/data"

if [ ! -f "${PG_DATA_DIR}/PG_VERSION" ]; then
    echo "📥 Datos no inicializados. Clonando desde primario..."
    
    wait_for_primary "$PRIMARY_HOST" "$REPLICATOR_USER"
    
    mkdir -p "$PG_DATA_DIR"
    
    # ✅ CRÍTICO: Especificar base de datos 'postgres' para replicación
    pg_basebackup -h "$PRIMARY_HOST" \
                  -p "$PRIMARY_PORT" \
                  -U "$REPLICATOR_USER" \
                  -D "$PG_DATA_DIR" \
                  -Fp -Xs -P -R -w \
                  -d "dbname=postgres"  # ← AGREGAR ESTO
    
    echo "✅ Clonación completada."
    chmod 700 "$PG_DATA_DIR"
    chown -R postgres:postgres "$PG_DATA_DIR"
else
    echo "ℹ️  Datos ya inicializados. Omitiendo clonación."
fi

# Limpieza
unset PGPASSWORD

echo "✅ Iniciando PostgreSQL en modo standby..."
exec docker-entrypoint.sh "$@"