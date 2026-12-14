# robot-beingbeyond-d1_edu

*[中文版](./README_CN.md)*

`robonix.robot.beingbeyond.d1_edu` — Robonix whole-robot deployment for the
BeingBeyond D1 EDU desktop robot: fixed-base 2-DOF head + 6-DOF arm (sharing one
serial link) + six-axis dexterous hand + left-eye USB stereo camera.

The centrepiece is the **cube grasp-and-place skill** (`cube_grasp`, six MCP
tools), driven by `rbnx chat` through pilot. **No
ROS 2** — every primitive talks to the vendor SDK directly and serves its
capabilities over gRPC.

<img src="./assets/robot.jpg" alt="BeingBeyond D1 EDU desktop robot" width="560">

## Capabilities

| MCP tool | What it does |
|---|---|
| `grasp_cube` | one call: detect → pick → put back → retreat. **Chat default entry** |
| `pick_cube` / `place_cube` | pick up and hold / put back and retreat (place is optional; a later pick supersedes an unplaced session) |
| `detect` | read-only: base-frame positions and orientations of the cubes |
| `verify` | re-check whether a cube is present at a position |
| `show_cubes` | turn the head to the calibration view and open a live view window |

Device access is gated by `D1_GRASP_LIVE=1` (disabled by default);
automatic actions need no terminal, the staged flow needs an interactive one.
Call semantics, parameters and failure data are in the skill's `CAPABILITY.md`.

## Platform and hardware inventory

**Compute platform**: Jetson (aarch64), native (not containerised). **No ROS 2** —
primitives talk to the EDU SDK / DexHand SDK directly over gRPC. Python 3.10
(`.venv` created automatically by `build.sh`, or an existing conda env `d1_edu_env` /
`D1_EDU_PYTHON`; see "Environment setup" below). Verified against
Robonix `rbnx 1.1.0` (commit `e66e4abe…`, built 2026-11-28).

**Hardware and connections**:

| Device | Connection |
|---|---|
| Head + arm (2 + 6 DOF) | serial `/dev/ttyUSB0` @ 1000000 (**head and arm share this one port**; prefer `/dev/serial/by-id/...`) |
| Dexterous hand | PCAN-USB (0c72:000c) `can1` @ 1000000 (`start.sh` detects it read-only; a DOWN link is brought up by the hand primitive at init) |
| Camera | USB stereo (SunplusIT SPCA2100), left eye 640×480@30 |

**Frames**: one whole-robot URDF (`urdf/robot_right_hand.urdf`, byte-identical to
the EDU SDK default model), root link `link0`, with the head chain, arm chain,
hand and camera frames all inside it. Fixed-base deployment with no ROS 2, so
there is **no TF publisher** — the pixel→base transform is done by the hand-eye
homography inside the skill, and the calibration file is the single source of
truth for that chain.

**Safety boundaries**:

- **There is no software e-stop.** Only hardware power-off / a physical e-stop.
  Verify the hardware e-stop independently halts the arm and hand before any motion.
- The arm's `move_pose` dispatches only when IK converges with position error
  ≤ `ik_pos_tol` (default 0.01 m) and orientation error ≤ `ik_rot_tol`; otherwise
  it errors without moving. A sent command is not an arrived position; closing
  the hand or tactile contact is not a grasp.
- Bus permissions: serial needs `dialout` membership or a udev rule; passwordless
  sudo rules for the hand CAN are described in the hand primitive's README.
- Watchdog: every provider stops hardware output on input timeout, process exit,
  or `CMD_SHUTDOWN`.
- No collision planner or table-contact detection; the skill does no collision
  checking — an operator must be present during motion.

## Deployment composition

| Kind | Instance | Package | Source |
|---|---|---|---|
| primitive | `d1_arm` | `robonix.primitive.beingbeyond.d1_edu.arm` | sibling `primitive-beingbeyond-d1_edu-arm-rbnx` |
| primitive | `d1_hand` | `robonix.primitive.beingbeyond.d1_edu.hand` | sibling `primitive-beingbeyond-d1_edu-hand-rbnx` |
| primitive | `d1_camera` | `robonix.primitive.beingbeyond.d1_edu.camera` | sibling `primitive-beingbeyond-d1_edu-camera-rbnx` |
| skill | `cube_grasp` | `robonix.skill.beingbeyond.d1_edu.cube_grasp-rbnx` | sibling `skill-cube_grasp-rbnx` |

