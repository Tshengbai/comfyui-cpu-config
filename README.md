# ComfyUI 纯 CPU 环境配置（Windows）

在无独立显卡的 Windows 机器上跑通 ComfyUI v0.49.0 的完整配置记录，包含依赖版本选型、`comfy_kitchen` 兼容补丁、启动脚本与 MCP 接入配置。

## 为什么需要这份配置

官方 ComfyUI 默认面向 CUDA/GPU，且新版依赖与纯 CPU + 旧版 torch 环境存在兼容问题。本仓库记录了实际踩坑后验证可用的组合，可让ComfyUI 在没有 GPU 的 Windows 上稳定运行并支持生图。

## 环境版本（关键，勿随意升级）

| 组件 | 版本 | 说明 |
|------|------|------|
| ComfyUI | v0.49.0 | 主程序 |
| Python | 3.10+ | 虚拟环境 `venv` |
| torch | **2.6.0+cpu** | 自带 MKL，可正常加载；2.15 版缺 MKL 导致 `shm.dll` WinError 126 |
| torchvision | 0.21.0 | 与 torch 2.6.0 匹配 |
| comfy_kitchen | **0.2.19** | 0.2.39/0.2.44 的 `infer_schema` 与 torch 2.6 不兼容 |

安装依赖时建议使用国内镜像 + PyPI 双源回退：

```bat
venv\Scripts\pip install torch==2.6.0+cpu torchvision==0.21.0 -i https://pypi.tuna.tsinghua.edu.cn/simple
```

## 兼容补丁

`patches/comfy_kitchen_compat.patch` 是针对上述版本组合的兼容补丁，解决旧版 `comfy_kitchen` 缺少部分接口导致的启动失败。改动涉及三个文件：

- `comfy/ldm/modules/attention.py`：用 `getattr` + 安全包装器兜底 `int8_attention_is_available` / `sol_attn_is_available`
- `comfy/text_encoders/llama.py`：`try/except` 保护 `comfy_kitchen.int8_decode` 缺失
- `comfy/text_encoders/qwen35.py`：`getattr` 兜底 `int8_decode.is_available`

在 ComfyUI 根目录应用补丁：

```bash
git apply patches/comfy_kitchen_compat.patch
```

> 注意：补丁基于 v0.49.0，升级 ComfyUI 后需重新适配。

## 启动

双击 `start.bat`，或手动执行：

```bat
cd /d E:\ComfyUI
call venv\Scripts\activate.bat
python -s main.py --port 8188 --cpu
```

`--cpu` 参数强制 CPU 模式，避免程序默认寻找 CUDA。启动后访问 http://127.0.0.1:8188 。

> `start.bat` 里的路径按实际安装目录修改。

## MCP 接入（ComfyUI MCP）

在 MCP 配置（如 WorkBuddy 的 `~/.workbuddy/mcp.json`）中加入：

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

配置生效的前提是 ComfyUI 服务已启动（8188 端口可访问）——这是最容易踩的坑：MCP 报连不上，通常不是配置问题，而是 ComfyUI 没启动。

## 生图模型

将 SDXL 主模型 `sd_xl_base_1.0.safetensors`（约 6.5G）放到 `models/checkpoints/` 即可生图。模型文件体积大，未纳入本仓库。

## 目录结构

```
comfyui-cpu-config/
├── README.md                          # 本文档
├── start.bat                          # CPU 模式启动脚本
├── mcp-config.json                    # MCP 接入配置示例
└── patches/
    └── comfy_kitchen_compat.patch     # 兼容补丁
```
<!-- autopush test 112014 -->
