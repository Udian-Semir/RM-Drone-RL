# OmniDrones Hover PPO baseline

This is the first executable baseline used to verify the complete training
stack. It is not the PerchRL task and it is not yet the RoboMaster contact task.

## What is trained

- simulator: Isaac Sim 4.1 / PhysX;
- environment framework: OmniDrones 0.1.1;
- algorithm: PPO;
- vehicle: the stock OmniDrones Firefly hexarotor;
- objective: recover from randomized initial poses and hover at world position
  `(0, 0, 2)` while maintaining a randomized reference heading;
- action: six normalized individual rotor throttle commands from the policy;
- control rate: the upstream Hover configuration uses a `0.016 s` physics step;
- episode length: at most 500 steps.

This baseline intentionally uses the upstream action space. PerchRL later
replaces it with mass-normalized collective thrust and body rates (CTBR).

The stock Firefly model and its six-motor policy are only a software-stack
baseline. The project aircraft is a four-motor vehicle, so its dynamics,
actuator layout, and CTBR interface must be introduced in the custom task
before the policy can be considered for deployment.

## Initial-state randomization

For every reset, the drone starts with:

- horizontal position uniformly sampled from `[-2.5, 2.5] m` on both axes;
- altitude uniformly sampled from `[1.0, 2.5] m`;
- roll and pitch sampled from approximately `[-36 deg, 36 deg]`;
- yaw sampled over the full circle;
- zero initial linear and angular velocity.

## Actor observation

The state-based observation contains:

- position relative to the hover target;
- attitude quaternion;
- linear and angular velocity;
- current heading and body-up vectors;
- current rotor throttle;
- error relative to the desired heading;
- four-dimensional episode-time encoding.

No camera, VIO, ROS, EKF2, or PX4 runs in this baseline.

## Reward and termination

The reward combines target pose accuracy, uprightness, low yaw spin, control
effort, and optional action smoothness. An episode terminates when the vehicle
falls below `0.2 m`, its pose/heading error exceeds the upstream threshold, a
NaN occurs, or the 500-step limit is reached.

## Local TensorBoard curves

TensorBoard is the default local curve viewer. It does not require an account
and stores every run below `runs/tensorboard/`.

Start the dashboard in one terminal:

```bash
bash scripts/serve_tensorboard.sh
```

Open `http://127.0.0.1:6006`, then start training in another terminal:

```bash
bash scripts/train_hover_tensorboard.sh
```

For a short curve-producing run:

```bash
TRAIN_TOTAL_FRAMES=500000 \
OMNI_NUM_ENVS=256 \
bash scripts/train_hover_tensorboard.sh
```

Useful panels are:

- `train/stats.return`: episode return;
- `train/stats.pos_error`: position error;
- `train/stats.heading_alignment`: heading alignment;
- `train/stats.uprightness`: uprightness;
- `train/stats.episode_len`: survival/episode length;
- `policy_loss`, `value_loss`, `entropy`: PPO optimization diagnostics;
- `rollout_fps`: simulation and collection throughput.

## Optional W&B curves

The online runner logs to the W&B project `rm-drone-rl`. Useful panels are:

- `train/stats.return`: episode return;
- `train/stats.pos_error`: position error;
- `train/stats.heading_alignment`: heading alignment;
- `train/stats.uprightness`: uprightness;
- `train/stats.episode_len`: survival/episode length;
- `policy_loss`, `value_loss`, `entropy`: PPO optimization diagnostics;
- `rollout_fps`: simulation and collection throughput.

Log in once without placing an API key in the repository:

```bash
WANDB_BASE_URL=https://api.wandb.ai .venv-omnidrones/bin/wandb login
```

Then run:

```bash
WANDB_ENTITY=<your-wandb-entity> bash scripts/train_hover_wandb.sh
```

The command prints the exact run URL. The project page is:

```text
https://wandb.ai/<your-wandb-entity>/rm-drone-rl
```

For a short curve-producing run:

```bash
WANDB_ENTITY=<your-wandb-entity> \
TRAIN_TOTAL_FRAMES=500000 \
OMNI_NUM_ENVS=256 \
bash scripts/train_hover_wandb.sh
```

## Validation status

On 2026-12-01, `scripts/smoke_omnidrones.sh` completed one PPO update with 64
parallel environments on an RTX 3070 Ti and exited with status 0. The smoke run
used 2,048 frames and saved its final checkpoint to
`/tmp/checkpoint_final.pt`. W&B was disabled for this local validation run.

