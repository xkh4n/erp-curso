FROM alpine:latest AS builder

# Download and extract mongodb_exporter from Percona image
FROM percona/mongodb_exporter:0.40 AS exporter

# Final stage with shell
FROM alpine:latest

# Copy mongodb_exporter binary
COPY --from=exporter /mongodb_exporter /mongodb_exporter

# Copy wrapper script
COPY docker-entrypoint.sh /docker-entrypoint.sh
RUN chmod +x /docker-entrypoint.sh

# Run as nobody user
USER nobody

EXPOSE 9216

ENTRYPOINT ["/docker-entrypoint.sh"]
CMD [""]
