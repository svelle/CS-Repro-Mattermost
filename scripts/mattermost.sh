#!/bin/bash

# Mattermost v11+ uses distroless container images with no shell.
# All setup is done from the host using the REST API and direct config file manipulation.

MM_URL="http://localhost:8065"
MM_API="${MM_URL}/api/v4"
CONFIG_DIR="./volumes/mattermost/config"
CONFIG_FILE="${CONFIG_DIR}/config.json"
PATCH_FILE="./files/mattermost/defaultConfig.json"

setup() {
  if ! waitForStart; then
    echo "Mattermost failed to start. Stopping environment."
    make stop
    exit 1
  fi

  echo
  echo
  echo "Do you want to setup test data for Mattermost?"
  echo "This will overwrite some config and add a sysadmin user and a regular user."
  echo "If you are curious about the config changes check out the file ./files/mattermost/defaultConfig.json"
  echo "If you don't want to do this, just press enter."
  echo
  read -p "y / N   " -n 1 -r
  echo
  if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo ===========================================================
    echo
    echo "Setting up test data for Mattermost"
    echo
    echo ===========================================================

    patchConfig "$PATCH_FILE"

    echo "Restarting Mattermost to apply config changes..."
    docker restart cs-repro-mattermost >/dev/null 2>&1
    if ! waitForStart; then
      echo "Mattermost failed to restart after config patch."
      exit 1
    fi

    createUsers
    echoLogins
  else
    echo "Skipping test data setup for Mattermost."
  fi
}

patchConfig() {
  local patch_file="$1"

  if ! command -v jq &>/dev/null; then
    echo "Error: jq is required for config patching. Install it with your package manager."
    exit 1
  fi

  if [ ! -f "$CONFIG_FILE" ]; then
    echo "Error: config.json not found at ${CONFIG_FILE}. Is Mattermost running?"
    exit 1
  fi

  echo "Patching config.json with ${patch_file}..."
  local merged
  merged=$(jq -s '.[0] * .[1]' "$CONFIG_FILE" "$patch_file")
  echo "$merged" > "$CONFIG_FILE"
  echo "Config patched successfully."
}

createUsers() {
  echo "Creating sysadmin user..."
  local response
  response=$(curl -sf -X POST "${MM_API}/users" \
    -H "Content-Type: application/json" \
    -d '{
      "email": "sysadmin@example.com",
      "username": "sysadmin",
      "password": "Testpassword123!"
    }' 2>&1)

  if [ $? -ne 0 ]; then
    echo "Warning: Could not create sysadmin user (may already exist)."
  else
    echo "sysadmin user created."
  fi

  # Login as sysadmin to get a token for admin operations
  local token
  token=$(curl -sf -X POST "${MM_API}/users/login" \
    -H "Content-Type: application/json" \
    -d '{"login_id": "sysadmin", "password": "Testpassword123!"}' \
    -D - 2>/dev/null | grep -i '^token:' | tr -d '[:space:]' | cut -d: -f2)

  if [ -z "$token" ]; then
    echo "Warning: Could not login as sysadmin. Skipping role promotion and user-1 creation."
    return
  fi

  # Promote sysadmin to system_admin role
  curl -sf -X PUT "${MM_API}/users/me/roles" \
    -H "Content-Type: application/json" \
    -H "Authorization: Bearer ${token}" \
    -d '{"roles": "system_admin system_user"}' >/dev/null 2>&1

  echo "Creating user-1..."
  curl -sf -X POST "${MM_API}/users" \
    -H "Content-Type: application/json" \
    -H "Authorization: Bearer ${token}" \
    -d '{
      "email": "user-1@example.com",
      "username": "user-1",
      "password": "Testpassword123!"
    }' >/dev/null 2>&1

  if [ $? -ne 0 ]; then
    echo "Warning: Could not create user-1 (may already exist)."
  else
    echo "user-1 created."
  fi
}

total=0
max_wait_seconds=120

waitForStart() {
  echo "Waiting up to $max_wait_seconds seconds for Mattermost to start..."

  total=0
  while [[ "$total" -le "$max_wait_seconds" ]]; do
    if curl -sf "${MM_API}/system/ping" >/dev/null 2>&1; then
      echo "Mattermost is ready."
      return 0
    else
      ((total = total + 1))
      printf "."
      sleep 1
    fi
  done

  printf "\nMattermost didn't start in $max_wait_seconds seconds.\n"
  return 1
}

echoLogins() {
  echo
  echo ========================================================================
  echo
  echo "Mattermost logins:"
  echo
  echo "- System admin"
  echo "     - username: sysadmin"
  echo "     - password: Testpassword123!"
  echo "- Regular account:"
  echo "     - username: user-1"
  echo "     - password: Testpassword123!"
  echo "- LDAP or SAML account:"
  echo "     - username: professor"
  echo "     - password: professor"
  echo
  echo "For more logins check out https://github.com/coltoneshaw/CS-Repro-Mattermost#accounts"
  echo
  echo ========================================================================
}

"$@"
