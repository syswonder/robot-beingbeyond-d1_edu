# lib/ — BeingBeyond D1 EDU SDK wheel and environment setup

This directory ships the vendor SDK wheel with this repo:

| File | What it is |
|---|---|
| `beingbeyond_d1_edu_sdk-0.2.0-cp310-cp310-linux_aarch64.whl` | BeingBeyond D1 EDU SDK (ARM64 binary, Python 3.10) |
| `SHA256SUMS` | SHA256 checksums of the wheel |

SDK provenance: [BeingBeyond/Beingbeyond_D1_edu_nx](https://github.com/BeingBeyond/Beingbeyond_D1_edu_nx)
(the vendor's official repo; its `lib/` carries wheels for other Python
versions — this repo ships the cp310 + aarch64 one). Verify before installing:

```bash
cd lib && sha256sum -c SHA256SUMS
```

## Environment setup (fresh Jetson, from scratch)

Prerequisites: Ubuntu 22.04 (Jetson), aarch64; `rbnx` on PATH (or via
`RBNX_BIN`); the vendor SDK repo cloned locally (assumed at
`~/Beingbeyond_D1_edu_nx` below).

### 1. System packages

```bash
sudo apt-get update
sudo apt-get install python3.10-venv libgl1 libglib2.0-0 v4l-utils usbutils
```

### 2. Miniconda and the conda env

```bash
wget https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-aarch64.sh -O ~/miniconda.sh
bash ~/miniconda.sh -b -p $HOME/miniconda3
~/miniconda3/bin/conda init bash
rm ~/miniconda.sh
exec bash                          # reload the shell

conda create -y -n d1_edu_env python=3.10
conda activate d1_edu_env
```

If `conda create` fails with `CondaToSNonInteractiveError`, accept the default
channels first and retry:
`conda tos accept --override-channels --channel https://repo.anaconda.com/pkgs/main --channel https://repo.anaconda.com/pkgs/r`
(not needed for Miniforge / non-Anaconda channels).

### 3. Install dependencies and the SDK (order matters)

```bash
# 1) SDK runtime deps (vendor lock file):
pip install -r ~/Beingbeyond_D1_edu_nx/requirements-jetson-py310.lock.txt
# 2) the four packages' deps (this repo's requirements.txt, robonix/gRPC/MCP pins):
cd <this repo>
pip install -r requirements.txt
# 3) the SDK wheel itself:
pip install --no-deps lib/beingbeyond_d1_edu_sdk-0.2.0-cp310-cp310-linux_aarch64.whl
```

### 4. Verify the environment

```bash
pip check && python -c 'import beingbeyond_d1_edu_sdk' && echo ENV-OK
```

`pip check` reporting `No broken requirements found` and the final `ENV-OK`
mean the env is ready.

### 5. Build check

```bash
cd <this repo> && bash build.sh        # summary must read Failed: 0
```

Per-package builds live in each package repo's `scripts/build.sh`; booting the
whole robot (`start.sh`) touches real hardware — see the safety notes in the
parent README.

## Known caveats

- Versions are pinned by the vendor lock file + this repo's `requirements.txt`,
  jointly verified on the deployment Jetson. Do not upgrade numpy (the SDK
  requires `<2.0`) or opencv-python (`<5`) on their own.
- Neither `beingbeyond_d1_edu_sdk` nor `robonix_api` is pip-installable: the
  former comes from the wheel in this directory, the latter from
  `rbnx path robonix-api` (package scripts handle this via `RBNX_BIN`).
- The YOLO inference env (ultralytics/torch) is the skill package's personal
  model env, separate by design — see the skill's `models/README.md`.
- On machines that egress through a proxy, verify the proxy works first (the
  Miniconda installer and pip both need network downloads).
