#!/bin/bash
set -e

echo "🔄 Generando script SQL de inicialización leyendo secrets..."

TEMPLATE_FILE="/docker-entrypoint-initdb.d/01_setup.sql.template"
SCHEMA_FILE="/docker-entrypoint-initdb.d/02_schema.sql"
DATA_FILE="/docker-entrypoint-initdb.d/03_data.sql"
TEMP_SQL_FILE="/tmp/init_setup.sql"

# Función auxiliar para leer secrets
read_secret() {
    local file=$1
    if [ -f "$file" ] && [ -s "$file" ]; then
        cat "$file" | tr -d '\n\r' | sed 's/[[:space:]]*$//'
    else
        echo "❌ Error: Secret file not found or empty: $file" >&2
        exit 1
    fi
}

# 1. Manejo del SUFFIX
export SUFFIX="${SUFFIX:-}"
echo "📌 Suffix de ambiente configurado: '${SUFFIX}'"

# 2. Leer contraseñas desde los archivos de secrets
export PG_REPLICATOR_PASS=$(read_secret "$PG_REPLICATOR_PASS_FILE")
export PG_ADMIN_PASS=$(read_secret "$PG_ADMIN_PASS_FILE")
export PG_APP_USER_PASS=$(read_secret "$PG_APP_USER_PASS_FILE")
export PG_LOGGER_USER_PASS=$(read_secret "$PG_LOGGER_USER_PASS_FILE")
export PG_EXPORTER_USER_PASS=$(read_secret "$PG_EXPORTER_USER_PASS_FILE")
export POSTGRES_PASSWORD=$(read_secret "$POSTGRES_PASSWORD_FILE")

# 3. Validar template
if [ ! -f "$TEMPLATE_FILE" ]; then
    echo "❌ Error: Template file not found: $TEMPLATE_FILE"
    exit 1
fi

# 4. Reemplazar variables en el template
envsubst < "$TEMPLATE_FILE" > "$TEMP_SQL_FILE"

echo "✅ Script SQL de usuarios generado correctamente."

# 5. Ejecutar el SQL de usuarios
psql -v ON_ERROR_STOP=1 \
     --username "$POSTGRES_USER" \
     --dbname "$POSTGRES_DB" \
     -v PG_REPLICATOR_PASS="$PG_REPLICATOR_PASS" \
     -v PG_ADMIN_PASS="$PG_ADMIN_PASS" \
     -v PG_APP_USER_PASS="$PG_APP_USER_PASS" \
     -v PG_LOGGER_USER_PASS="$PG_LOGGER_USER_PASS" \
     -v PG_EXPORTER_USER_PASS="$PG_EXPORTER_USER_PASS" \
     -f "$TEMP_SQL_FILE"

echo "✅ Usuarios y permisos configurados exitosamente."

# 6. Ejecutar schema SQL
if [ -f "$SCHEMA_FILE" ]; then
    echo "🔄 Ejecutando schema SQL..."
    psql -v ON_ERROR_STOP=1 \
         --username "$POSTGRES_USER" \
         --dbname "$POSTGRES_DB" \
         -f "$SCHEMA_FILE"
    echo "✅ Schema creado exitosamente."
else
    echo "⚠️ Archivo de schema no encontrado: $SCHEMA_FILE"
fi

# 7. Ejecutar data SQL
if [ -f "$DATA_FILE" ]; then
    echo "🔄 Cargando datos iniciales..."
    psql -v ON_ERROR_STOP=1 \
         --username "$POSTGRES_USER" \
         --dbname "$POSTGRES_DB" \
         -f "$DATA_FILE"
    echo "✅ Datos cargados exitosamente."
else
    echo "⚠️ Archivo de datos no encontrado: $DATA_FILE"
fi

# Limpieza segura
rm -f "$TEMP_SQL_FILE"
unset PG_REPLICATOR_PASS PG_ADMIN_PASS PG_APP_USER_PASS PG_LOGGER_USER_PASS PG_EXPORTER_USER_PASS POSTGRES_PASSWORD

echo "🎉 Inicialización completa para ambiente ${SUFFIX:-'default'}."