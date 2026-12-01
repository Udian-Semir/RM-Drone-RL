# Simulation environments

This directory is the project-owned entry point for simulation environments.
Large Isaac Sim installations and generated caches are not committed. Put new
project-local runtimes under `../.runtime/` and Python environments under
`../.venv-*`; both locations are ignored by Git.

## Training environment

The PerchRL reproduction uses this stack:

1. Isaac Sim / PhysX for rigid-body and contact simulation.
2. Isaac Lab and OmniDrones for tensorized multirotor dynamics and parallel
   environments.
3. PPO for policy optimization.
4. Ground-truth simulator state for state-based pre-training.

It runs headless without cameras, ROS, VIO, or PX4. The exact OmniDrones commit
and its compatible Isaac Sim version must be pinned before installation. The
upstream OmniDrones main branch targets Isaac Sim 4.1, while the existing local
validation simulation uses Isaac Sim 5.1; these environments must not share a
Python environment until the compatibility port is complete.

Expected project-local locations:

```text
.runtime/isaac-sim-<version>/
.venv-omnidrones/
third_party/OmniDrones/
third_party/IsaacLab/
```

The currently selected reproduction stack is recorded in
`omnidrones/stack.toml`. Its source snapshots are present locally at the pinned
commits. Create and verify the isolated environment with:

```bash
bash scripts/setup_omnidrones.sh
bash scripts/smoke_omnidrones.sh
```

The smoke test runs 64 headless Hover environments and one PPO update with
Weights & Biases disabled. Set `OMNI_NUM_ENVS` to override the environment count.

## Validation environment

The existing Pegasus simulation remains the reference for cameras, VIO/EKF2,
PX4 SITL, ROS 2, and end-to-end CTBR validation. Its current working copy is
outside this repository and contains uncommitted work, so it must not be moved
or overwritten. Once its changes are committed, the reusable launcher, scene
configuration, and assets can be imported here without carrying generated data
or simulator caches.

## Shared contract

Training and validation must share a small, explicit interface rather than the
same simulator application:

- observation: vehicle state plus target-relative state;
- action: mass-normalized collective thrust and body rates (CTBR);
- target: pose, surface normal, optional velocity, and timestamp;
- result: contact state, terminal alignment errors, and success/failure reason.

See `../docs/SIMULATION_ARCHITECTURE.md` for the rationale and migration plan.

