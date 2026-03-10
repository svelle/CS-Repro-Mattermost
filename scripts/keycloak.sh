#!/bin/bash

DIR="./volumes/keycloak-postgres-data"

restore () {
  if [ -d "$DIR" ]; then
    echo ===========================================================
    echo
    echo "'$DIR' found, skipping keycloak setup"
    echo
    echo ===========================================================
  else
    echo ===========================================================
    echo
    echo "Warning: '$DIR' NOT found. Keycloak will start fresh."
    echo "You may need to configure the realm manually."
    echo
    echo ===========================================================
  fi
}

backup () {
  echo ===========================================================
  echo
  echo "Keycloak now uses PostgreSQL for storage."
  echo "To backup, use pg_dump against the keycloak-postgres container:"
  echo "  docker exec cs-repro-keycloak-postgres pg_dump -U keycloak keycloak > keycloak_backup.sql"
  echo "To restore:"
  echo "  docker exec -i cs-repro-keycloak-postgres psql -U keycloak keycloak < keycloak_backup.sql"
  echo
  echo ===========================================================
}

"$@"
