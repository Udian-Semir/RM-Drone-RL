#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TENSORBOARD_BIN="${PROJECT_ROOT}/.venv-omnidrones/bin/tensorboard"
TENSORBOARD_HOST="${TENSORBOARD_HOST:-127.0.0.1}"
TENSORBOARD_PORT="${TENSORBOARD_PORT:-6006}"
TENSORBOARD_ROOT="${TENSORBOARD_ROOT:-${PROJECT_ROOT}/runs/tensorboard}"

if [[ ! -x "${TENSORBOARD_BIN}" ]]; then
    echo "TensorBoard is not installed. Run scripts/setup_omnidrones.sh first." >&2
    exit 1
fi

mkdir -p "${TENSORBOARD_ROOT}"
echo "TensorBoard logs: ${TENSORBOARD_ROOT}"
echo "Open: http://127.0.0.1:${TENSORBOARD_PORT}"

exec "${TENSORBOARD_BIN}" \
    --logdir "${TENSORBOARD_ROOT}" \
    --host "${TENSORBOARD_HOST}" \
    --port "${TENSORBOARD_PORT}"
