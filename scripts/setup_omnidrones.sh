#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OMNI_VENV="${PROJECT_ROOT}/.venv-omnidrones"
OMNI_PYTHON="${OMNI_VENV}/bin/python"
OMNI_UV_CACHE="${PROJECT_ROOT}/.runtime/uv-cache"
OMNI_PIP_CACHE="${PROJECT_ROOT}/.runtime/pip-cache"
OMNIDRONES_ROOT="${PROJECT_ROOT}/third_party/OmniDrones"
ISAACLAB_ROOT="${PROJECT_ROOT}/third_party/IsaacLab-v1.1.0"

if [[ ! -f "${OMNIDRONES_ROOT}/setup.py" ]]; then
    echo "Missing ${OMNIDRONES_ROOT}. Fetch the pinned OmniDrones snapshot first." >&2
    exit 1
fi

if [[ ! -f "${ISAACLAB_ROOT}/source/extensions/omni.isaac.lab/setup.py" ]]; then
    echo "Missing ${ISAACLAB_ROOT}. Fetch the pinned Isaac Lab v1.1.0 snapshot first." >&2
    exit 1
fi

mkdir -p "${OMNI_UV_CACHE}" "${OMNI_PIP_CACHE}"
export UV_CACHE_DIR="${OMNI_UV_CACHE}"
export PIP_CACHE_DIR="${OMNI_PIP_CACHE}"

if [[ ! -x "${OMNI_PYTHON}" ]]; then
    uv venv --python /usr/bin/python3.10 "${OMNI_VENV}"
fi

echo "Installing CUDA 11.8 PyTorch into ${OMNI_VENV}"
uv pip install --python "${OMNI_PYTHON}" \
    --index-url https://download.pytorch.org/whl/cu118 \
    "torch==2.2.2+cu118" "torchvision==0.17.2+cu118"

echo "Installing Isaac Sim 4.1.0.0"
# Isaac Sim is split across many NVIDIA wheels. pip's persistent HTTP/wheel
# cache and retry controls are more tolerant of long, unstable downloads than
# an all-or-nothing uv transaction for this particular package set.
uv pip install --python "${OMNI_PYTHON}" "pip==25.3"
"${OMNI_PYTHON}" -m pip install \
    --retries 20 \
    --timeout 300 \
    --extra-index-url https://pypi.nvidia.com \
    "isaacsim==4.1.0.0" \
    "isaacsim-extscache-kit==4.1.0.0" \
    "isaacsim-extscache-kit-sdk==4.1.0.0" \
    "isaacsim-extscache-physics==4.1.0.0"

# OmniDrones documents this Isaac Sim 4.1 compatibility fix in
# docs/source/troubleshooting.md. Its custom ArticulationView does not accept
# the upstream XFormPrimView constructor's usd keyword.
ISAAC_XFORM_VIEW="${OMNI_VENV}/lib/python3.10/site-packages/isaacsim/exts/omni.isaac.core/omni/isaac/core/prims/xform_prim_view.py"
if grep -q 'self.get_world_poses(usd=usd)' "${ISAAC_XFORM_VIEW}"; then
    sed -i 's/self\.get_world_poses(usd=usd)/self.get_world_poses()/' "${ISAAC_XFORM_VIEW}"
fi
if ! grep -q 'default_positions, default_orientations = self.get_world_poses()' "${ISAAC_XFORM_VIEW}"; then
    echo "Isaac Sim 4.1 XFormPrimView compatibility patch was not applied." >&2
    exit 3
fi

echo "Installing the pinned learning stack"
uv pip install --python "${OMNI_PYTHON}" \
    --index-strategy unsafe-best-match \
    --extra-index-url https://download.pytorch.org/whl/cu118 \
    --requirements "${PROJECT_ROOT}/environments/omnidrones/requirements.txt"

echo "Installing Isaac Lab core and OmniDrones without altering pinned dependencies"
uv pip install --python "${OMNI_PYTHON}" --no-deps --editable \
    "${ISAACLAB_ROOT}/source/extensions/omni.isaac.lab"
uv pip install --python "${OMNI_PYTHON}" --no-deps --editable \
    "${OMNIDRONES_ROOT}"

uv pip check --python "${OMNI_PYTHON}"
"${OMNI_PYTHON}" "${PROJECT_ROOT}/scripts/doctor_omnidrones.py"

echo "OmniDrones environment setup completed."
echo "Run: ${PROJECT_ROOT}/scripts/smoke_omnidrones.sh"

