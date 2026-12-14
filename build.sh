#!/usr/bin/env bash
# Auto-prepare the Python 3.10 env (venv or existing conda env), install deps
# and the shipped BeingBeyond SDK wheel, then run rbnx build (no hardware access).
set -euo pipefail
DEPLOY_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

find_conda() {
  if command -v conda >/dev/null 2>&1; then
    command -v conda
  elif [[ -x "$HOME/miniconda3/bin/conda" ]]; then
    echo "$HOME/miniconda3/bin/conda"
  fi
}

resolve_or_create_python() {
  if [[ -n "${D1_EDU_PYTHON:-}" ]]; then
    [[ -x "$D1_EDU_PYTHON" ]] || {
      echo "[robot-beingbeyond-d1_edu] D1_EDU_PYTHON is not executable: $D1_EDU_PYTHON" >&2
      exit 1
    }
    echo "$D1_EDU_PYTHON"
    return
  fi
  if [[ -x "$DEPLOY_ROOT/.venv/bin/python3" ]]; then
    echo "$DEPLOY_ROOT/.venv/bin/python3"
    return
  fi

  local conda_bin="" conda_base=""
  conda_bin="$(find_conda || true)"
  if [[ -n "$conda_bin" ]]; then
    conda_base="$("$conda_bin" info --base 2>/dev/null || true)"
    if [[ -n "$conda_base" && -x "$conda_base/envs/d1_edu_env/bin/python3" ]]; then
      echo "$conda_base/envs/d1_edu_env/bin/python3"
      return
    fi
  fi
  if [[ -x "$HOME/miniconda3/envs/d1_edu_env/bin/python3" ]]; then
    echo "$HOME/miniconda3/envs/d1_edu_env/bin/python3"
    return
  fi

  local py310=""
  if command -v python3.10 >/dev/null 2>&1; then
    py310="$(command -v python3.10)"
  elif command -v python3 >/dev/null 2>&1 \
       && [[ "$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')" == "3.10" ]]; then
    py310="$(command -v python3)"
  fi

  if [[ -n "$py310" ]]; then
    echo "[robot-beingbeyond-d1_edu] Creating Python 3.10 venv at $DEPLOY_ROOT/.venv" >&2
    if ! "$py310" -m venv "$DEPLOY_ROOT/.venv" >&2; then
      rm -rf "$DEPLOY_ROOT/.venv"
      echo "[robot-beingbeyond-d1_edu] Failed to create venv (on Ubuntu 22.04 install python3.10-venv)." >&2
      exit 1
    fi
    echo "$DEPLOY_ROOT/.venv/bin/python3"
    return
  fi

  if [[ -n "$conda_bin" && -n "$conda_base" ]]; then
    echo "[robot-beingbeyond-d1_edu] Creating conda env d1_edu_env (python=3.10)" >&2
    "$conda_bin" create -y -n d1_edu_env python=3.10 >&2
    echo "$conda_base/envs/d1_edu_env/bin/python3"
    return
  fi

  echo "[robot-beingbeyond-d1_edu] Python 3.10 not found." >&2
  echo "  Install python3.10 + python3.10-venv (Ubuntu 22.04) or Miniconda, or set D1_EDU_PYTHON." >&2
  exit 1
}

PYTHON="$(resolve_or_create_python)"

deps_ready() {
  "$PYTHON" -c 'import beingbeyond_d1_edu_sdk, can, cv2, fastmcp, grpc, grpc_tools, mcp, numpy, scipy, serial, yaml' >/dev/null 2>&1
}

SDK_LOCK="${D1_SDK_LOCK_FILE:-$DEPLOY_ROOT/lib/requirements-jetson-py310.lock.txt}"
SDK_WHEEL="$DEPLOY_ROOT/lib/beingbeyond_d1_edu_sdk-0.2.0-cp310-cp310-linux_aarch64.whl"

if [[ "${D1_EDU_FORCE_PIP:-0}" == "1" || "${RBNX_BUILD_CLEAN:-0}" == "1" ]] || ! deps_ready; then
  PY_VER="$("$PYTHON" -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')"
  ARCH="$(uname -m)"
  if [[ "$PY_VER" != "3.10" || "$ARCH" != "aarch64" ]]; then
    echo "[robot-beingbeyond-d1_edu] Shipped BeingBeyond SDK wheel requires Python 3.10 on aarch64 (got Python $PY_VER on $ARCH)." >&2
    echo "  See lib/README.md for vendor SDK provenance (BeingBeyond/Beingbeyond_D1_edu_nx)." >&2
    exit 1
  fi
  [[ -f "$SDK_LOCK" ]] || { echo "[robot-beingbeyond-d1_edu] Missing SDK lock file: $SDK_LOCK" >&2; exit 1; }
  [[ -f "$SDK_WHEEL" ]] || { echo "[robot-beingbeyond-d1_edu] Missing SDK wheel: $SDK_WHEEL" >&2; exit 1; }
  (cd "$DEPLOY_ROOT/lib" && sha256sum -c SHA256SUMS >/dev/null) || {
    echo "[robot-beingbeyond-d1_edu] SDK wheel SHA256 check failed (see lib/SHA256SUMS)" >&2
    exit 1
  }
  echo "[robot-beingbeyond-d1_edu] Installing dependencies and BeingBeyond SDK into $PYTHON"
  "$PYTHON" -m pip install -r "$SDK_LOCK"
  "$PYTHON" -m pip install -r "$DEPLOY_ROOT/requirements.txt"
  "$PYTHON" -m pip install --no-deps --force-reinstall "$SDK_WHEEL"
  deps_ready || { echo "[robot-beingbeyond-d1_edu] Dependency verification failed after install" >&2; exit 1; }
else
  echo "[robot-beingbeyond-d1_edu] Python deps already installed in $PYTHON (set D1_EDU_FORCE_PIP=1 to reinstall)"
fi

RBNX="${RBNX_BIN:-$(command -v rbnx 2>/dev/null || echo "$HOME/.cargo/bin/rbnx")}"
[[ -x "$RBNX" ]] || { echo "rbnx binary not found; install rbnx or set RBNX_BIN" >&2; exit 1; }
export D1_EDU_PYTHON="$PYTHON"
export D1_ARM_PYTHON="$PYTHON" D1_HAND_PYTHON="$PYTHON" D1_CAMERA_PYTHON="$PYTHON"
export RBNX_CODEGEN_PYTHON="$PYTHON" RBNX_BIN="$RBNX"
export D1_EDU_URDF="${D1_EDU_URDF_OVERRIDE:-$DEPLOY_ROOT/urdf/robot_right_hand.urdf}"  # repo copy; hash matches the SDK default URDF
export PATH="$(dirname "$PYTHON"):$(dirname "$RBNX"):$PATH"
cd "$DEPLOY_ROOT"
[[ -f "$D1_EDU_URDF" ]] || { echo "Missing $D1_EDU_URDF; restore urdf/robot_right_hand.urdf in this repo" >&2; exit 1; }
# Manifest expansion needs values even though build does not access devices.
export D1_ARM_DEVICE="${D1_ARM_DEVICE:-/dev/d1-arm-build-placeholder}"
export D1_HAND_CAN="${D1_HAND_CAN:-build_placeholder}"
export D1_CAMERA_DEVICE="${D1_CAMERA_DEVICE:-/dev/d1-camera-build-placeholder}"
exec "$RBNX" build -f "$DEPLOY_ROOT/robonix_manifest.yaml" --no-update-check
