#!/bin/bash
#
# Copyright (c) 2026. Cloud Software Group, Inc.
# This file is subject to the license terms contained in the license file that is distributed with this file.
#
# Entrypoint of the RMS container image for BE 6.5.0 and above (Quarkus based RMS).
#
# The instance directory ($RMS_DATA_DIR) is expected to be a volume. On first start it is seeded from the
# configuration templates shipped in the image and a fresh JWT key pair and token encryption key are generated, so
# no two containers started from the same image share secrets. Existing files in the instance directory are never
# overwritten.
#
# Everything else is plain RMS configuration: set RMS_DB_HOST, RMS_DB_PORT, RMS_DB_NAME, RMS_DB_USER, RMS_DB_SCHEMA
# or any Quarkus property as an environment variable (QUARKUS_DATASOURCE_PASSWORD, RMS_BOOTSTRAP_ADMIN_PASSWORD,
# TIB_ACTIVATION, ...). Environment variables outrank the properties files.

set -eu

RMS_DATA_DIR="${RMS_DATA_DIR:?RMS_DATA_DIR is not set}"
RMS_SEED_DIR="${RMS_SEED_DIR:-/opt/tibco/rms-seed}"
RMS_CONF_DIR="$RMS_DATA_DIR/config"
RMS_SECRETS_FILE="$RMS_CONF_DIR/rms-secrets.properties"

log() { printf '%s\n' "$*"; }
die() { printf '[ERROR] %s\n' "$*" >&2; exit 1; }

# create instance directory layout
for d in config logs data/repos data/workspaces data/ear data/builds; do
    mkdir -p "$RMS_DATA_DIR/$d" || die "Cannot create [$RMS_DATA_DIR/$d]. Check the permissions of the volume mounted at [$RMS_DATA_DIR]."
done

# seed the configuration without overwriting what the operator already provided
if [ -d "$RMS_SEED_DIR/config" ]; then
    for f in "$RMS_SEED_DIR"/config/*; do
        [ -e "$RMS_CONF_DIR/$(basename "$f")" ] || cp "$f" "$RMS_CONF_DIR/"
    done
fi

[ -f "$RMS_SECRETS_FILE" ] || die "Secrets file [$RMS_SECRETS_FILE] not found. Mount a complete config directory or remove the partial one."

generate_secrets() {
    local tmp priv pub enc
    log "INFO: Generating RMS JWT key pair and token encryption key."
    umask 077
    # the seed copy keeps the template permissions (usually 0644); sed -i preserves them, so restrict before writing keys
    chmod 600 "$RMS_SECRETS_FILE" || die "Cannot restrict the permissions of [$RMS_SECRETS_FILE]."
    tmp="$(mktemp -d)"
    openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$tmp/p.pem" 2>/dev/null || die "openssl failed to generate the JWT key."
    openssl rsa -in "$tmp/p.pem" -pubout -out "$tmp/pub.pem" 2>/dev/null || die "openssl failed to derive the JWT public key."
    priv="$(grep -v -- '-----' "$tmp/p.pem" | tr -d '\r\n')"
    pub="$(grep -v -- '-----' "$tmp/pub.pem" | tr -d '\r\n')"
    enc="$(openssl rand -base64 32)"
    rm -rf "$tmp"
    # base64 has no '|' so it is a safe sed delimiter
    sed -i \
        -e "s|__RMS_GENERATE_JWT_SIGN_KEY__|$priv|" \
        -e "s|__RMS_GENERATE_JWT_PUBLIC_KEY__|$pub|" \
        -e "s|__RMS_GENERATE_TOKEN_ENCRYPTION_KEY__|$enc|" \
        "$RMS_SECRETS_FILE"
}

if grep -q '__RMS_GENERATE_' "$RMS_SECRETS_FILE"; then
    generate_secrets
fi

# The installer pins rms.license.sources to https://localhost:7070/ in application-prod.properties, which stops the jar
# from reading TIB_ACTIVATION. Environment variables outrank the properties files, so hand the value over explicitly.
if [ -n "${TIB_ACTIVATION:-}" ] && [ -z "${RMS_LICENSE_SOURCES:-}" ]; then
    export RMS_LICENSE_SOURCES="$TIB_ACTIVATION"
fi

exec "$BE_HOME/rms/bin/be-rms-server.sh" run
