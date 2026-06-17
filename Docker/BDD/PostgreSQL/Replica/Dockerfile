FROM postgres:16-alpine

LABEL description="PostgreSQL Replica con auto-clonación y secrets"

# ==========================================================
# 1. CONFIGURACIÓN COMO ROOT
# ==========================================================
USER root

# Instalar dependencias necesarias
RUN apk add --no-cache gettext bash musl-locales musl-locales-lang
ENV LANG=en_US.UTF-8
# Copiar el script como ENTRYPOINT principal (no en init.d)
COPY scripts/replica-entrypoint.sh /usr/local/bin/replica-entrypoint.sh

# Asignar permisos de ejecución
RUN chmod 755 /usr/local/bin/replica-entrypoint.sh \
    && chown postgres:postgres /usr/local/bin/replica-entrypoint.sh

# ==========================================================
# 2. CONFIGURAR ENTRYPOINT Y CMD
# ==========================================================
USER postgres

# Nuestro script será el entrypoint principal
ENTRYPOINT ["/usr/local/bin/replica-entrypoint.sh"]

# El comando por defecto sigue siendo postgres
CMD ["postgres"]