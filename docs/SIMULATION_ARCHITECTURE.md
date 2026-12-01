# Simulation architecture

## Decision

Use Isaac for both stages, but use two different application layers:

```text
RL training
Isaac Sim/PhysX -> Isaac Lab/OmniDrones -> PPO -> CTBR

System validation
Isaac Sim/PhysX -> Pegasus -> camera/VIO/EKF2 -> policy -> CTBR -> PX4
```

OmniDrones and Pegasus are not alternative physics engines. They are different
frameworks built on Isaac for different workloads.

## Why a target position is not the whole environment

The target pose is an observation consumed by the policy. A trainable RL
environment must additionally implement:

- vehicle mass, inertia, thrust, drag, motor response, and body-rate response;
- batched physics stepping and batched episode reset;
- randomized initial vehicle and target states;
- contact geometry and collision material parameters;
- observation history, action scaling, and control decimation;
- reward, termination, timeout, crash, and success logic;
- domain randomization and reproducible random seeds.

Therefore, the existing target USD and its simulator ground-truth pose can be
imported directly, but that does not turn a single-vehicle Pegasus scene into a
parallel OmniDrones training task.

## Existing Isaac simulation versus OmniDrones

| Concern | Existing Pegasus simulation | OmniDrones training |
|---|---|---|
| Primary purpose | PX4, sensors, ROS, and full-system validation | High-throughput RL training |
| Current Isaac generation | Isaac Sim 5.1 | Upstream main targets Isaac Sim 4.1 |
| Vehicle layer | Pegasus Iris and Pegasus backends | `MultirotorBase` tensor batches |
| Execution | One interactive/sensor-rich world loop | Thousands of headless tensorized environments |
| Control path | PX4 SITL or direct rotor commands | Lightweight controller/dynamics inside every environment |
| State | ROS/Pegasus sensor and vehicle state | GPU tensors without ROS serialization |
| Reset | Whole-world/single-vehicle lifecycle | Selective batched reset on GPU |
| Scene | RMUC arena, cameras, visual assets | Minimal collision geometry and target asset |

The underlying rigid-body engine is related, but the Python APIs, vehicle
dynamics implementation, control plumbing, and environment lifecycle differ.
Importing current OmniDrones directly into the Isaac 5.1 Pegasus interpreter is
not expected to work without a compatibility port.

## What should be reused directly

Reuse these pieces in the OmniDrones training task:

- the armor/base collision mesh or a simplified equivalent;
- target pose and surface-normal calculation;
- the agreed world/body coordinate conventions;
- CTBR normalization and command limits;
- measured vehicle mass, inertia, thrust, and motor-response parameters;
- contact success thresholds and evaluation metrics.

Do not put these in the parallel training loop:

- PX4 SITL;
- ROS 2 topics;
- rendered cameras;
- VIO or EKF2;
- the complete high-detail RMUC scene.

## Integration plan

1. Pin a PerchRL-compatible OmniDrones commit and its Isaac/Isaac Lab versions.
2. Reproduce an upstream OmniDrones PPO task in an isolated project-local
   environment.
3. Implement the PerchRL state-based observation, CTBR action, reward, contact,
   and randomized reset using a stock OmniDrones vehicle.
4. Import a simplified target asset and validate target pose/normal conventions.
5. Replace the stock vehicle parameters and geometry with the micro-drone model.
6. Export the actor and run it in the existing Isaac 5.1 Pegasus/PX4 validation
   path through the same observation and CTBR contract.
7. Only after the state-based policy works, add simulated perception frequency,
   noise, latency, and dropout for vision-based fine-tuning.

