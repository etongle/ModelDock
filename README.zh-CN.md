<div align="center">
  <img src="docs/assets/logo.png" alt="ModelDock 模型坞图标" width="88">
  <h1>ModelDock · 模型坞</h1>
  <p>本地模型，一处掌控。</p>
  <p><a href="README.md">English</a> · <a href="docs/USER_GUIDE.zh-CN.md">中文使用说明</a> · <a href="docs/USER_GUIDE.md">English guide</a></p>
</div>

模型坞是一款原生 macOS 大模型管理工具，把运行引擎、模型文件、下载任务和 API 服务集中管理。下载模型后，选择兼容基座、配置输入能力，再通过独立服务或统一网关接入客户端。

**Apple Silicon · macOS 14+ · 英语、简体中文、法语、葡萄牙语**

![模型坞 Splash 主图与历史 token 生成速度对比](website/assets/splash-hero.png)

*首图为界面宣传插图。速度来自 M4 Max 历史单次实测，量化与缓存不同；使用说明中的截图使用示例数据。*

**0.10.5 更新：**Splash 可直接启动用 `splash serve --model-dir` 准备过的本地 GGUF 模型，并带上本地视觉文件和 DFlash2 草稿模型；分片 GGUF 合并显示为一个模型。

**0.10.4 更新：**本地生图方案打开内置 GPT Image Playground，自动带入当前方案的生图服务和可用的本地视觉对话服务，连续对话无需手动填写 API。支持直接打开“编辑输出 / 编辑图片”、涂选真实遮罩、查看实际生成百分比，底部控件自动换行。编辑沿用原图尺寸；有遮罩时，PNG 输出中未选中的像素保持与原图一致。已模糊的旧结果不会自动恢复，全图重绘仍可能改变细节。

**下载与服务：**全局 Hugging Face 令牌保存在 macOS 钥匙串，供搜索、模型检查与续传复用；单次任务令牌优先。模型和下载任务可打开原 Hugging Face 页面。模型检查明确区分新版本、缺失文件和未知来源。本版同时加入每个实例的性能测试、服务启动状态筛选、方案复用兼容服务、Splash 官方模型推荐与共享文件删除保护。

| 新功能 | 使用入口与变化 |
| --- | --- |
| 本地生图 Playground | 解决方案 → 本地生图；自动配对生图与对话服务，直接遮罩编辑、连续对话与进度百分比 |
| 全局 HF 令牌 | 设置 → 下载与导入；钥匙串保存、401 重新授权续传、模型来源页直达 |
| 实例性能测试 | 模型服务；每个实例独立实测与历史，支持启动状态筛选 |
| 方案与模型选择 | 复用兼容服务、Splash 官方模型推荐、共享文件删除保护 |

## 主要功能

- **运行引擎：**检查安装位置和组件版本，安装与更新支持的发行源，启用或隐藏基座，查看卸载与残留清理范围。
- **模型文件：**导入 GGUF、Safetensors 或完整目录，检查文件完整性与适配关系，修复单个文件，保留多个模型版本并为后续启动选择版本。每个模型显示运行与已停止实例数量，点击可跳转到对应引擎的服务实例。
- **下载管理：**支持 Hugging Face 模型 ID、ModelScope、GitHub 仓库/单文件/Release 和模型直链。默认同时下载 2 个模型，可设置 1–8 个；逐任务与逐文件显示进度、速度和预计剩余时间，支持断点续传、暂停文件及优先下载。可直接搜索 Hugging Face，GGUF 文件标注本机能否运行。
- **模型服务：**设置端口、上下文、纯文本或多模态、基座支持的运行选项；管理多个独立实例，查看启动阶段及草稿、视觉等配套组件。启动前预估内存占用；保存参数预设、随 ModelDock 启动、空闲自动停止；内置试聊，可两个服务并排对比。删除模型或服务时一并清理客户端接入登记。
- **实时翻译：**麦克风字幕或音频文件翻译，可选输入/目标语言、模型和译文配音。编辑已有配置保留方案专属网关地址；逐项查看组件就绪状态。
- **客户端接入：**向 pi、OpenCode 的配置登记模型，保留已有设置；支持直连或 OpenAI 兼容网关，也可把远程兼容 API 加入网关。网关记录请求用量（不含内容），可选开启局域网共享。
- **实例性能测试：**每个模型服务实例可直接测试并独立保存历史；文本显示首个输出与 token 速度，语音、图片和向量使用对应指标。
- **菜单栏管理：**查看 CPU、内存、磁盘、下载进度和模型实测性能。默认关闭主界面继续后台运行；点击菜单栏面板外部会自动收起。

