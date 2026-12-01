#!/usr/bin/env python3
"""Check the pinned OmniDrones Python environment without launching Isaac Sim."""

from __future__ import annotations

import importlib.metadata
import sys
from pathlib import Path


EXPECTED = {
    "torch": "2.2.2+cu118",
    "torchrl": "0.3.1",
    "tensordict": "0.3.2",
    "tensorboard": "2.17.1",
    "isaacsim": "4.1.0.0",
    "isaacsim-extscache-kit": "4.1.0.0",
    "isaacsim-extscache-kit-sdk": "4.1.0.0",
    "isaacsim-extscache-physics": "4.1.0.0",
    "omni-isaac-lab": "0.20.0",
    "omni-drones": "0.1.1",
    "wandb": "0.16.6",
    "boto3": "1.34.68",
    "botocore": "1.34.68",
    "s3transfer": "0.10.1",
    "setuptools": "70.3.0",
}


def main() -> int:
    problems: list[str] = []
    print(f"python={sys.version.split()[0]}")
    if sys.version_info[:2] != (3, 10):
        problems.append(f"expected Python 3.10, got {sys.version.split()[0]}")

    for distribution, expected in EXPECTED.items():
        try:
            actual = importlib.metadata.version(distribution)
        except importlib.metadata.PackageNotFoundError:
            actual = "missing"
        print(f"{distribution}={actual}")
        if actual != expected:
            problems.append(f"{distribution}: expected {expected}, got {actual}")

    project_root = Path(__file__).resolve().parents[1]
    for relative in (
        "third_party/OmniDrones/setup.py",
        "third_party/IsaacLab-v1.1.0/source/extensions/omni.isaac.lab/setup.py",
    ):
        if not (project_root / relative).is_file():
            problems.append(f"missing source: {relative}")

    isaac_xform_view = (
        Path(sys.prefix)
        / "lib/python3.10/site-packages/isaacsim/exts/omni.isaac.core"
        / "omni/isaac/core/prims/xform_prim_view.py"
    )
    if not isaac_xform_view.is_file():
        problems.append("missing Isaac Sim XFormPrimView")
    elif "self.get_world_poses(usd=usd)" in isaac_xform_view.read_text():
        problems.append("missing documented OmniDrones/Isaac Sim 4.1 compatibility patch")

    if problems:
        print("FAILED")
        for problem in problems:
            print(f"- {problem}")
        return 1

    import torch

    print(f"cuda_available={torch.cuda.is_available()}")
    if torch.cuda.is_available():
        print(f"cuda_device={torch.cuda.get_device_name(0)}")
    print("PASS")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

