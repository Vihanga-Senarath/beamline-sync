#!/usr/bin/env bash
set -euo pipefail

docker compose -f deploy/docker-compose.yml down -v --remove-orphans
docker compose -f deploy/docker-compose.yml up --build -d
echo "Cluster reset and restarted on sim_net."