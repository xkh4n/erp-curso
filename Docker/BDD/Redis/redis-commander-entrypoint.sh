#!/bin/sh
set -e

# Leer secretos desde archivos
REDIS_PASS=$(cat /run/secrets/redis_password)
HTTP_PASS=$(cat /run/secrets/redis_http_password)
HTTP_USER_VAL=$(cat /run/secrets/redis_http_user)

# Exportar variables de entorno con los valores reales
export REDIS_PASSWORD="$REDIS_PASS"
export HTTP_PASSWORD="$HTTP_PASS"
export HTTP_USER="$HTTP_USER_VAL"

# Configurar REDIS_HOSTS con la contraseña real (no la ruta)
export REDIS_HOSTS="local:erpramisdev:6379:0:${REDIS_PASS}"

# Ejecutar redis-commander con las variables configuradas
exec node ./bin/redis-commander