## 基座适配

| 基座 | 常见模型格式 | 输入与接入方式 |
| --- | --- | --- |
| Splash | 支持的上游 MLX 模型；旧 packed 模型使用匹配的保留运行组件 | 文本；匹配的新版组合支持图片/PDF，并使用适配草稿模型 |
| Llama / llama.cpp | GGUF | 文本；多模态需要模型支持及匹配投影组件 |
| Ollama | 已登记的 Ollama 模型 | 依模型能力而定，由 Ollama 服务管理已加载模型 |
| MLX-LM / MLX-VLM | MLX Safetensors 目录 | MLX-LM 用于文本；MLX-VLM 用于其支持的多模态模型 |
| MLX Audio | 支持的 Qwen3-ASR / Qwen3-TTS 目录 | 语音转录与 WAV 合成；Base 模型使用参考音频及文本 |
| LM Studio | 依运行时支持 GGUF / MLX | 通过原应用或支持的命令行加载模型 |
| llama.cpp · Prism | 兼容的 GGUF | 架构与选项取决于本地构建版本 |
| Strata · Niko1221 | 已准备的 Flash-Next GGUF / Metal 组合 | macOS 15+ 的实验性 Apple Silicon 源码安装；匹配 MTP 与可选图片组件；本机或外部 API |
| MFLUX | 完整 Qwen-Image-2.1-Turbo 组件 | 离线文生图 / 图生图 API；逐步进度、取消和 PNG 导出；官方 Turbo 已本机验证 |

格式适配不代表任何架构都能运行。模型坞检查本地文件与启动约束，具体架构和辅助组件仍由实际运行引擎验证。

## 快速开始

