# Third-party source

Keep project-specific third-party checkouts here after their exact revisions are
selected. Do not copy an installed simulator, dependency cache, or another dirty
working tree into this directory.

Pinned local source snapshots:

- `OmniDrones`: commit `9ce7c2028b71be64d7e748c31f685cd3b54afe27`.
- `IsaacLab-v1.1.0`: commit `454905bf08c374b6162e6c4c64a320aa6261fbe6`.
- `PegasusSimulator`: end-to-end PX4 and sensor validation, if it is not kept as
  an external installation.

The exact revisions and downloaded archive hashes are recorded in
`../environments/omnidrones/stack.toml`. These directories are intentionally
ignored by the parent repository because they are third-party source trees. A
future bootstrap command may recreate them from the recorded revisions.

