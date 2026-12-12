# lib/ — BeingBeyond D1 EDU SDK wheel 与环境搭建

本目录存放随本仓分发的厂商 SDK wheel：

| 文件 | 说明 |
|---|---|
| `beingbeyond_d1_edu_sdk-0.2.0-cp310-cp310-linux_aarch64.whl` | BeingBeyond D1 EDU SDK（ARM64 二进制，Python 3.10） |
| `SHA256SUMS` | wheel 的 SHA256 校验值 |

SDK 来源：[BeingBeyond/Beingbeyond_D1_edu_nx](https://github.com/BeingBeyond/Beingbeyond_D1_edu_nx)
（厂商官方仓库，`lib/` 下另有其他 Python 版本的 wheel；本仓只附带 cp310 + aarch64 版）。
校验命令：

```bash
cd lib && sha256sum -c SHA256SUMS
```

## 环境搭建（全新 Jetson，从零开始）

前置系统要求：Ubuntu 22.04（Jetson），aarch64；`rbnx` 在 PATH（或经 `RBNX_BIN` 指定）；
厂商 SDK 仓库已克隆到本机（下文以 `~/Beingbeyond_D1_edu_nx` 为例）。

### 1. 系统包

```bash
sudo apt-get update
sudo apt-get install python3.10-venv libgl1 libglib2.0-0 v4l-utils usbutils
```

### 2. Miniconda 与 conda 环境

```bash
wget https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-aarch64.sh -O ~/miniconda.sh
bash ~/miniconda.sh -b -p $HOME/miniconda3
~/miniconda3/bin/conda init bash
rm ~/miniconda.sh
exec bash                          # 重载 shell

conda create -y -n d1_edu_env python=3.10
conda activate d1_edu_env
```

新版 conda 建 `d1_edu_env` 时若报 `CondaToSNonInteractiveError`，先执行
`conda tos accept --override-channels --channel https://repo.anaconda.com/pkgs/main --channel https://repo.anaconda.com/pkgs/r`
再重试 create（Miniforge 等非 Anaconda 源不需要）。

### 3. 安装依赖与 SDK（顺序不能颠倒）

```bash
# 1) SDK 运行依赖（厂商锁文件）：
pip install -r ~/Beingbeyond_D1_edu_nx/requirements-jetson-py310.lock.txt
# 2) 四个包的依赖（本仓根目录 requirements.txt，补齐 robonix/gRPC/MCP 侧钉版）：
cd <本仓目录>
pip install -r requirements.txt
# 3) SDK wheel 本体：
pip install --no-deps lib/beingbeyond_d1_edu_sdk-0.2.0-cp310-cp310-linux_aarch64.whl
```

### 4. 环境验收

```bash
pip check && python -c 'import beingbeyond_d1_edu_sdk' && echo ENV-OK
```

`pip check` 报 `No broken requirements found`、最后一行打印 `ENV-OK` 即环境就绪。

### 5. 构建验证

```bash
cd <本仓目录> && bash build.sh        # 摘要应为 Failed: 0
```

各包单独构建见对应包仓库的 `scripts/build.sh`；整机启动（`start.sh`）会连接真实硬件，
见上层 README 的安全说明。

## 已知注意事项

- 依赖版本以厂商锁文件 + 本仓 `requirements.txt` 为准，二者已在本部署 Jetson 上联合验证；
  不要单独升级 numpy（SDK 要求 `<2.0`）或 opencv-python（SDK 要求 `<5`）。
- `beingbeyond_d1_edu_sdk` 与 `robonix_api` 均不是 pip 包：前者用本目录 wheel 安装，
  后者来自 `rbnx path robonix-api`（包脚本经 `RBNX_BIN` 自动处理）。
- YOLO 推理环境（ultralytics/torch）为技能包的个人模型环境，独立存在，
  不在本环境依赖清单内（见技能包 `models/README.md`）。
- 走代理出网的机器先确认代理可用（Miniconda 安装器和 pip 都需要联网下载）。
