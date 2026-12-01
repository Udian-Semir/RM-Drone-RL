#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OMNI_PYTHON="${PROJECT_ROOT}/.venv-omnidrones/bin/python"
OMNIDRONES_ROOT="${PROJECT_ROOT}/third_party/OmniDrones"
OMNI_NUM_ENVS="${OMNI_NUM_ENVS:-64}"

if [[ ! -x "${OMNI_PYTHON}" ]]; then
    echo "Missing .venv-omnidrones. Run scripts/setup_omnidrones.sh first." >&2
    exit 1
fi

"${OMNI_PYTHON}" "${PROJECT_ROOT}/scripts/doctor_omnidrones.py"

if ! "${OMNI_PYTHON}" -c 'import torch; raise SystemExit(0 if torch.cuda.is_available() else 1)'; then
    echo "CUDA is not visible from .venv-omnidrones; cannot run Isaac GPU smoke test." >&2
    exit 2
fi

export OMNI_KIT_ACCEPT_EULA=YES
export WANDB_SILENT=true
export PYTHONUNBUFFERED=1

ISAACSIM_ROOT="$(${OMNI_PYTHON} -c 'import isaacsim, os; print(os.environ.get("ISAAC_PATH", os.path.dirname(isaacsim.__file__)))')"
export EXP_PATH="${ISAACSIM_ROOT}/apps"

cd "${OMNIDRONES_ROOT}/scripts"
exec "${OMNI_PYTHON}" train.py \
    task=Hover \
    algo=ppo \
    headless=true \
    wandb.mode=disabled \
    "task.env.num_envs=${OMNI_NUM_ENVS}" \
    total_frames=2048 \
    max_iters=1 \
    eval_interval=-1 \
    save_interval=-1

