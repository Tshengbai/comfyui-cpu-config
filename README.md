# ComfyUI 纯 CPU 环境配置（Windows）

![配置仓库自动检查](https://github.com/Tshengbai/comfyui-cpu-config/actions/workflows/validate.yml/badge.svg)

在无独立显卡的 Windows 机器上跑通 ComfyUI v0.49.0 的完整配置记录：依赖版本选型、`comfy_kitchen` 兼容补丁、启动脚本、MCP 接入，以及一路踩坑的成因与解法。

> 目标：让没有 NVIDIA GPU 的 Windows 机器也能稳定启动 ComfyUI 并用 SDXL 生图。

---

## 目录

- [为什么需要这份配置](#为什么需要这份配置)
- [环境版本（关键，勿随意升级）](#环境版本关键勿随意升级)
- [完整安装步骤](#完整安装步骤)
- [兼容补丁](#兼容补丁)
- [启动与验证](#启动与验证)
- [MCP 接入（ComfyUI MCP）](#mcp-接入comfyui-mcp)
- [生图模型](#生图模型)
- [常见问题排查](#常见问题排查)
- [自动同步说明](#自动同步说明)
- [目录结构](#目录结构)

---

## 为什么需要这份配置

官方 ComfyUI 默认面向 CUDA/GPU，且新版依赖与「纯 CPU + 旧版 torch」环境存在多处兼容问题。本仓库记录的是经过实际验证、可稳定运行的组合，避免重复踩以下坑：

- torch 版本装新了反而缺 MKL，`shm.dll` 加载失败
- `comfy_kitchen` 新版接口变了，导致 `infer_schema` 报错、启动中断
- 程序默认找 CUDA，无 GPU 机器启动失败
- MCP 报「连不上」，其实只是 ComfyUI 服务没启动

---

## 环境版本（关键，勿随意升级）

| 组件 | 版本 | 说明 |
|------|------|------|
| ComfyUI | v0.49.0 | 主程序 |
| Python | 3.10+ | 使用虚拟环境 `venv` |
| torch | **2.6.0+cpu** | 自带 MKL，可正常加载；2.15 版缺 MKL 导致 `shm.dll` WinError 126 |
| torchvision | 0.21.0 | 与 torch 2.6.0 匹配 |
| comfy_kitchen | **0.2.19** | 0.2.39 / 0.2.44 的 `infer_schema` 与 torch 2.6 不兼容 |
| ComfyUI-Manager | V3.45 | 可选，用于装插件 |

> 版本是这套环境能跑通的核心。升级其中任何一个都可能破坏兼容性，升级前请先备份。

---

## 完整安装步骤

### 1. 克隆 ComfyUI

```bat
git clone https://github.com/comfyanonymous/ComfyUI.git E:\ComfyUI
cd /d E:\ComfyUI
```

### 2. 创建虚拟环境

```bat
python -m venv venv
call venv\Scripts\activate.bat
```

### 3. 安装依赖（国内镜像 + 双源回退）

```bat
venv\Scripts\pip install torch==2.6.0+cpu torchvision==0.21.0 -i https://pypi.tuna.tsinghua.edu.cn/simple
venv\Scripts\pip install -r requirements.txt -i https://pypi.tuna.tsinghua.edu.cn/simple
```

网速慢或超时时，可加 `--timeout 120 --retries 5`，或切换到其他镜像源。

### 4. 安装 comfy_kitchen 指定版本

```bat
venv\Scripts\pip install comfy_kitchen==0.2.19 -i https://pypi.tuna.tsinghua.edu.cn/simple
```

### 5. 应用兼容补丁

```bash
git apply patches/comfy_kitchen_compat.patch
```

补丁基于 v0.49.0，若克隆的版本不同需重新适配。

### 6. 放入生图模型

将 `sd_xl_base_1.0.safetensors`（约 6.5G）放到 `E:\ComfyUI\models\checkpoints\`。

### 7. （可选）安装 ComfyUI-Manager

下载 GitHub main 分支 ZIP，解压到 `E:\ComfyUI\custom_nodes\ComfyUI-Manager`，再补装依赖：

```bat
venv\Scripts\pip install GitPython PyGithub toml chardet packaging nh3
```

---

## 兼容补丁

`patches/comfy_kitchen_compat.patch` 解决旧版 `comfy_kitchen` 缺少部分接口导致的启动失败，改动涉及三个文件：

| 文件 | 改动 |
|------|------|
| `comfy/ldm/modules/attention.py` | 用 `getattr` + 安全包装器兜底 `int8_attention_is_available` / `sol_attn_is_available` |
| `comfy/text_encoders/llama.py` | `try/except` 保护 `comfy_kitchen.int8_decode` 缺失 |
| `comfy/text_encoders/qwen35.py` | `getattr` 兜底 `int8_decode.is_available` |

补丁用 `git diff` 从实际改动的源码导出，可用 `git apply` 一键应用。

---

## 启动与验证

### 启动

双击 `start.bat`，或手动执行：

```bat
cd /d E:\ComfyUI
call venv\Scripts\activate.bat
python -s main.py --port 8188 --cpu
```

- `--cpu`：强制 CPU 模式，避免程序默认寻找 CUDA
- `-s`：不加载用户 site-packages，减少依赖冲突

### 验证

1. 浏览器打开 http://127.0.0.1:8188 ，看到 ComfyUI 界面即成功
2. 命令行确认端口监听：`netstat -ano | findstr 8188`
3. 加载 SDXL 模型跑一次生图，确认无报错

> `start.bat` 里的 `E:\ComfyUI` 路径按实际安装目录修改。

---

## MCP 接入（ComfyUI MCP）

在 MCP 配置（如 WorkBuddy 的 `~/.workbuddy/mcp.json`）中加入 `mcp-config.json` 的内容：

```json
{
  "mcpServers": {
    "comfyui": {
      "command": "npx",
      "args": [
        "-y",
        "@miller-joe/comfyui-mcp",
        "--stdio",
        "--comfyui-url",
        "http://127.0.0.1:8188"
      ]
    }
  }
}
```

> **最容易踩的坑**：MCP 报「连不上」，通常不是配置问题，而是 ComfyUI 服务没启动。务必先确认 8188 端口可访问，再排查 MCP 配置。

---

## 生图模型

将 SDXL 主模型 `sd_xl_base_1.0.safetensors`（约 6.5G）放到 `models/checkpoints/` 即可生图。

模型文件体积大，**未纳入本仓库**（已通过 `.gitignore` 排除各类模型与依赖目录）。

---

## 常见问题排查

| 现象 | 原因 | 解法 |
|------|------|------|
| `shm.dll` 加载失败 WinError 126 | torch 2.15 缺 MKL | 降到 torch 2.6.0+cpu |
| `infer_schema` 报错启动中断 | comfy_kitchen 版本太新 | 降到 0.2.19 |
| 程序找 CUDA 失败 | 未强制 CPU 模式 | 启动加 `--cpu` |
| MCP 连不上 8188 | ComfyUI 没启动 | 先启动 ComfyUI |
| 插件安装失败 | 缺 GitPython 等依赖 | 装 `GitPython PyGithub toml chardet packaging nh3` |
| pip 下载超时 | 默认源慢 | 用清华源 + `--timeout 120` |

---

## 自动同步说明

本仓库配置了自动推送守护脚本：本地文件改动稳定后会自动 `add → commit → push`，无需手动执行命令。

- 守护脚本：`../auto_push_guard.py`（仓库外，不会提交）
- 日志：`../auto_push_guard.log`
- 注意：守护脚本依赖运行环境保持开启

如需手动推送：

```bash
cd "E:\C盘大文件搬家\WorkBuddy\2026-12-17-11-19-16\comfyui-cpu-config"
git add . && git commit -m "说明改动" && git push
```

---

## 目录结构

```
comfyui-cpu-config/
├── README.md                          # 本文档
├── .gitignore                         # 忽略模型/依赖/日志等
├── start.bat                          # CPU 模式启动脚本
├── mcp-config.json                    # MCP 接入配置示例
└── patches/
    └── comfy_kitchen_compat.patch     # comfy_kitchen 兼容补丁
```
