#!/usr/bin/env bash
# Stop and remove this project's containers, networks and volumes (add --images to drop images).
source "$(dirname "$0")/_lib.sh"
load_env
if [ "${1:-}" = "--images" ]; then dc --profile local down -v --remove-orphans --rmi all; else dc --profile local down -v --remove-orphans; fi