This repo does **assembly and robot-specific config only**: manifest, soma/urdf,
offline calibration tools. Each package's capability table, config fields
(`config.spec`) and safety notes live in its own README. The skill ships no
YOLO weights or other private assets; at runtime they are pointed to by config
(see the skill's `models/README.md`).

## Layout

```
robot-beingbeyond-d1_edu/
├── robonix_manifest.yaml   # deployment manifest: system components + 3 primitives + 1 skill
├── soma.yaml               # D1 EDU body model (urdf.path → ./urdf/)
├── .env.example            # device paths + VLM endpoint template (copy to .env)
├── assets/robot.jpg        # catalog preview image
├── build.sh / start.sh / stop.sh   # convenience entries (build.sh auto-creates env and installs deps + SDK)
├── requirements.txt        # union of the four packages' dependencies (pinned)
├── lib/                    # shipped BeingBeyond SDK wheel + vendor lock file + SHA256SUMS + setup guide (lib/README.md)
├── urdf/
│   ├── robot_right_hand.urdf   # whole-robot URDF (soma / IK), root link = link0
│   └── meshes/                 # STLs referenced by the URDF (incl. right_hand/)
└── tools/
    └── arm_calibration/    # hand-eye calibration toolchain (collect/fit/validate; moves the arm, on-site authorization required)
```

## Environment setup (fresh Jetson, from scratch)

System requirements: Ubuntu 22.04 (Jetson), aarch64, Python 3.10, and
`rbnx` (on PATH or via `RBNX_BIN`). Install system packages once (with sudo):

```bash
sudo apt-get update
sudo apt-get install python3.10-venv libgl1 libglib2.0-0 v4l-utils usbutils
```

Then run `bash build.sh` directly — it automatically:

1. creates `./.venv` with Python 3.10 (or reuses an existing `./.venv`,
   `$HOME/miniconda3/envs/d1_edu_env`, or `$D1_EDU_PYTHON`; falls back to
   `conda create -n d1_edu_env python=3.10` if `python3.10` is not on PATH),
2. verifies the shipped SDK wheel against `lib/SHA256SUMS`,
3. installs `lib/requirements-jetson-py310.lock.txt`, `requirements.txt`, and
   `lib/beingbeyond_d1_edu_sdk-0.2.0-cp310-cp310-linux_aarch64.whl` in order
   (skipped on later runs when already installed; set `D1_EDU_FORCE_PIP=1` to
   reinstall),
4. runs `rbnx build -f robonix_manifest.yaml` across all four packages.

SDK provenance: the BeingBeyond D1 EDU SDK and its Jetson Python 3.10 lock file
come from the vendor repo
[BeingBeyond/Beingbeyond_D1_edu_nx](https://github.com/BeingBeyond/Beingbeyond_D1_edu_nx)
(ARM64 binary wheels; per-Python variants — this repo ships the cp310 aarch64
wheel and `requirements-jetson-py310.lock.txt` in `lib/`, SHA256 in
`lib/SHA256SUMS`). Manual / conda-based setup steps and caveats are in
`lib/README.md`. The arm and hand primitives need this SDK at runtime; the
camera primitive does not.

## Build and run

Prerequisites: `rbnx` on PATH (or via `RBNX_BIN`), the three devices ready with
bus permissions configured.

```bash
cp .env.example .env && $EDITOR .env    # device paths + VLM_BASE_URL / VLM_API_KEY / VLM_MODEL
bash build.sh                           # auto env + pip/SDK install + rbnx build -f (placeholder devices, no hardware)
bash start.sh                           # verify devices → rbnx boot (starts real primitives; activation may move)
```

Acceptance in another terminal:

```bash
rbnx caps -v                            # 3 primitives ACTIVE; the skill INACTIVE (expected)
rbnx logs -d ./rbnx-boot/logs -l warn
rbnx chat                               # e.g. "grasp the red cube"
bash stop.sh                            # may home the arm and open the hand; not an e-stop
```

**Do not start with motion on first bring-up**: copy the manifest into a no-motion
variant (remove the moving primitive entries) and verify only read-only
capabilities (camera snapshot, `arm/get_state`, the skill's `detect`) first; add
moving instances back one at a time. Grasp preconditions: exactly one cube on
the table (the current model detects red cubes only), nobody and nothing within
the arm's reach; if the skill returns `unknown`, an operator must check on
site — chat cannot recover by itself.

## Notes

- The skill's calibration/alignment/hand-pose data live in the skill package's
  `models/` (robot-specific, fingerprint-bound); the YOLO OBB weights
  (best.pt, ~113 MB) ship via the skill package's GitHub Release, and the
  skill's `build.sh` downloads them into the package (with a SHA256 check);
  the inference env (ultralytics) stays machine-local (`D1_YOLO_PYTHON`
  selects the interpreter).
- The alignment parameters were calibrated for one table position only; the
  farther the target is from it, the larger the placement error. Re-check with
  `detect`/`verify` before grasping.
- Re-calibrate (`tools/arm_calibration/`) after remounting the head camera or
  changing the table height.
- Robot-specific motion profiles and speeds are tuned in the manifest `config:`;
  field semantics are in each package's `config.spec`.

## License

MulanPSL-2.0
