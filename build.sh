#!/usr/bin/env bash
# Build/codegen only; does not start providers or hardware.
# Environment creation and dependency installation are documented in the README;
# this script only locates the env and runs rbnx build.
set -euo pipefail
DEPLOY_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PYTHON="${D1_EDU_PYTHON:-$HOME/miniconda3/envs/d1_edu_env/bin/python3}"
if [[ ! -x "$PYTHON" ]]; then
  echo "[robot-beingbeyond-d1_edu] Python env not found at $PYTHON" >&2
  echo "  Run the environment setup first (conda env d1_edu_env + deps + SDK wheel):" >&2
  echo "    follow the README section 'Environment setup / 环境搭建'" >&2
  echo "  Or point D1_EDU_PYTHON at an existing Python 3.10 env with requirements installed." >&2
  exit 1
fi
RBNX="${RBNX_BIN:-$HOME/.cargo/bin/rbnx}"
[[ -x "$RBNX" ]] || { echo "rbnx binary not found; set RBNX_BIN" >&2; exit 1; }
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
