FROM postgres:16-alpine
LABEL description="PostgreSQL Primary con configuración personalizada"

USER root
RUN apk add --no-cache gettext musl-locales musl-locales-lang
ENV LANG=en_US.UTF-8

COPY config/postgresql.conf /etc/postgresql/postgresql.conf
COPY config/Development/pg_hba.conf /etc/postgresql/pg_hba.conf
COPY init/ /docker-entrypoint-initdb.d/

RUN chown -R postgres:postgres /etc/postgresql/ \
    && chown -R postgres:postgres /docker-entrypoint-initdb.d/ \
    && chmod 644 /etc/postgresql/postgresql.conf \
    && chmod 644 /etc/postgresql/pg_hba.conf \
    && chmod 755 /docker-entrypoint-initdb.d/*.sh \
    && chmod 644 /docker-entrypoint-initdb.d/*.template

USER postgres

CMD ["postgres", "-c", "config_file=/etc/postgresql/postgresql.conf", "-c", "hba_file=/etc/postgresql/pg_hba.conf"]