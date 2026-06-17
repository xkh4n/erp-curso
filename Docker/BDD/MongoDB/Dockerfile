FROM mongo:8.2.3

# Copy initialization scripts to custom location (not /docker-entrypoint-initdb.d/ to avoid auto-execution)
COPY init.sh /usr/local/bin/mongo-init.sh
COPY entrypoint-wrapper.sh /usr/local/bin/entrypoint-wrapper.sh
COPY init-logs-collections.js /usr/local/bin/init-logs-collections.js

RUN chmod +x /usr/local/bin/mongo-init.sh && \
    chmod +x /usr/local/bin/entrypoint-wrapper.sh && \
    chmod 644 /usr/local/bin/init-logs-collections.js

# Create directory for keyfile with correct permissions
# NOTE: Keyfile will be mounted from Docker secrets at runtime
RUN mkdir -p /etc/mongodb && \
    chown -R mongodb:mongodb /etc/mongodb

EXPOSE 27017

# Use custom entrypoint wrapper
ENTRYPOINT ["/usr/local/bin/entrypoint-wrapper.sh"]
CMD ["mongod"]