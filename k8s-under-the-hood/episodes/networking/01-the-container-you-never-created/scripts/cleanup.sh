#!/bin/bash
# Part 01 cleanup: removes the pause-lab namespace (all three lab Pods).
# No cluster configuration was changed by this episode, so nothing else to undo.
set -euo pipefail

EP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=/dev/null
source "$EP_DIR/../_shared/lib.sh"

echo -e "${YELLOW}Removing the pause-lab namespace...${NC}"
kubectl delete namespace pause-lab --ignore-not-found

echo -e "${GREEN}✓ Part 01 cleaned up${NC}"
echo -e "${GREEN}✓ (the events log /tmp/pause-events.log on the worker is harmless; it is overwritten next run)${NC}"
