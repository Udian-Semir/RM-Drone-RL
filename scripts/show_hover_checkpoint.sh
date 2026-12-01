#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OMNI_PYTHON="${PROJECT_ROOT}/.venv-omnidrones/bin/python"
OMNIDRONES_ROOT="${PROJECT_ROOT}/third_party/OmniDrones"
CHECKPOINT="${1:-${PROJECT_ROOT}/runs/tensorboard/hover-ppo-20261201-222623/checkpoint_final.pt}"

if [[ ! -f "${CHECKPOINT}" ]]; then
    echo "Checkpoint not found: ${CHECKPOINT}" >&2
    exit 1
fi

export OMNI_KIT_ACCEPT_EULA=YES
export PYTHONUNBUFFERED=1

ISAACSIM_ROOT="$(${OMNI_PYTHON} -c 'import isaacsim, os; print(os.environ.get("ISAAC_PATH", os.path.dirname(isaacsim.__file__)))')"
export EXP_PATH="${ISAACSIM_ROOT}/apps"

cd "${OMNIDRONES_ROOT}/scripts"
exec "${OMNI_PYTHON}" "${PROJECT_ROOT}/scripts/show_omnidrones_checkpoint.py" \
    task=Hover \
    algo=ppo \
    headless=false \
    seed=0 \
    task.env.num_envs=1 \
    "algo.checkpoint_path=${CHECKPOINT}"
