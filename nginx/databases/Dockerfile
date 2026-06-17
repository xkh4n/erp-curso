FROM nginx:alpine

# Instalar herramientas básicas
RUN apk add --no-cache bash

# Crear directorio para logs
RUN mkdir -p /var/log/nginx

# Exponer puertos para streams (bases de datos)
# PostgreSQL: 5432
# MongoDB: 27017
EXPOSE 5432 27017

# Argumento de build para el entorno (dev, prod, test)
ARG ENV=dev

# Copiar configuración de nginx para streams
COPY nginx.conf /etc/nginx/nginx.conf
COPY streams.${ENV}.conf /etc/nginx/streams.conf

# Health check
HEALTHCHECK --interval=30s --timeout=10s --retries=3 --start-period=10s \
    CMD nginx -t || exit 1

CMD ["nginx", "-g", "daemon off;"]
