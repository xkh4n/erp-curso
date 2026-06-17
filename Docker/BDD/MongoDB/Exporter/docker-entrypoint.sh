#!/bin/sh
set -e

# Read password from Docker secret
if [ -f /run/secrets/db_mongo_exporter ]; then
    PASSWORD=$(cat /run/secrets/db_mongo_exporter)
else
    echo "ERROR: Password file not found at /run/secrets/db_mongo_exporter"
    exit 1
fi

# URL encode the password
# Replace special characters: / -> %2F, @ -> %40, : -> %3A, etc.
ENCODED_PASSWORD=$(echo -n "$PASSWORD" | sed 's/\//%2F/g; s/@/%40/g; s/:/%3A/g; s/ /%20/g; s/!/%21/g; s/#/%23/g; s/\$/%24/g; s/&/%26/g; s/+/%2B/g')

# Build MongoDB URI
MONGODB_URI="mongodb://${MONGODB_USER}:${ENCODED_PASSWORD}@${MONGODB_HOST}:27017/?directConnection=true&authSource=admin"

echo "Starting MongoDB Exporter..."
echo "Connecting to: mongodb://${MONGODB_USER}:****@${MONGODB_HOST}:27017/?directConnection=true&authSource=admin"

# Start exporter with the constructed URI
exec /mongodb_exporter \
  --mongodb.uri="$MONGODB_URI" \
  "$@"
