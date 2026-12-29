#!/bin/bash
#
# Copyright (c) 2026. Cloud Software Group, Inc.
# This file is subject to the license terms contained in the license file that is distributed with this file.
#
# Starts WebStudio (the Theia based browser IDE) that is shipped in the RMS container image for BE 6.5.0 and above.
#
# Run it from the RMS image instead of the default entrypoint (run-rms.sh), for example:
#   docker run -p 3000:3000 -e BE_RMS_SERVER_URL=http://rms:8081 \
#     --mount type=volume,src=rms-data,dst=/opt/tibco/rms-data/be/6.5/data,volume-subpath=data be-rms:6.5.0 ./run-webstudio.sh
#
# WebStudio opens the projects RMS checks out under <instance>/data/workspaces/<user>/<project>, so it must mount the
# data subdirectory of the RMS instance directory ($RMS_DATA_DIR) as the RMS container. Do not mount the whole instance
# directory: its config subdirectory holds rms-secrets.properties (JWT signing and token encryption keys), which a WebStudio
# session (it has a terminal) could read. volume-subpath needs Docker 26 or later and the data directory must already exist
# (start RMS first); with a bind mount use <instance directory on the host>/data.
#
# Settings (environment variables):
#   BE_RMS_SERVER_URL      RMS server URL, for example http://rms:8081 (required to work with RMS projects)
#   BE_STUDIO_HOST         listen address, default 0.0.0.0
#   BE_STUDIO_PORT         listen port, default 3000
#   BE_STUDIO_DEPLOYMENT   default shared
#   WEBSTUDIO_WORKSPACE    workspace folder opened at start, default /workspace
#   WEBSTUDIO_HOME         per user WebStudio config and logs folder (HOME), default /tmp/home

set -eu

WEBSTUDIO_DIR="${BE_HOME:?BE_HOME is not set}/webstudio"
WEBSTUDIO_LAUNCHER="$WEBSTUDIO_DIR/bin/webstudio"

log() { printf '%s\n' "$*"; }
die() { printf '[ERROR] %s\n' "$*" >&2; exit 1; }

[ -x "$WEBSTUDIO_LAUNCHER" ] || die "WebStudio launcher [$WEBSTUDIO_LAUNCHER] not found or not executable. The image was built without the WebStudio feature."

if [ -z "${BE_RMS_SERVER_URL:-}" ]; then
    log "WARN: BE_RMS_SERVER_URL is not set. WebStudio will start without an RMS server."
fi

export BE_STUDIO_HOST="${BE_STUDIO_HOST:-0.0.0.0}"
export BE_STUDIO_PORT="${BE_STUDIO_PORT:-3000}"
export BE_STUDIO_DEPLOYMENT="${BE_STUDIO_DEPLOYMENT:-shared}"

# the user's home may be missing or read only (for example a random user id on OpenShift)
export HOME="${WEBSTUDIO_HOME:-/tmp/home}"
WORKSPACE="${WEBSTUDIO_WORKSPACE:-/workspace}"
mkdir -p "$HOME" "$WORKSPACE" || die "Cannot create [$HOME] or [$WORKSPACE]."

exec "$WEBSTUDIO_LAUNCHER" "$WORKSPACE"
