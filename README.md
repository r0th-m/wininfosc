# WinInfoSC — Windows 应急响应信息采集器（Rust + 原生兜底版）

在失陷/疑似失陷的 Windows 主机上**只读采集原始取证痕迹**（事件日志、注册表、进程/网络、用户活动、浏览器、ESE 数据库、执行痕迹、持久化、文件清单/USN 等），不做自动分析结论，同时输出人可读的文本/CSV/JSONL 与机器可读的 `manifest.jsonl` / `errors.jsonl` / `summary.json`。

> **首次使用请优先打开根目录的 `使用说明.txt`**（双击即可用 Windows 记事本打开）。
> 全部 92 项采集器的详细说明、严格档字段与常见问题见 `USAGE.md`。

## 为什么从纯 .bat / PowerShell 重构为 Rust（设计初衷）

WinInfoSC 最早是纯批处理脚本 `WinInfoSC.bat`（后续加入 `collect_ext.ps1` 辅助）。在真实应急响应现场，纯脚本路线暴露出明显瓶颈：

1. **易受目标环境管控与劫持**：批处理/PowerShell 大量依赖 `wmic`、`reg`、`net`、`tasklist` 等外部命令和 PowerShell 运行时，在失陷主机上既可能遇到命令被替换/劫持，也容易触发杀软行为拦截、AMSI、PowerShell 受限语言模式（Constrained Language Mode）或在安全模式下 PowerShell 不可用。
2. **深度取证能力受限**：注册表 hive 直接保存（`RegSaveKeyExW`）、卷影（VSS）快照访问、NTFS USN 日志与 MFT、进程内存/模块细粒度枚举、ESE 数据库与浏览器多锁库复制、GB 级日志的稳定分块拷贝与逐文件 SHA-256 校验，用 cmd 拼接命令很难做得既快又稳。
3. **慢且噪声大**：上百次 fork 外部进程速度慢、产生的进程创建与命令行遥测噪音大，干扰现场取证本身。

因此把主力引擎重构为 **Rust 原生 Win32/NT API 采集器**，同时保留批处理兜底：

- **主力 Rust CLI + 原生 Win32 GUI**：直接调系统 API 采集，主流程不依赖 PowerShell 启动，速度快、体积可控、界面与命令行共用同一采集核心；坚持**只采集原始取证痕迹与客观视图，不在现场做威胁定性研判**。
- **与 LinuxInfoSC Rust 版同构的证据契约**：统一的 `manifest.jsonl` / `errors.jsonl` / `summary.json`、严格档 Zip64 打包、`custody.json` 保管链与离线 `verify` / `verify --deep` 校验，让 Windows 和 Linux 两侧采回来的证据能用同一套标准核对完整性。
- **不抛弃极端环境**：`WinInfoSC.bat` 瘦启动器按真实 NT 内核版本与权限自动选择 Rust 引擎（`win10+` / `win7` 构建）或回退 `WinInfoSC-Legacy.bat`；纯原生批处理兜底脚本可脱离 exe 独立运行，保证 XP/2003/2008 非 R2、安全模式缺 DLL、exe 被执行拦截时“至少能采回一批基础证据”。

---

## 从 Releases 下载与防篡改校验（MD5 / SHA-256）

- **普通现场使用**：直接从本仓库 GitHub **Releases** 页面下载完整发布压缩包（如 `WinInfoSC_0.1.0_x64.zip`）和校验文件 `MD5SUMS.txt`、`SHA256SUMS.txt`。
- **代码审查**：仓库中直接提供全部批处理与 PowerShell 源码（`WinInfoSC.bat`、`WinInfoSC-Legacy.bat`、`collect_ext.ps1`），可用记事本逐行审计；两个 `.bat` 提交时禁用 git 换行转换，保持 GBK + CRLF 原字节。

**下载后核对压缩包（Windows 自带 `certutil`，无需装任何工具）：**

```bat
certutil -hashfile WinInfoSC_0.1.0_x64.zip MD5
certutil -hashfile WinInfoSC_0.1.0_x64.zip SHA256
```

把输出与 Release 附件 `MD5SUMS.txt` / `SHA256SUMS.txt` 中的值对比一致后再解压。解压后包内还自带逐文件 `SHA256SUMS.txt` 和 `MD5SUMS.txt`（以及 `build-info.json`），可用以下命令批量校验包内每个文件未被改动：

```bat
:: PowerShell 一键核对包内逐文件 SHA-256
Get-Content .\SHA256SUMS.txt | ForEach-Object { $h,$p = $_ -split '  ',2; if ((Get-FileHash -Algorithm SHA256 $p).Hash.ToLower() -ne $h) { Write-Error "HASH MISMATCH: $p" } }
```

