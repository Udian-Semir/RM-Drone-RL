# RM-Drone-RL

Reinforcement-learning control and end-to-end validation for the RoboMaster
micro-drone project. This repository is the single project entry point for the
training task, simulator integration, configuration, assets, and evaluation.

## Architecture

- **Training target:** Isaac Sim/PhysX + Isaac Lab/OmniDrones + PPO, running
  headless from simulator ground truth. The custom PerchRL task will produce
  CTBR commands; the first upstream Hover baseline uses six direct Firefly
  rotor commands.
- **Validation:** Isaac Sim/Pegasus + cameras/VIO/EKF2 + PX4, consuming the same
  observation and CTBR interface.

OmniDrones is built on Isaac Sim; it is not a replacement for Isaac. The
training and validation stacks use different application layers and are kept in
isolated environments because their current Isaac/API versions differ.

Read [the simulation architecture](docs/SIMULATION_ARCHITECTURE.md) before
adding simulator code or dependencies. Environment ownership and expected
project-local paths are documented in [environments/README.md](environments/README.md).

The first runnable training target is the stock OmniDrones Hover/PPO sanity
check. Its observations, actions, rewards, termination rules, and local
TensorBoard curves are documented in
[docs/HOVER_BASELINE.md](docs/HOVER_BASELINE.md).

## Repository layout

```text
docs/           Architecture and experiment documentation
environments/   Training/validation environment entry points and manifests
third_party/    Pinned dependency checkouts (ignored until revisions are fixed)
.runtime/       Project-local simulator runtimes and caches (ignored)
.venv-*/        Project-local Python environments (ignored)
runs/           Training logs (ignored)
checkpoints/    Policy checkpoints (ignored)
```

The existing Pegasus and OmniNxt working trees are currently left in place
because they contain uncommitted work. Reusable code will be migrated only after
those changes are preserved, avoiding accidental loss or duplication of large
runtime data.
