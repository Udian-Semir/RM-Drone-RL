#!/usr/bin/env python3
"""Run the upstream OmniDrones trainer while mirroring scalars to TensorBoard."""

from __future__ import annotations

import atexit
import numbers
import os
import runpy
from pathlib import Path
from typing import Any

import numpy as np
import torch
from torch.utils.tensorboard import SummaryWriter


def as_scalar(value: Any) -> float | None:
    if isinstance(value, numbers.Real):
        return float(value)
    if isinstance(value, np.generic):
        return float(value)
    if isinstance(value, torch.Tensor) and value.numel() == 1:
        return float(value.detach().cpu().item())
    return None


class TensorBoardRun:
    """Proxy a disabled W&B run and mirror its numeric logs to TensorBoard."""

    def __init__(self, wrapped_run: Any, log_dir: Path) -> None:
        self._wrapped_run = wrapped_run
        self._log_dir = log_dir.resolve()
        self._log_dir.mkdir(parents=True, exist_ok=True)
        self._writer = SummaryWriter(log_dir=str(self._log_dir))
        self._fallback_step = 0
        self._closed = False
        atexit.register(self.close)

    @property
    def dir(self) -> str:
        return str(self._log_dir)

    @property
    def name(self) -> str:
        return getattr(self._wrapped_run, "name", self._log_dir.name)

    def log(self, values: dict[str, Any], *args: Any, **kwargs: Any) -> Any:
        result = self._wrapped_run.log(values, *args, **kwargs)
        frame_step = as_scalar(values.get("env_frames"))
        if frame_step is None:
            self._fallback_step += 1
            step = self._fallback_step
        else:
            step = int(frame_step)
            self._fallback_step = max(self._fallback_step, step)

        for key, value in values.items():
            scalar = as_scalar(value)
            if scalar is not None:
                self._writer.add_scalar(key, scalar, step)
        self._writer.flush()
        return result

    def log_artifact(self, *args: Any, **kwargs: Any) -> Any:
        return self._wrapped_run.log_artifact(*args, **kwargs)

    def close(self) -> None:
        if not self._closed:
            self._writer.flush()
            self._writer.close()
            self._closed = True

    def __getattr__(self, name: str) -> Any:
        return getattr(self._wrapped_run, name)


def main() -> None:
    project_root = Path(__file__).resolve().parents[1]
    upstream_train = project_root / "third_party/OmniDrones/scripts/train.py"
    log_dir = Path(
        os.environ.get(
            "TENSORBOARD_LOG_DIR",
            project_root / "runs/tensorboard/omnidrones",
        )
    )

    if not upstream_train.is_file():
        raise FileNotFoundError(f"Missing upstream trainer: {upstream_train}")

    import omni_drones.utils.wandb as wandb_utils

    original_init_wandb = wandb_utils.init_wandb

    def init_wandb_with_tensorboard(cfg: Any) -> TensorBoardRun:
        return TensorBoardRun(original_init_wandb(cfg), log_dir)

    wandb_utils.init_wandb = init_wandb_with_tensorboard
    runpy.run_path(str(upstream_train), run_name="__main__")


if __name__ == "__main__":
    main()
