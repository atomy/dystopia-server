#!/usr/bin/env bash
set -euo pipefail

IMAGE_NAME="${IMAGE_NAME:-atomy/dystopia-server}"
IMAGE_TAG="${IMAGE_TAG:-latest}"
# Unique by default so the Steam install layer is never served stale from cache
DYS_BUILDID="${DYS_BUILDID:-local-$(date +%Y%m%d%H%M%S)}"
# Steam branch to install: public or release_candidate
STEAM_BRANCH="${STEAM_BRANCH:-public}"

docker build \
  --build-arg "DYS_BUILDID=${DYS_BUILDID}" \
  --build-arg "STEAM_BRANCH=${STEAM_BRANCH}" \
  --tag "${IMAGE_NAME}:${IMAGE_TAG}" \
  "$(dirname "$(realpath "$0")")/.."

echo "Built ${IMAGE_NAME}:${IMAGE_TAG}"
