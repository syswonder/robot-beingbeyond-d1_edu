#!/usr/bin/env bash
# Shutdown may trigger arm homing and hand opening; see README.
set -euo pipefail
# Shared environment prep (inlined; former config/runtime.sh): deploy root,
# EDU deployment venv, rbnx, repo-local URDF, PATH.
DEPLOY_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -n "${D1_EDU_PYTHON:-}" ]]; then
  PYTHON="$D1_EDU_PYTHON"
elif [[ -x "$DEPLOY_ROOT/.venv/bin/python3" ]]; then
  PYTHON="$DEPLOY_ROOT/.venv/bin/python3"
else
  CONDA_BASE="$(conda info --base 2>/dev/null || true)"
  if [[ -n "$CONDA_BASE" && -x "$CONDA_BASE/envs/d1_edu_env/bin/python3" ]]; then
    PYTHON="$CONDA_BASE/envs/d1_edu_env/bin/python3"
  else
    PYTHON="$HOME/miniconda3/envs/d1_edu_env/bin/python3"
  fi
fi
RBNX="${RBNX_BIN:-$(command -v rbnx 2>/dev/null || echo "$HOME/.cargo/bin/rbnx")}"
if [[ ! -x "$PYTHON" ]]; then
  echo "Python env not found at $PYTHON; run 'bash build.sh' first or set D1_EDU_PYTHON" >&2
  exit 1
fi
[[ -x "$RBNX" ]] || { echo "rbnx binary not found; set RBNX_BIN" >&2; exit 1; }
export D1_EDU_PYTHON="$PYTHON"
export D1_ARM_PYTHON="$PYTHON" D1_HAND_PYTHON="$PYTHON" D1_CAMERA_PYTHON="$PYTHON"
export RBNX_CODEGEN_PYTHON="$PYTHON" RBNX_BIN="$RBNX"
export D1_EDU_URDF="${D1_EDU_URDF_OVERRIDE:-$DEPLOY_ROOT/urdf/robot_right_hand.urdf}"  # repo copy; hash matches the SDK default URDF
export PATH="$(dirname "$PYTHON"):$(dirname "$RBNX"):$PATH"
cd "$DEPLOY_ROOT"
export D1_ARM_DEVICE="${D1_ARM_DEVICE:-/dev/d1-arm-build-placeholder}"
export D1_HAND_CAN="${D1_HAND_CAN:-build_placeholder}"
export D1_CAMERA_DEVICE="${D1_CAMERA_DEVICE:-/dev/d1-camera-build-placeholder}"
exec "$RBNX" shutdown -f "$DEPLOY_ROOT/robonix_manifest.yaml"
