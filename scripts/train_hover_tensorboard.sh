#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OMNI_PYTHON="${PROJECT_ROOT}/.venv-omnidrones/bin/python"
OMNIDRONES_ROOT="${PROJECT_ROOT}/third_party/OmniDrones"

OMNI_NUM_ENVS="${OMNI_NUM_ENVS:-256}"
TRAIN_TOTAL_FRAMES="${TRAIN_TOTAL_FRAMES:-5000000}"
TRAIN_SAVE_INTERVAL="${TRAIN_SAVE_INTERVAL:-100}"
TENSORBOARD_RUN_NAME="${TENSORBOARD_RUN_NAME:-hover-ppo-$(date +%Y%m%d-%H%M%S)}"
TENSORBOARD_LOG_DIR="${TENSORBOARD_LOG_DIR:-${PROJECT_ROOT}/runs/tensorboard/${TENSORBOARD_RUN_NAME}}"

if [[ ! -x "${OMNI_PYTHON}" ]]; then
    echo "Missing .venv-omnidrones. Run scripts/setup_omnidrones.sh first." >&2
    exit 1
fi

"${OMNI_PYTHON}" "${PROJECT_ROOT}/scripts/doctor_omnidrones.py"

if ! "${OMNI_PYTHON}" -c 'import torch; raise SystemExit(0 if torch.cuda.is_available() else 1)'; then
    echo "CUDA is not visible from .venv-omnidrones; cannot start training." >&2
    exit 2
fi

export OMNI_KIT_ACCEPT_EULA=YES
export PYTHONUNBUFFERED=1
export WANDB_SILENT=true
export TENSORBOARD_LOG_DIR

ISAACSIM_ROOT="$(${OMNI_PYTHON} -c 'import isaacsim, os; print(os.environ.get("ISAAC_PATH", os.path.dirname(isaacsim.__file__)))')"
export EXP_PATH="${ISAACSIM_ROOT}/apps"

echo "TensorBoard log directory: ${TENSORBOARD_LOG_DIR}"
echo "Training: OmniDrones Hover / Firefly hexarotor / PPO / ${OMNI_NUM_ENVS} environments"
echo "Total frames: ${TRAIN_TOTAL_FRAMES}"
echo "Dashboard command: bash scripts/serve_tensorboard.sh"

cd "${OMNIDRONES_ROOT}/scripts"
exec "${OMNI_PYTHON}" "${PROJECT_ROOT}/scripts/train_omnidrones_tensorboard.py" \
    task=Hover \
    algo=ppo \
    headless=true \
    wandb.mode=disabled \
    "task.env.num_envs=${OMNI_NUM_ENVS}" \
    "total_frames=${TRAIN_TOTAL_FRAMES}" \
    max_iters=-1 \
    eval_interval=-1 \
    "save_interval=${TRAIN_SAVE_INTERVAL}"
