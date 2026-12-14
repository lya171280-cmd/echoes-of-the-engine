#!/usr/bin/env bash
# ENGINE RELAY — run every stage in order, from a clean slate.
set -u
cd "$(dirname "$0")"
rm -rf world/relay.json build dist .godotcfg
exec python3 orchestrator.py "$@"