> MD5 便于快速核对，但**防恶意投毒/篡改请以 SHA-256 为主**（MD5 已不抗碰撞）。本工具本身离线运行、不外联上传数据；不放心请先在一次性 VM 中运行验证。

---

## 1. 包里有什么

| 文件 | 角色 | 什么时候用 |
|---|---|---|
| `WinInfoSC.bat` | **启动器**（GBK 批处理） | 平时首选：双击拉起 GUI；带 `--` 参数转 Rust 命令行；老系统/缺 exe 时自动转原生采集脚本 |
| `wininfosc-gui.exe` | **图形界面 GUI**（原生 Win32） | 直接双击或用启动器拉起，勾选采集项与档位 |
| `wininfosc.exe` | **命令行 CLI** | 脚本一键跑、无人值守、批量或集成调用 |
| `WinInfoSC-Legacy.bat` | **纯原生兜底采集脚本**（GBK 批处理） | 老系统（XP/2003/Server 2008 非 R2）或极端环境（安全模式缺 DLL、PowerShell 不可用、exe 被拦截）独立采集；**单独拷走这一个 bat 也能跑** |
| `es.exe` / `Everything-*.exe` | voidtools Everything 便携组件 | 可选 `inventory.everything` 导出 `.efu` 供人工复核，或现场人员自己手动加载排查；**主采集流程不依赖它们** |
| `collect_ext.ps1` | 原生 bat 的辅助采集脚本 | 仅 `WinInfoSC-Legacy.bat` 检测到它时才调用，缺失自动跳过 |
| `SHA256SUMS.txt` / `build-info.json` | 完整性清单与构建信息 | 校验包内每个文件与 exe 的 SHA-256 |

## 2. 三分钟上手

1. **建议先退出杀软**（如 360、火绒），避免行为防护拦截卷影、进程读取或打包操作；本工具本身离线运行、不外联上传。
2. **选择入口**：
   - 图省事：双击 `WinInfoSC.bat`（或直接双击 `wininfosc-gui.exe`）打开 GUI，选档位点「开始采集」。
   - 跑脚本：右键“以管理员身份运行”打开 `cmd.exe`，执行：
     ```bat
     WinInfoSC.bat --profile strict --zip
     ```
   - 老系统/极端环境：右键管理员运行 `WinInfoSC-Legacy.bat`（加 `/lite` 可跳过 Everything 全盘索引，更快）。
3. **看产物**：默认在 exe/bat 所在目录生成 `Forensic_<IP>_<机器名>\` 目录；启用打包时同级生成 `Forensic_*.zip` 与 `.custody.json` 保管链文件。交接给分析人员时优先给 `zip + .custody.json`。

## 3. 档位与权限简述

- `quick` 快速分诊：仅 P1 易失快照（系统、进程、服务、网络、登录会话、驱动、计划任务、Defender、审计等），几十秒内出结果。
- `standard` 标准档（GUI 默认）：P1~P7 核心证据，日志按预算优先通道拷贝，默认不打包 zip。
- `strict` 严格档：深度全量采集（含 VSS 稳定快照、完整 `.evtx`、用户凭据痕迹、NTFS/USN 等），默认算 SHA-256 并打包归档校验。
  - 严格档包含较多敏感痕迹（注册表 hive、浏览器 Cookie/登录数据库、DPAPI 主密钥元数据、Wi-Fi 配置等）以及较重的卷影/哈希/复制操作，现场使用前请阅读 `使用说明.txt` 第 5 节或 `USAGE.md` 严格档章节。
- **权限**：非管理员运行不会弹 UAC 强提权；GUI 可按普通权限运行（受限项自动降级为 N/A，需要时手动点右下角「以管理员身份重启」）；CLI 带参数模式请在已提升的管理员 `cmd` 中运行。

## 4. 安全与可审计性声明

工具默认只读目标系统（除输出目录外不改业务文件、不改注册表配置、不启停服务），不联网、不上传任何数据。本标记仅用于 GUI 展示，不进入证据内容。

我们理解现场对闭源 exe 的顾虑：
- 两个批处理脚本（`WinInfoSC.bat`、`WinInfoSC-Legacy.bat`）可直接用记事本打开逐行审计；
- 批处理与 PowerShell 采集脚本源码直接在仓库公开可逐行审查；发布包内每个文件的 SHA-256 都列在包内 `SHA256SUMS.txt`（及 `build-info.json`）中，Release 页另附整包 MD5/SHA-256 清单；
- 第三方组件 `Everything` / `es.exe` 来自 voidtools 官方便携版，可自行上传微步沙箱或 VirusTotal 复核；
- 不放心就先在一次性 VM 或隔离环境里跑一遍再用于真实客户主机。用不用、敢不敢用，主动权在你手里。

详细参数、退出码、归档 `verify` 校验、哈希计算与全部 92 项采集器清单见 `USAGE.md`。