1. 从 [Releases](https://github.com/etongle/ModelDock/releases) 下载 Apple Silicon 的 DMG 或 ZIP。
2. 将 **ModelDock.app** 拖到“应用程序”并打开。当前安装包为临时签名，尚未通过 Apple 公证；可信安装包受系统拦截时，参考 [Apple 官方说明](https://support.apple.com/102445)。
3. 在“运行引擎”选择已安装基座，或安装支持的发行版本。Homebrew 管理的基座需要 Homebrew；模型坞自身已附带网关所需的 Python 环境。
4. 在“下载导入”输入 Hugging Face 模型 ID，解析并下载所需文件；已有模型可在“模型文件”中导入。
5. 选择模型与兼容基座，检查纯文本或多模态设置，再启动服务。
6. 在“模型服务 → 一键接入”登记到 pi、OpenCode，或复制服务地址。
7. 实时翻译进入“解决方案 → 配置”，选择语言与组件模型，再点击“安装并启动”；已有方案点击“编辑配置”。

0.10.3 的方案实例各自折叠展示，点击整块标题即可展开、收起，查看独立配置、就绪状态、网关地址与操作。删除默认只移除实例及其网关地址；停止并删除独占服务配置、将所选模型版本移至废纸篓、卸载基座程序分别勾选，默认均不选。其他实例、已保存的服务（含已停止服务）、配套模型和下载任务的引用会阻止相关资源清理。保留的服务仍可独立管理，其他模型版本和共享缓存保留。服务运行后还需通过模型与语音协议检查才计入方案就绪。运行引擎中的已停止服务卡片和模型服务详情页都提供直接启动入口，沿用该实例保存的配置和端口。 参数编辑页会在修改或重启服务前检查端口冲突，支持“使用空闲端口”和“查看占用服务”；选择空闲端口只填写草稿，点击保存并启动或保存并重启后才生效。

![多语言实时翻译配置](docs/assets/images/zh-Hans-solutions.png)

**首次启动默认英语。**点击主界面右上角的**地球/语言按钮**，直接选择英语、简体中文、法语、葡萄牙语或跟随系统。也可按 **⌘,** 打开“设置 → 界面语言”，切换立即生效。

完整操作、下载管理、草稿关联、版本更新、删除保护、网关及常见问题见[带配图的使用说明](docs/USER_GUIDE.zh-CN.md)。

**设置 → 应用更新**提供每天检查 GitHub 正式发行版、自动下载与覆盖安装的开关，也可从 **ModelDock → 检查应用更新…** 立即检查。更新先校验安装包，保留模型文件、设置和运行中的模型服务；下载、引擎操作或模型准备未结束时会延后安装。

Strata 在“运行引擎”从官方源码编译 Metal 组件，下载支持的 Flash-Next 量化版本后，点击“准备模型与组件”，再启动服务。普通 Qwen 27B 权重和 Splash DFlash 草稿不能替代 Strata 的 Flash-Next/MTP 配套组合。本版已验证真实 Metal/图片组件构建及隔离的接口测试，尚未完成整套 Flash-Next 权重的实际推理测试。

**0.10.3 预览功能，完整模型推理实测待完成：**SC117 Flash-Next 使用独立的模型包准备流程，MTP 和视觉组件纳入下载任务。保留原始分片名称，重新生成该改版模型自己的偏移信息。此次不加入 Swift MLX。

图片生成进入“解决方案 → 本地生图”，按推荐安装 MFLUX 和完整的 Qwen-Image-2.1-Turbo（约 32.45 GB），或复用兼容服务。启动就绪后打开 GPT Image Playground；方案自动配置图片服务和已运行的本地视觉对话服务。支持文生图、参考图编辑与像素遮罩，连续操作可引用上一轮图片。“编辑输出”直接打开编辑器。尺寸每边 256–2048、32 的倍数；自动编辑保持原图尺寸。质量使用 Turbo 标准 8 步，输出 PNG。2026-10-23 本机实测 1536×864 遮罩编辑中，遮罩外 1,275,660 个像素变化数为 0；这不保证遮罩内的任意修改都能成功。Heretic 仍待完整推理验证，Noct-Q/Viggle 与多参考图暂未纳入。

已用真实本地 Qwen3-ASR、Qwen3.8、Qwen3-TTS 跑通合成英语录音的识别、法语/葡语翻译及参考音色 WAV 配音。原生检查覆盖配置修改、固定地址、复用服务启动与字幕请求顺序。物理麦克风仍需用户授权并按实际设备试用；速度取决于本机硬件和模型。

## 从源码构建

需要 Apple Silicon Mac、Xcode Command Line Tools、Node.js 20+、npm 和用于准备可移植运行环境的 Python 3。

```sh
npm --prefix Client/Playground ci
npm --prefix Client/Playground run build
python3 Tools/bundle_playground.py
python3 prepare-runtime.py
python3 prepare-notices.py
MM_PYTHON_RUNTIME_DIR="$PWD/build/runtime-cache/python-3.13.16-20261009" bash build.sh
open build/ModelDock.app
```

运行环境固定版本并检查 SHA-256，来源见 `Resources/python-runtime.json`，第三方许可保留在 `Resources/ThirdPartyNotices`。

生成并检查安装包：

```sh
python3 package.py
python3 Tests/packaged_release_checks.py
```

当前程序最低部署目标为 macOS 14，已在开发者现有 Mac 上验证；最低部署目标不表示已对每个旧版系统完成实机测试。

## GitHub 网站

访问[双语项目网站](https://etongle.github.io/ModelDock/)查看介绍和详细图文说明。`website/` 是无需构建的静态网站；更新网站或手动运行附带的 GitHub Actions 工作流即可部署。维护方法见[网站说明](docs/WEBSITE.md)。

## 许可：禁止商业使用

本项目第一方代码与文档采用 **[PolyForm Noncommercial License 1.0.0](LICENSE)**，允许其规定的非商业用途下使用、修改和再分发；没有授予商业使用许可。再分发须保留许可及 Required Notice。

这是**源码可见的非商业项目**，不属于 OSI 定义的开源项目。外部基座、模型权重和附带依赖继续遵守各自许可，详见[许可说明](docs/LICENSING.md)和[Required Notice](LICENSE-NOTICE.txt)。

GitHub Packages：[包下载与发布](docs/PACKAGES.md)；网站访问量：[统计配置](docs/ANALYTICS.md)。
