#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OMNI_PYTHON="${PROJECT_ROOT}/.venv-omnidrones/bin/python"
OMNIDRONES_ROOT="${PROJECT_ROOT}/third_party/OmniDrones"

OMNI_NUM_ENVS="${OMNI_NUM_ENVS:-512}"
TRAIN_TOTAL_FRAMES="${TRAIN_TOTAL_FRAMES:-5000000}"
TRAIN_SAVE_INTERVAL="${TRAIN_SAVE_INTERVAL:-100}"
WANDB_BASE_URL="${WANDB_BASE_URL:-https://api.wandb.ai}"
WANDB_PROJECT="${WANDB_PROJECT:-rm-drone-rl}"
WANDB_GROUP="${WANDB_GROUP:-omnidrones-hover-baseline}"
WANDB_RUN_NAME="${WANDB_RUN_NAME:-hover-ppo}"

if [[ -z "${WANDB_ENTITY:-}" ]]; then
    echo "Set WANDB_ENTITY to your W&B username or team, for example:" >&2
    echo "  WANDB_ENTITY=my-account bash scripts/train_hover_wandb.sh" >&2
    exit 2
fi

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
export WANDB_BASE_URL

ISAACSIM_ROOT="$(${OMNI_PYTHON} -c 'import isaacsim, os; print(os.environ.get("ISAAC_PATH", os.path.dirname(isaacsim.__file__)))')"
export EXP_PATH="${ISAACSIM_ROOT}/apps"

WANDB_ARGS=(
    "wandb.mode=online"
    "wandb.project=${WANDB_PROJECT}"
    "wandb.group=${WANDB_GROUP}"
    "wandb.run_name=${WANDB_RUN_NAME}"
    "wandb.entity=${WANDB_ENTITY}"
)

echo "W&B project page: https://wandb.ai/${WANDB_ENTITY}/${WANDB_PROJECT}"
echo "Training: OmniDrones Hover / Firefly / PPO / ${OMNI_NUM_ENVS} environments"
echo "Total frames: ${TRAIN_TOTAL_FRAMES}"

cd "${OMNIDRONES_ROOT}/scripts"
exec "${OMNI_PYTHON}" train.py \
    task=Hover \
    algo=ppo \
    headless=true \
    "task.env.num_envs=${OMNI_NUM_ENVS}" \
    "total_frames=${TRAIN_TOTAL_FRAMES}" \
    max_iters=-1 \
    eval_interval=-1 \
    "save_interval=${TRAIN_SAVE_INTERVAL}" \
    "${WANDB_ARGS[@]}"

