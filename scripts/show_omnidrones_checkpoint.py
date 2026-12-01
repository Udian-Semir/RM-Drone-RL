#!/usr/bin/env python3
"""Show a trained OmniDrones policy live in the Isaac Sim viewport."""

from __future__ import annotations

import signal

import hydra
import torch
from omegaconf import OmegaConf
from torchrl.envs.transforms import Compose, InitTracker, TransformedEnv
from torchrl.envs.utils import ExplorationType, set_exploration_type

from omni_drones import init_simulation_app
from omni_drones.learning import ALGOS
from omni_drones.utils.torchrl.transforms import (
    FromDiscreteAction,
    FromMultiDiscreteAction,
    ravel_composite,
)


def _first_episode_stats(trajs) -> dict[str, float]:
    done = trajs.get(("next", "done")).squeeze(-1)
    first_done = torch.argmax(done.long(), dim=1)
    no_done = ~done.any(dim=1)
    first_done[no_done] = done.shape[1] - 1

    stats = {}
    for key, values in trajs[("next", "stats")].items():
        index = first_done.reshape(first_done.shape + (1,) * (values.ndim - 2))
        value = torch.take_along_dim(values, index.unsqueeze(1), dim=1).reshape(-1)
        stats[key] = value.float().mean().item()
    return stats


@hydra.main(
    version_base=None,
    config_path="../third_party/OmniDrones/scripts",
    config_name="train",
)
def main(cfg) -> None:
    OmegaConf.register_new_resolver("eval", eval)
    OmegaConf.resolve(cfg)
    OmegaConf.set_struct(cfg, False)

    if cfg.algo.get("checkpoint_path") is None:
        raise ValueError("Set algo.checkpoint_path to a trained checkpoint.")
    if cfg.headless:
        raise ValueError("Live display requires headless=false.")

    simulation_app = init_simulation_app(cfg)
    env = None

    def stop(_signum, _frame):
        simulation_app.close()

    signal.signal(signal.SIGINT, stop)
    signal.signal(signal.SIGTERM, stop)

    try:
        from omni_drones.envs.isaac_env import IsaacEnv

        env_class = IsaacEnv.REGISTRY[cfg.task.name]
        base_env = env_class(cfg, headless=False)

        transforms = [InitTracker()]
        if cfg.task.get("ravel_obs", False):
            transforms.append(
                ravel_composite(
                    base_env.observation_spec, ("agents", "observation")
                )
            )
        if cfg.task.get("ravel_obs_central", False):
            transforms.append(
                ravel_composite(
                    base_env.observation_spec,
                    ("agents", "observation_central"),
                )
            )

        action_transform = cfg.task.get("action_transform")
        if action_transform is not None:
            if action_transform.startswith("multidiscrete"):
                transforms.append(
                    FromMultiDiscreteAction(
                        nbins=int(action_transform.split(":")[1])
                    )
                )
            elif action_transform.startswith("discrete"):
                transforms.append(
                    FromDiscreteAction(
                        nbins=int(action_transform.split(":")[1])
                    )
                )
            else:
                raise NotImplementedError(
                    f"Unknown action transform: {action_transform}"
                )

        env = TransformedEnv(base_env, Compose(*transforms)).eval()
        env.set_seed(cfg.seed)
        base_env.enable_render(True)
        base_env.eval()

        policy = ALGOS[cfg.algo.name.lower()](
            cfg.algo,
            env.observation_spec,
            env.action_spec,
            env.reward_spec,
            device=base_env.device,
        )
        policy.eval()

        checkpoint = cfg.algo.checkpoint_path
        print(f"Loaded checkpoint: {checkpoint}")
        print("Deterministic live evaluation is running. Close the Isaac Sim window to stop.")

        episode = 0
        with torch.no_grad(), set_exploration_type(ExplorationType.MODE):
            while simulation_app.is_running():
                trajs = env.rollout(
                    max_steps=base_env.max_episode_length,
                    policy=policy,
                    auto_reset=True,
                    break_when_any_done=False,
                    return_contiguous=False,
                )
                episode += 1
                stats = _first_episode_stats(trajs)
                formatted = ", ".join(
                    f"{key}={value:.4f}" for key, value in stats.items()
                )
                print(f"episode {episode}: {formatted}")
                env.reset()
    finally:
        if env is not None:
            env.close()
        if simulation_app.is_running():
            simulation_app.close()


if __name__ == "__main__":
    main()
