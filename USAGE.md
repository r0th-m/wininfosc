# WinInfoSC 使用说明书

> 版本基线：本说明书与《WinInfoSC Rust 重构设计文档》v1.0 保持一致。文中出现的档位默认值、采集项、超时档位、输出文件名和打包默认值均按 v0.7 描述；实现阶段若与发布版 GUI/`--help` 有出入，以发布版为准，并应回写本文。
>
> 视觉标识：GUI 标题栏、关于框、启动 splash 与 exe 图标使用 YMH 标记（向下扎根 + 向上成长的大树，负形为字母 Y），标记不进入证据语义。
>
> 适用读者：现场应急响应与取证采集人员、需要理解输出契约的分析人员、向使用方交付工具的人员。
>
> 本文只说明「怎么用、采了什么、输出在哪里、遇到问题看什么」。具体采集项以 GUI 勾选树为准，本文第 13 节给出严格档速查清单。
>
> **当前实现状态（2026-12-20，Phase 2 第二批 + Phase 3 第一/二批）**：可运行的是 CLI 版；已接入 `volatile.system`（systeminfo / env / qfe）、`volatile.processes`（进程/命令行/模块/内存/用户/会话）、`volatile.services`（服务/启动类型/二进制路径/按 PID 聚合）、`volatile.network`（适配器、TCP/UDP 连接表、ARP、路由、DNS 缓存、共享/会话/映射、防火墙规则、PortProxy）、`volatile.sessions_accounts`（WTS 登录会话 + 本地账户/本地组）、`volatile.drivers`（内核驱动枚举 + 文件/产品版本）、`volatile.tasks`（计划任务：按内容识别 Tasks 目录下的无扩展名任务 XML 并原样复制 + 轻量解析；标准用户 ACL 拒绝或枚举为空时改用 Task Scheduler COM 回退；两条路径都用 COM 补充运行时状态，含隐藏任务与上次/下次运行时间。注意：标准用户下 Task Scheduler 服务按调用者权限过滤任务，参考机 226 个任务定义文件中 COM 仅暴露 170 个（缺的 56 个多为 DeviceDirectoryClient/UpdateOrchestrator 等系统任务）；管理员原生 XML 路径完整，未注册的孤儿 XML 会保留定义但无运行时状态）、`volatile.defender`（Defender 排除项/策略值/检测历史文件清单）、`volatile.audit`（审计策略子类别枚举与 Success/Failure 配置），`quick` 与 `strict` 两档均可实跑，输出契约（manifest/errors/summary、四个兼容文件、严格档 SHA-256 清单与 `root_sha256`）已生效。P1~P7 采集与 P9 打包归档/校验均已接入；GUI 与发布包自动打包属于最后阶段，AES-256 加密/分卷为 Phase 3 可选项。注册表三件已接入（P2，2026-12-19）：`registry.hives`（`RegSaveKeyExW` + `REG_LATEST_FORMAT` 原样保存 SYSTEM/SOFTWARE/SAM/SECURITY/DEFAULT 与每用户 NTUSER/UsrClass，输出 `registry\hives\`，需管理员，标准用户下逐项 N/A 且不判失败；管理员实机复核 2026-12-19：9/13 项保存成功、魔数均为 `regf`、合计 1,191,403,520 字节，仅 SECURITY 因 Win10/11 ACL 打不开、360 沙箱 UsrClass 三项不存在）、`registry.targeted`（68 个定向键，输出 `REG_*.txt`（regedit 兼容 UTF-16LE+BOM）+ `registry\registry.jsonl` 逐值结构化记录）、`registry.full_reg`（完整 hive `.reg` 全文，默认关，`--only registry.full_reg` 或 GUI 勾选；单 hive 上限 512 MiB 字符，超限停止并在 note 记 `reg_size_limit`）。已知缺口：`registry.targeted` 只覆盖 HKLM 与当前用户 HKCU，其他用户的定向键由其 NTUSER hive 离线解析；Amcache.hve 仍归 `fidelity.amcache`；`registry.full_reg` 不含每用户 NTUSER 全文；`registry.hives` 的 SECURITY 在 Win10/11 管理员上下文不可读（需 SYSTEM 上下文或 VSS），保存活跃用户/系统 hive 时可能出现数秒全局卡顿（注册表刷新副作用）。注意：`defender`/`audit` 的完整数据需要管理员权限，标准用户下会在产物内降级为 N/A 说明而不判为失败；`tasks` 标准用户下通过 COM 回退可采到服务向其暴露的任务定义与运行时状态（参考机 170/226），管理员下走原始 XML 复制（完整 226）并用 COM 补运行时状态（原始 XML 字节不变）。实现与本文有出入时，以发布版 `--help` 和 GUI 为准，并应回写本文。
>
> **P3 事件日志第一批已接入（2026-12-19）**：`eventlog.evtx`（枚举 `winevt\Logs` 及子目录全部 `*.evtx`，整文件拷贝，输出 `Windows_logs\`、`evtx_sizes.txt`、`evtx_inventory.csv`；`standard` 受 `min(4 GiB, 输出盘可用 50%)` 预算与通道优先级约束，超预算项在 manifest 记 `status=skipped`/`skip_reason=LOG_BUDGET`，`strict` 无总量上限；三级拷贝链 CreateFile+ReadFile → FILE_FLAG_BACKUP_SEMANTICS → BackupRead，拷贝后保留源 mtime，`strict` 下 >512 MiB 的文件哈希延迟到离线机计算）。`eventlog.evt`（NT5 `.evt`，本机不存在→`not_applicable`）、`eventlog.firewall`（`pfirewall.log`，同上）、`eventlog.netlogon`（`netlogon.log`/`.bak`，同上）。管理员实机复核 2026-12-19（strict + `--only eventlog.evtx`）：343/343 文件拷贝成功（总 1,420,324,864 B，全部走普通 readfile），0 failed、0 `LOG_BUDGET`、`errors.jsonl` 空，1,006 ms 完成；`source_changed=true` 仅 7 个（均为活跃写入日志，属 mtime 抖动）；哈希 342 computed + 1 not_computed（Security.evtx >512 MiB，预期 deferred）。已知缺口：`.evt`/防火墙/netlogon 的拷贝路径本机为 NA，仅 NA 分支经实机验证。

> **P3 事件日志第二批已接入（2026-12-20）**：`eventlog.iis`（发现 `%SystemRoot%\System32\LogFiles\W3SVC*` 与 `%SystemDrive%\inetpub\logs\LogFiles\W3SVC*` 全部站点，递归枚举文件，输出 `IIS_Logs\<site>\<rel>`、`IIS_Logs\_STATUS.txt`、`iis_inventory.csv`；同一站点名跨根去重，保留先出现的根）、`eventlog.db`（由服务 `bin_path` 派生 MSSQL `\Binn\→\Log\`、MySQL `mysqld.exe` 同级 `data\`、Redis 可执行同目录，并扫描 `ProgramFiles\Microsoft SQL Server\MSSQL*\MSSQL\Log`、`ProgramData\MySQL\MySQL Server *\Data`、`ProgramFiles\Redis` 等固定路径；只收 `*.log`/`*.err`/`*.out`/`ERRORLOG*`，不收数据文件；输出 `DbLogs\<vendor>\<rel>`、`DbLogs\_STATUS.txt`、`db_inventory.csv`）、`eventlog.thirdparty`（360/天擎 `deepscan\Log`、`SleepStudy\ScreenOn`、certutil `CryptnetUrlCache`；输出 `ThirdParty\360\`、`ThirdParty\QAX\`、`ThirdParty\ScreenOn\`、`Virus\certutil\{Administrator,SysWOW64,User}\`，按规范路径去重保留首个标签，状态文件 `ThirdParty\_STATUS.txt`，清单 `thirdparty_inventory.csv`）。三者统一策略：`--logs inventory` 全部只写清单；`strict`/`--logs full` 全拷；`budget` 下发现总量 ≤2 GiB 自动整目录拷贝，>2 GiB 时仅 `--copy-logs` 才拷，否则逐项记 `skipped`（`LOG_BUDGET`，note 为 `total > 2 GiB; use --copy-logs`）；一律整文件拷贝、不截断，拷贝后保留源 mtime；空文件写入清单但不产生 artifact（状态记 `empty`）；无发现项则 job 记 `NOT_APPLICABLE`；源存在但读取被拒（ACL）时仍产出状态与清单，并在 `_STATUS.txt` 末尾以 `# enumerate error:` 留痕，该情形不算 NA。本机标准用户冒烟：thirdparty 发现 certutil/User 264 个文件（含 1 个 0 字节），`--logs inventory` 全部清单化、`--logs budget` 全拷，263 个 artifact 与源逐字节一致、mtime 保留、0 错误；标准用户下 ScreenOn 与 SysWOW64 certutil 因 ACL 不可读，状态文件各留一条 `# enumerate error`（修复前会被静默当作不存在）；IIS/DB 本机无源为 NA。管理员复跑：ScreenOn 26 个、SysWOW64 certutil 10 个可正常枚举拷贝，合计发现 300 个（4 个空文件）、296 个 artifact，`_HASH_MANIFEST.txt` 298/298 反向校验一致，无 enumerate error。已知缺口：IIS/DB 的成功路径未经实机验证（本机无 IIS/MSSQL/MySQL/Redis），需现场样本确认。

> **P3 事件日志收尾批已接入（2026-12-20）**：`eventlog.wef` 与 `eventlog.sysmon` 已实现，严格档默认执行（`T-S`、可跳过、哈希类 A）。WEF 输出 `WEF\`：导出 `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\EventCollector` 全树为 `EventCollector.reg`（按存在情况另导一份 `EventForwarding\SubscriptionManager` 策略/非策略键为 `EventForwarding.reg`），写 `WEF\wef.jsonl`，把 `%ProgramData%\Microsoft\Event Viewer\Subscriptions` 与 `SubscriptionFilters` 下 `*.xml` 原样拷入 `WEF\Subscriptions\`/`WEF\SubscriptionFilters\`，存在且非空时拷贝 `ForwardedEvents.evtx`（转发事件实体日志，严格档不设总量上限），另写 `_STATUS.txt`（含 Wecsvc 状态/启动类型/PID、订阅名、转发键存在性、XML 数量与字节、ForwardedEvents 路径与大小、reg 导出统计、partial 与逐项结果）。Sysmon 输出 `Sysmon\`：定位 `HKLM\SYSTEM\CurrentControlSet\Services` 下含 `Parameters\Rules`（REG_BINARY 非空）的驱动服务键及对应 Sysmon 用户态服务，导出两份 `.reg`；`Rules.bin` 原样保存配置 blob；`sysmon_rules.txt` 为 best-effort 解析文本（blob 结构未公开，解析失败只降级不判失败）；`sysmon.jsonl` 记录服务/通道/状态；另写 `_STATUS.txt`（驱动服务键、服务状态、`ImagePath`、可执行文件 SHA-256/大小、事件通道存在性与大小、Rules 字节数、驱动 `Parameters` 下 Options/HashingAlgorithm/CheckRevocation/ProcessAccessMasks/ProcessAccessNames、reg 导出统计、partial 与逐项结果）。探测依据：WEF 订阅键为空且无枚举错误且两个转发策略键均不存在且无 XML 且无 ForwardedEvents → `NOT_APPLICABLE`；Sysmon 无 Rules 驱动、无 Sysmon 服务、无 Sysmon 事件通道且无枚举错误 → `NOT_APPLICABLE`。本机标准用户冒烟实测：两个采集器均正确判 `NOT_APPLICABLE`（severity=info，exit=0），errors.jsonl 文案无误。已知缺口：本机无 WEF 订阅、无 Sysmon，两采集器的成功路径与 `Rules.bin` 真实解析未经实机验证，需现场样本确认；`Rules.bin` 为无损原始导出，可用离线工具复核。

> **P4 ESE 数据库与原生 VSS 已接入（2026-12-20）**：`ese.srudb`（`SRU\SRUDB.dat` + `.log/.chk/.jrs/.jtx/.jcp` 边车 + `SRU\_STATUS.txt` + `sru_inventory.csv`）、`ese.windows_edb`（`WindowsSearch\Windows.edb` + `edb*.log/chk/jrs/jtx/jcp` 边车，兼容 Win10/11 新版 `.jtx/.jcp` 日志布局 + `WindowsSearch\_STATUS.txt` + `windows_edb_inventory.csv`）、`ese.ual`（`UAL\Current.mdb`/`SystemIdentity.mdb` + 边车 + `UAL\_STATUS.txt` + `ual_inventory.csv`，非 Server 无 `LogFiles\Sum` 时记 `NOT_APPLICABLE`）、`ese.webcache`（当前用户 `IE\WebCacheV01.dat`，其他用户 `IE\users\<名>\WebCacheV01.dat`，附 `V01.chk/log/jrs/jfm` + `IE\_STATUS.txt` + `webcache_inventory.csv`）。四者默认标准档开启（`T-M`/`T-L`、可跳过、B 类哈希）。拷贝链：优先原生三级拷贝链；若源被独占锁定（错误 32/33）或拒绝访问（5）且 `--vss` 未关（严格档默认 `on`），走原生 VSS（`CreateVssBackupComponentsInternal` → `InitializeForBackup(NULL)` → `SetContext`/`SetBackupState(VSS_BT_COPY)` → `GatherWriterMetadata` → `PrepareForBackup` → `DoSnapshotSet` → 直接读快照设备路径 → `BackupComplete` → `DeleteSnapshots` + `GetSnapshotProperties` 校验已删；同一卷在一次采集中共享一个快照）；原生 VSS 失败再回退 `esentutl /y /vss`（45 s 上限，超时/取消即终止并清理半成品）。**取证边界**：若快照内读取被安全软件过滤驱动拦截（返回错误 2/5），默认**不会**在源卷创建符号链接，仅记 `skipped(LOCKED)` 并在 `_STATUS.txt` 提示将采集器加入信任区或暂停实时防护；只有用户显式指定 `--vss-symlink` 时，才在源卷 `ProgramData\WinInfoSC\vss_<pid>` 创建临时目录符号链接读取（拷完即删链接，并在 `_STATUS.txt` 与 `_COLLECT_FOOTPRINT.txt` 记录，注意这会在源卷 USN/$LogFile 留下链接创建/删除痕迹）。管理员实机验证（Win10 22000）：`SRUDB.dat`（118,947,840 B）经 `readfile` 拷出，魔数 `0x89ABCDEF` 正确；`WebCacheV01.dat`（57,671,680 B）及 3 个锁定边车经 `vss_native` 拷出，快照 `deleted+verified`；`edb.jcp` 与归档 `edb30BD*.jtx` 正常拷出。已知缺口：本机同时装有 360（`360FsFlt`/`360Box64`/`360AntiSteal` 等开机常驻过滤驱动）与火绒（`sysdiag`），暂停实时防护界面后驱动仍挂载，直接读取快照中的 `Windows.edb`（`.edb`）仍被返回错误 2（`cmd.exe` 经符号链接手动 `copy` 同一快照中的 `Windows.edb` 可成功且字节一致，证实为按进程/路径的安全软件拦截而非代码或文件缺失）；该场景下默认按 `skipped(LOCKED)` 留痕，或用 `--vss-symlink` 知情回退；UAL 在本机非 Server 无源，成功路径待 Server 现场验证。

> **P5 用户痕迹与浏览器第一批已接入（2026-12-20）**：`user.recent`（`Recent\` 收 `.lnk`，`JumpList\AutomaticDestinations` 与 `JumpList\CustomDestinations` 独立存放，不重复拷贝）、`user.powershell_history`（`PSHistory\`，含 PS7 备用路径，标记含敏感命令）、`user.ssh`（当前用户 `SSH\CurrentUser\`、其他用户 `Users\<名>\SSH\`、`SSH\ProgramData\`，标记含私钥）、`user.rdp`（`RDPBitmapCache\` 位图缓存 + `Documents`/`Desktop` 顶层 `*.rdp`）、`user.timeline`（`ActivitiesCache\`，`ActivitiesCache.db` 及 `-wal`/`-shm`）、`browser.chrome` / `browser.edge` / `browser.firefox` / `browser.ie`。多用户策略：遍历本机所有本地 profile（只读 `ProfileList` + 当前 `USERPROFILE`），当前用户输出到顶层目录，其他用户输出到 `Users\<name>\` 下；标准用户遇到其他用户 ACL 拒绝时在 `_STATUS.txt` 留痕，不静默跳过。Chromium 补齐 `Local State`（解密必需）、`Network\Cookies`、各 SQLite 的 `-wal`/`-shm`/`-journal`、`Bookmarks`、`Preferences`、`Secure Preferences`、`Sessions`、`Session Storage`、`Local Storage`、扩展源码及 Local/Sync/Managed 扩展存储，并只读导出 `NativeMessagingHosts` 与 `Policies` 注册表键；排除 `Cache`/`Code Cache`/`GPUCache`/`Service Worker`/`IndexedDB` 缓存目录。Firefox 遍历 `Profiles\*` 并解析 `profiles.ini` 自定义路径，覆盖 `places`/`cookies`/`logins.json`/`key4.db`/`sessionstore(+backups)`/扩展存储等，排除 `cache2` 等缓存。IE 补充 legacy `Cookies`/`History`/`index.dat`，状态文件独立为 `IE\_STATUS_BROWSER_IE.txt`（不覆盖 `ese.webcache` 的 `IE\_STATUS.txt`）。所有锁定 SQLite 自动复用 P4 的 `lockedcopy` 回退链（原生拷贝 → 原生 VSS → `esentutl /vss`；`--vss-symlink` 默认关）。**明确不做**：原 bat 同事版用 `reg load` 挂载其他用户 `NTUSER.DAT` 的做法已摒弃（改目标状态且活跃用户必失败），已加载用户的注册表痕迹通过 `HKEY_USERS\<SID>` 只读获取。管理员实机复核（2026-12-20，strict，仅本批 9 项，25.9 s）：4,250/4,250 `collected`、0 failed、0 skipped、0 NA，`errors.jsonl` 0 字节，`manifest.jsonl` 4,250 条全部可解析，`_HASH_MANIFEST.txt` 4,250 条 SHA-256 齐全；`Recent`（JumpList 192 + 62）、`PSHistory`（1）、`SSH`（1）、`RDPBitmapCache`（3）、`ActivitiesCache`（3）、Chrome（3,035 文件，含 84 个正常 0 字节 journal/bak）、Edge（937 文件）、Firefox（93 文件）全部落盘；Chrome/Edge 运行中锁定的 SQLite 经原生 VSS（`HarddiskVolumeShadowCopy52/53 deleted+verified`）拷出，所有 History/Login Data/Network\Cookies/places/cookies/ActivitiesCache.db 魔数均为 `SQLite format 3\0`，`Chrome\Local State` 含 `os_crypt.encrypted_key`；本机 `Recent` 顶层实际无 `.lnk`，`ProfileList` 仅当前一个真实用户。已知缺口：国产浏览器（`browser.domestic`）为可选项，待 P5 后续批次接入；多用户 ACL 分支与 IE legacy `index.dat` 成功路径需多用户/Win7 现场样本确认。

> **P5 凭据、回收站、远控、Temp 与 Recall 第二批已接入（2026-12-21）**：`dpapi.masterkeys`（每用户 `AppData\Roaming\Microsoft\Protect\` → `DPAPI\Protect\`，含 `<SID>` 主密钥、`CREDHIST`、`SYNCHIST`；系统级 `System32\Microsoft\Protect` 与 LocalService/NetworkService 的 Protect → `DPAPI\System\`；附 `HKLM/HKCU DPAPI` 键导出）、`vault.credentials`（每用户 Roaming/Local `Microsoft\Vault` 与 `Microsoft\Credentials` 及系统 profile 同类目录 → `Vault\`；并通过 `vaultcli.dll` 原生枚举当前调用者可见的 Vault 条目，输出 `Vault\vault_items.jsonl` 与 `vault_items.txt`，不启动 `vaultcmd` 子进程；兼容 Win7/Win8+ 两种 `VAULT_ITEM` 布局）、`recycle.bin`（遍历所有固定盘 `$Recycle.Bin\<SID>`，原样保留 `$I`/`$R`/`desktop.ini` 文件名拷入 `RecycleBin\<盘符>\$Recycle.Bin\<SID>\`，并解析 Vista/7 v1 与 Win10+ v2 `$I` 头生成 `recycle_metadata.jsonl` 与 `recycle_inventory.csv`：原始路径、原始大小、删除时间、对应 `$R` 路径）、`remoteaccess`（AnyDesk、TeamViewer、ToDesk、向日葵/Oray（含 `%APPDATA%\Oray` 实际日志目录）、RustDesk、ScreenConnect、Quick Assist、RealVNC/TightVNC/UltraVNC 配置与日志 → `RemoteAccess\`，排除更新包与 exe/dll/dmp；只读导出 `HKU\<SID>\Software\SimonTatham\PuTTY` 会话与主机密钥）、`user.credstore`（NetSarang Xshell/Xftp、MobaXterm、WinSCP ini + 注册表 Sessions、Navicat `HKU\<SID>\Software\PremiumSoft`、FileZilla 站点管理器 XML → `CredStore\`）、`user.temp`（当前用户 `%TEMP%` → `Temp\CurrentUser\`、`%SystemRoot%\Temp` → `Temp\System\`、其他用户 → `Temp\Users\<名>\`；默认 `top` 模式仅拷顶层文件，每根上限 2000 个 / 256 MiB，按 mtime 新到旧优先，嵌套文件仅写 `Temp\temp_inventory.csv`（`INVENTORY_ONLY`，不刷 manifest 跳过记录）；`--temp full` 递归拷贝（同上限），`--temp inventory` 只写清单）、`user.recall`（Win11 24H2+ Recall：`%LOCALAPPDATA%\CoreAIPlatform.00\UKP\` 的 `ukg.db`、`ImageStore\`、`*.sidb` → `Recall_CurrentUser\`，无源记 `NOT_APPLICABLE`）。全部复用多用户路由与 `lockedcopy` 回退链，注册表痕迹一律从 `HKEY_USERS\<SID>` 只读导出，不执行 `reg load`。管理员实机复核（2026-12-21，strict，仅本批 7 项，16.4 s）：2,445 collected、0 failed、0 skipped，2 NA（Recall 无源，符合预期），`errors.jsonl` 仅 1 条 info 级 NA；DPAPI 77 个文件（含 `S-1-5-18` 系统主密钥）、Vault 14 个文件 + `vaultcli` 原生枚举 2 条 Web Credentials（含明文 base64 值、包 SID、时间戳）、回收站遍历 C/D/E 三盘 13 个 SID 目录（95 个 `$I` 全部解析成功、0 错误，中文原始路径与删除时间准确）、远控 112 个文件（Oray 向日葵 + RealVNC）、Temp 拷贝 2,091 个顶层文件（用户 Temp 精确按 256 MiB 截断，嵌套 49,130 个文件仅写清单、未刷 manifest 跳过记录）。已知缺口：Win11 Recall 与 Server/多用户现场样本待实战验证；本机未装 NetSarang/MobaXterm/WinSCP/Navicat/FileZilla，CredStore 成功路径待现场样本。

> **P5 网络与安全扩展第三批已接入（2026-12-21，均为严格档标配）**：`network.proxy`（WinINet 当前用户与所有已加载 `HKEY_USERS\<SID>` 的代理开关/服务器/绕过列表/PAC/WPAD，解析 `DefaultConnectionSettings` 与 WinHTTP `WinHttpSettings` 二进制结构，DNS 后缀/搜索域与网络位置 → `NetworkExt\proxy.jsonl`/`.txt`/`proxy_*.reg`）、`network.vpn`（RAS `rasphone.pbk` 当前用户/所有用户、WireGuard `Configurations\*.conf`、OpenVPN、Cisco AnyConnect、Tailscale、ZeroTier 配置与日志 → `NetworkExt\vpn\`，标记含私钥，附 `vpn.jsonl` 服务状态）、`network.wifi`（原生 `wlanapi.dll` 枚举接口与 profile，导出标准 XML 与 `WLAN_PROFILE_GET_PLAINTEXT_KEY` 明文密钥 XML → `NetworkExt\wifi\profiles(_plaintext)\`，附 Wlansvc 原始 XML、各接口 DHCP 租约/服务器/DNS 与蓝牙配对设备 LinkKey → `wifi.jsonl`）、`network.smb_rdp_winrm_ssh`（SMB 服务端/客户端/共享、RDP 服务端 NLA/安全层/端口、WinRM 服务与监听、OpenSSH/sshd 与 `sshd_config` 关键指令、NFS/iSCSI → `NetworkExt\remote.jsonl`/`.txt`/`remote_*.reg`）、`security.kerberos_lsa`（原生 `secur32.dll!LsaEnumerateLogonSessions` 枚举登录会话；只读 `klist.exe sessions`/`tickets`（15 s 上限）；LSA 认证包/RunAsPPL/NoLMHash/LimitBlankPasswordUse、Kerberos 策略、Credential Guard、缓存登录配置 → `Security\kerberos_lsa.jsonl`/`.txt`/`klist_*.txt`/`lsa_control.reg`）、`security.certificates`（原生 `crypt32.dll` 只读枚举 LocalMachine/CurrentUser 系统证书库，导出公钥 `.cer`（不导出私钥）与 `Security\certificates.csv`/`.jsonl`（主题、颁发者、序列号、SHA-1 指纹、有效期、是否含私钥、是否过期）；CRL/URL 缓存归 `eventlog.thirdparty`）、`security.bitlocker_tpm`（UEFI 变量 `SecureBoot`/`SetupMode`/`BootCurrent`/`BootOrder`、原生 `tbs.dll!Tbsi_GetDeviceInfo` 获取 TPM 版本、Secure Boot/TPM/BitLocker FVE 策略，只读 `manage-bde.exe -status` 与 `-protectors -get <盘符>:`（含恢复密码保护器，客户授权采集）→ `Security\bitlocker_tpm.jsonl`/`.txt`/`manage_bde_*.txt`）、`security.sysmon_edr`（360、奇安信 QAX、深信服、腾讯管家、火绒、Defender ATP 服务状态与配置/日志文件（仅 `.log/.ini/.cfg/.xml/.json/.txt` 等，排除病毒库/更新包/隔离区/`deepscan\Log` 重复项）→ `Security\edr\` + `edr.jsonl`）。`klist`/`manage-bde` 子进程均带 15 s 超时、取消即终止，输出按 UTF-16LE/UTF-8/OEM 代码页解码，中文不乱码。管理员实机复核（2026-12-21，strict，仅本批 8 项，1.96 s）：523/523 `collected`、0 failed、0 skipped、0 NA，`errors.jsonl` 0 字节，`manifest.jsonl` 523 条全部可解析。分项：代理覆盖 CurrentUser 与全部已加载 HKU（含 `360SandBox`/`360SPDM`/`FileCache` 等，正确解析 `127.0.0.1:7890` 代理与绕过列表）；Wi-Fi 枚举 21 个 profile，其中 19 个导出明文密钥 XML（`<protected>false</protected>`）；`security.kerberos_lsa` 枚举 15 条 LSA 登录会话，`klist` 中文输出无乱码；`security.certificates` 枚举 415 张证书（37 张关联私钥引用，仅导出公钥 `.cer`，DER 头 `30 82` 有效）；`security.bitlocker_tpm` 正确识别 TPM 2.0、SecureBoot=1、SetupMode=0，`manage-bde` 中文输出无乱码；`security.sysmon_edr` 识别 `360rp`/`Q360AMPPL`/`WinDefend` 并拷出 10 个配置/日志文件。修复记录：① `SECURITY_LOGON_SESSION_DATA` 内嵌 `LSA_UNICODE_STRING` 误作指针导致 `0xc0000005`，已按 `ntsecapi.h` 修正并补 272 B 单测；② `CertEnumCertificatesInStore` 上下文在循环内误手动释放导致 use-after-free，已改为仅循环后释放最后一个 `prev`；③ `CERT_INFO.NotBefore/NotAfter` 为 8 字节 `FILETIME` 且需减 1601→1970 纪元差（369 年），已修正并用真实证书 FILETIME 单测锁定。已知缺口：WireGuard/AnyConnect/Tailscale/ZeroTier、BitLocker 已加密盘的恢复密码输出、非中文系统代码页需现场样本验证。

> **P6 执行痕迹与持久化第一批已接入（2026-12-21）**：`fidelity.prefetch`（`Prefetch\*.pf` + 兼容旧脚本的 `Prefetch\_pflist.txt`）、`fidelity.amcache`（根目录 `Amcache.hve` 及边车，走 `lockedcopy` 回退链）、`fidelity.startup_dirs`（`Startup\CurrentUser`、`Startup\Global`、其他用户 `Users\<名>\Startup`）、`fidelity.hosts`（根目录 `hosts.txt` 及 `hosts_ics.txt`）、`fidelity.system_listings`（原生枚举替代 `cmd dir`：`dir_system32_hide.txt` 收 System32 顶层隐藏/系统项，`dir_fonts.txt` 收 Fonts 全量清单且非字体扩展名优先排列，附 `inventory\system_listings.jsonl`）、`fidelity.signatures`（原生 Win32 注册表 API 枚举 `HKLM/HKU Classes\*\shellex\{ContextMenuHandlers,PropertySheetHandlers,CopyHookHandlers,DragDropHandlers}` 并解析对应 CLSID 的 COM DLL 路径，输出 `shellex_classes.jsonl` 与兼容 `collect_ext.ps1` 的 `REG_Shellex_ClassesAll.txt`；汇总服务 `ImagePath`、Run/RunOnce、shellex COM DLL 路径，用原生 `wintrust.dll!WinVerifyTrust`（禁止联网查 CRL/AIA，隔离网不卡死）验签，输出 `signatures.csv` 与 `inventory\signatures.jsonl`，区分未签名/签名无效/不受信根/已过期）、`fidelity.lnk`（严格档默认开：`Lnk\` 收所有用户与 Public 的桌面/开始菜单 `.lnk` 与 `.url`）、`fidelity.vss_stable`（严格档默认开，`--vss off` 关闭、`--vss auto` 按需回补：对每个固定 NTFS 卷建一个 `VSS_BT_COPY` 快照，拷贝 `SYSTEM/SAM/SECURITY/SOFTWARE/DEFAULT` hives、`RegBack`、WMI `OBJECTS.DATA`、`Amcache.hve`、`SRUDB.dat`、UAL mdb，拷完 `BackupComplete` → `DeleteSnapshots` → 校验已删，输出 `VSS\<盘符>\...`、`VSS\_STATUS.txt` 与根目录 `vss_report.json`（含 `all_deleted_verified` 与残留快照 ID 上报））、`execution.wer_crash`（严格档：`WER\` 收 `ReportArchive`/`ReportQueue`/各用户 `CrashDumps`/`Minidump`，`.wer` 等文本全拷，`.dmp`/`.hdmp` 单文件 ≤64 MiB 才拷、每根 256 MiB 上限，超大转储仅记 `INVENTORY_ONLY`）、`execution.setup_logs`（严格档：`SetupLogs\` 收 `setupapi.dev.log`/`setupapi.app.log`/`CBS`/`WindowsUpdate`/`Panther`/`MoSetup`/`DISM`/`ReportingEvents.log`）、`persistence.gpo`（严格档：`GPO\` 收本地 `GroupPolicy`/`GroupPolicyUsers` 的 `Registry.pol`、`gpt.ini`、登录/注销/开关机脚本，并导出 `GPO_History_HKLM.reg`）、`persistence.powershell`（严格档：`Persistence\powershell\` 收各用户与系统级 PowerShell profile、`StartupProfileData*`、`ProgramFiles` 下第三方模块脚本、`PSModulePath` 与 ScriptBlock/Module/Transcription 日志策略及执行策略 `.reg`）。全程不启动 PowerShell/`cmd dir` 子进程，注册表只读不 `reg load`。管理员实机复核（2026-12-21，strict，仅本批 12 项，19.6 s）：1,485/1,485 `collected`、0 failed、0 skipped、0 NA，`errors.jsonl` 0 字节，`manifest.jsonl` 1,485 条全部可解析。分项：Prefetch 393、Amcache.hve 25,690,112 B（魔数 `regf` 正确）、Startup 2、快捷方式 197、WER 437、SetupLogs 288、GPO 2、PowerShell 121、hosts 758 B、System32 隐藏 11 / Fonts 555；shellex handler 184 个，验签候选 125 个（71 Valid、33 未签名/目录签名、1 BadDigest、20 未展开路径——后者已修复 `com_paths` 环境变量展开与双反斜杠归一化）。**`fidelity.vss_stable` 实测**：`copied=8 failed=0 all_deleted_verified=True residual=[]`，成功拷出此前 `RegSaveKeyExW`/`reg.exe` 因 ACL 无法读取的 **`C:\Windows\System32\config\SECURITY`（65,536 B）**，以及 `SYSTEM`（31.2 MB）、`SAM`、`SOFTWARE`（1.02 GiB）、`DEFAULT`、WMI `OBJECTS.DATA`（28.4 MB）、`Amcache.hve`（25.7 MB）、`SRUDB.dat`（118.9 MB），快照删除校验通过、零残留。已知缺口：Server GPO 与多用户现场待验证。

> **P6 协议持久化、Office、MRU 与应用扩展第二批已接入（2026-12-21）**：严格档 4 项——`persistence.protocol`（关键文件关联、多用户 `FileExts\UserChoice`、ShellExecuteHooks、URL 协议处理器、原生解码 Winsock LSP/NSP `PackedCatalogItem`、LSA SSP/AP、SecurityProviders、netsh helper → `Persistence\protocol.jsonl`/`.txt` + `protocol_WinSock2.reg`/`protocol_NetSh.reg`）、`persistence.office`（AddIns/Templates/QuickStyles/Word STARTUP/Excel XLSTART/Outlook/LocalOffice 与各版本 Office 加载项、Security、Trusted Locations → `Office\` + `office.jsonl` + `.reg`，排除 OST/PST/OfficeFileCache）、`execution.mru`（TypedPaths、WordWheelQuery、RunMRU、RecentDocs、ComDlg32、Office File/Place MRU、Wordpad、WinRAR/7-Zip/Bandizip、Notepad TabState → `Execution\mru.jsonl`/`.txt` + `mru_<scope>.reg`，二进制 MRU 尽量解码为可读 UTF-16 字符串）、`execution.app_caches` 之外的 `execution.media_archive`（可选：WMP/Acrobat/Foxit/Photos/SumatraPDF/Notepad/Bandizip → `Execution\media_archive\`）。可选默认关 6 项——`execution.ide_git`（VSCode/JetBrains/Visual Studio/Git/npm/pip/Maven/Gradle/GitHub Desktop → `Execution\ide_git\`）、`execution.docker_vm_db`（Docker/VMware/VirtualBox/HeidiSQL/DBeaver/Redis/Mongo/Navicat/SSMS + WSL Lxss `.reg` → `Execution\docker_vm_db\`，排除 `.vhdx/.vmdk/.vdi` 虚拟磁盘）、`persistence.wsl_containers`（WSL Lxss 与 `ext4.vhdx` 元数据、`.wslconfig`、`C:\ProgramData\Docker\windowsfilter` 顶层容器 ID、VirtualBox `.vbox`、VMware `.vmx`、Hyper-V VM XML → `Persistence\wsl_containers\wsl_containers.jsonl`）、`fidelity.ntfs_meta`（原生 `FindFirstStreamW` 枚举常用目录 ADS 并导出 ≤16 MiB 非空流至 `ntfs_meta\ads\`；原生 `GetNamedSecurityInfoW` + `ConvertSecurityDescriptorToStringSecurityDescriptorW` 导出 SDDL 并标记 `BroadWrite`/`DenyACE`；每根 3000 文件、总 15000 上限，不扫全盘；输出 `ntfs_meta.jsonl`/`ads_inventory.csv`/`acl_sddl.csv`）、`fidelity.bsod`（`Windows\MEMORY.DMP`、`Minidump`、各用户 `CrashDumps` 全量不截断拷贝 → `BSOD_DUMP\`，T-XL、C 类不在目标机哈希）、`execution.app_caches`（iconcache/thumbcache/Windows Caches/WMP `*.wmdb`/`FNTCACHE.DAT`/`FontCache` → `Execution\caches\`）。全部只读注册表与配置文件，不启动外部进程、不 `reg load`。编译验证：`cargo check --workspace` 与 `cargo build --release` 均 0 warning；单测未在本地运行（360 拦截调试测试 exe）。管理员首轮实跑（2026-12-21，`out-p6b-admin`，12.2 s）：2,453 collected、0 skipped、11 failed（全部为 0 字节误报/覆盖写），ADS 与 SDDL 原生 FFI 实跑成功（扫描 6,802 个文件，导出 54 个 `Zone.Identifier` MOTW 流，`ReferrerUrl`/`HostUrl` 完整；SDDL 导出正常），`fidelity.bsod` 全量拷出 3.8 GiB 转储（含 `MEMORY.DMP` 3.4 GiB，C 类未在目标机哈希）。首轮暴露并已修复 6 处问题：① `execution.mru` 循环内用同一文件名反复覆盖导出 `.reg`，改为经 `ctx.job_dir` 分片导出后合并为单文件（每用户 hive 仅登记 1 个 artifact）；② `persistence.wsl_containers` 空记录时仍登记 0 字节 `wsl_containers.jsonl`（同步修复 `execution.mru`/`persistence.office`/`execution.media_archive` 空 JSONL 登记）；③ 调度器 `attach_collector_caps` 未传入 CLI `--only`/`--skip`，导致被 `--only` 强制启用的可选采集器在 `summary.json` 中误报 `NOT_APPLICABLE`；④ `summary.json` 的 collector `status`/`error_count` 原先只读预检能力矩阵且错误计数恒为 0，现按实际 manifest 记录计算（有失败记 `DEGRADED`、全 NA 记 `NOT_APPLICABLE`、正常记 `AVAILABLE`）；⑤ `persistence.office` 排除 `AppData\Local\Microsoft\Office` 下的 Click-to-Run 遥测/UI 缓存（首轮 2,002 个 XML/PNG 噪声），并为 Security/Trusted Locations 补导 `.reg`；⑥ `execution.docker_vm_db` 排除 DBeaver `drivers/maven-central` JDBC 驱动 jar（首轮 203 MB）与 Navicat `id_cache.db` 元数据缓存，保留 `data-sources.json` 等连接配置，单根上限收紧为 1000 文件 / 32 MiB；另裁掉 SDDL 末尾多余 `\0`。管理员复测（2026-12-21 09:51，`out-p6b-admin2`，5.0 s）：381/381 `collected`、0 failed、0 skipped、0 NA，`errors.jsonl` 0 字节，10 个采集器全部 `AVAILABLE` 且 `error_count=0`；Office 降至 192 个产物（7.5 MB），`docker_vm_db` 降至 15 个产物，`mru_HKU_*.reg` 合并为 356 KB 完整 UTF-16LE `.reg`。

> **P7 全盘清单、原始 NTFS 元数据与补充可选项已接入（2026-12-21，累计 86 项）**：P7 共 13 项——`inventory.volumes`（标配：盘符 + 挂载点/GUID 卷、真实簇/扇区大小、`FSCTL_QUERY_USN_JOURNAL`、`FSCTL_GET_NTFS_VOLUME_DATA`、物理盘映射 → `volumes.jsonl` + `inventory\inventory_method.json`，并回填能力矩阵的卷/USN/原始卷字段）、`inventory.disks`（严格：`\\.\PhysicalDriveN` 只读 IOCTL 几何/GPT/MBR、`STORAGE_DEVICE_DESCRIPTOR` 型号/序列号/总线/TRIM、ATA SMART 属性与坏道/重分配/待映射告警 → `disks.jsonl` + `inventory\disks.csv`）、`inventory.usn`（标配：`FSCTL_ENUM_USN_DATA` 1 MiB 分块流式枚举，FRN→路径重建对日志窗口内无变更的祖先目录用 `OpenFileByIdW` 补全、已删除目录标记 `<deleted_or_unlinked_FRN>`；输出 `usn_journal_<vol>.csv`、`inventory\usn_<vol>.jsonl` 与 `usn_deletions_<vol>.csv` 删除痕迹；无 journal/ReFS/exFAT 固定卷自动回退递归并写 `usn_method_result.json`）、`inventory.recursive`（默认关/回退：`FindFirstFileExW` + `FindExInfoBasic` + `\\?\` 长路径迭代遍历，不跟随重解析点/符号链接 → `inventory_recursive_<vol>.csv` + `inventory\recursive_<vol>.jsonl`）、`filesystem.motw_ads`（严格：用户热点目录优先 + 固定 NTFS 卷每卷 25 万文件封顶扫描 `Zone.Identifier`，导出流内容并解析 `ZoneId`/`ReferrerUrl`/`HostUrl` → `inventory\motw.csv`/`.jsonl` + `inventory\motw\`）。可选默认关 8 项——`inventory.mft`（原生 `ntfs_raw` USA 修复 + runlist 直读原始卷提取 `$MFT`，无需 RawCopy → `MFT.bin` / `inventory\mft\MFT_<vol>.bin`，校验 `FILE` 魔数，C 类不哈希）、`filesystem.raw_meta`（`$LogFile`/`$Bitmap`/`$Secure:$SDS`/`$AttrDef`/`$UpCase`/`$Extend\$ObjId`/`$Reparse`/`$UsnJrnl:$Max` → `inventory\raw_meta\`）、`filesystem.pagefile_hiberfil`（用 `FILE_READ_ATTRIBUTES` 取锁定文件 FRN 后原始卷拷贝 `pagefile.sys`/`swapfile.sys`/`hiberfil.sys` → `Memory\`）、`inventory.everything`（`es.exe` 运行实例快路径 → `Everything-x64.exe -instance WinInfoSC` 回退，轮询导出替代盲等，结束自动 `-exit` 并清理 `%APPDATA%\Everything\*WinInfoSC*`，校验 `Filename,` 头 → `everything.efu`）、`filesystem.windows_old`（`Windows.old`/`$Windows.~BT`/`$Windows.~WS` 定向拷 hives/evtx/Prefetch/Panther/setupapi/PSReadline/NTUSER，排除 WinSxS → `WindowsOld\`）、`filesystem.package_cache`（WinSxS/DriverStore/servicing Packages/Installer 清单 + `.manifest`/`.mum`/`.inf` 小元数据 → `PackageCache\`）、`filesystem.vol_caches`（Search `GatherLogs`/`Projects`/`Config`、`ProgramData\Microsoft\Windows\Caches`、跨卷 `Thumbs.db`/`ehthumbs.db`，迭代遍历每 256 项检查取消与磁盘安全线 → `Caches\`）、`filesystem.memory_dump`（拷出现有 `LiveKernelReports\*.dmp` 与完整 `MEMORY.DMP`；只读工具不加载第三方内核驱动 → `Memory\`）。补充可选项 2 项——`browser.domestic`（360 安全/极速、搜狗、QQ、UC、猎豹、傲游、2345、华为、夸克浏览器，自动识别 `User Data` 或根目录布局，复用 Chromium 规则含 `Local State`/Cookies/Login Data/WAL/扩展，排除缓存 → `Browser_<vendor>\` + `Browser_domestic\domestic_browsers.jsonl`）、`security.windows_hello`（只读枚举 `Ngc\<SID>\` 密钥/保护器文件元数据与 SDDL，**绝不导出私钥内容**；只读导出 CredentialProviders/PassportForWork/WinBio/WbioSrvc 注册表 → `Security\windows_hello\`）。另修复：`quick` 档位门控补传 `Phase`，现在严格只跑 P1 标配项；`finalize` 支持 `partial` 标签落盘。编译验证：`cargo check --workspace` 与 `cargo build --release` 均 0 warning。首轮实跑（2026-12-21，`out-p7-admin`）已验证国产浏览器（360se）、Windows Hello NGC 元数据+SDDL、MOTW 导出与 NVMe 信息；首轮发现并修复 6 处问题：`ntfs_raw` 写满 `allocated_size` 误判截断、已 `--ack-disk-low` 确认后运行中仍按 10% 线提前停（改为确认后仅守 2 GiB 硬底线）、`FSCTL_ENUM_USN_DATA` 不返回时间戳/原因（拆为 `ENUM` 全卷清单 + `FSCTL_READ_USN_JOURNAL` 真实变更/删除/改名事件 `usn_changes_<vol>.csv`/`.jsonl`）、根 FRN 低 48 位为 5 的识别、`DISK_GEOMETRY_EX.DiskSize` 偏移修正与 `IOCTL_DISK_GET_DRIVE_LAYOUT_EX` 分区查询、`package_cache` 清单化避免刷上万条小 manifest。复测（`out-p7-admin2`，85 s，0 失败）确认 `MFT.bin`（魔数 `FILE`）、26 个 raw_meta 元文件、NVMe 容量/GPT 分区数与真实 USN 变更日志正常；进一步对比原始 `MFT.bin` 发现 `FSCTL_ENUM_USN_DATA` 在 `$MFT` 位图空闲区会提前结束（C 盘仅返回 18.2 万条，真实在用记录约 95 万条），已将 NTFS 默认清单升级为**原始 `$MFT` 流式扫描**（扁平数组+字符串池，约 50 MB 内存/百万条，TB 盘适用），输出全量现存与未复用已删记录、文件大小与四个 `$STANDARD_INFORMATION` 时间戳，叠加 `FSCTL_READ_USN_JOURNAL` 变更事件（`out-p7-usn3` 14.7 s 跑完三卷、0 失败，`explorer.exe`/`HOSTS` 完整收录）。

> **P1 剩余 6 项已接入（2026-12-21，累计 92 项）**：`volatile.time_sync`（严格档：只读 `w32tm.exe` status/configuration/source/peers/monitor + W32Time 注册表与时区 → `w32tm.txt`、`time_sync.jsonl`）、`volatile.vss`（标配：原生 `IVssBackupComponents::Query` 只读列出现有快照，**不创建/删除快照** + `vssadmin list shadowstorage` → `vss_snapshots.jsonl`、`vssadmin.txt`）、`volatile.bits`（标配：原生 BITS COM `EnumJobs` → Job → `EnumFiles` 只读枚举，不调用挂起/恢复/取消/完成 → `bits_jobs.jsonl`、`bits_files.csv`、`bitsadmin.txt`）、`volatile.wmi_subscriptions`（标配：原生 `IWbemLocator`/`IWbemServices::ExecQuery` 查询 `ROOT\CIMV2` 的 `__EventFilter`、`CommandLineEventConsumer`、`ActiveScriptEventConsumer`、`LogFileEventConsumer`、`SMTPEventConsumer`、`__FilterToConsumerBinding` → `wmi_subscriptions.jsonl`/`.txt`）、`volatile.process_tree`（严格档、关键项不可跳过：进程树 + 加载模块 + 令牌完整性级别/提升状态 + 句柄数 + 镜像与第三方 DLL SHA-256 + 启发标记（Office/脚本/浏览器拉起命令行、系统二进制在 Windows 目录外、镜像已删除仍在运行等）→ `ProcessTree.json`、`process_tree.jsonl`、`ProcessModules.csv`、`Dll.csv`）、`volatile.etw_network`（严格档：原生 ETW 实时+`.etl` 会话，监控 Kernel-Network/TCPIP/DNS-Client/Winsock-AFD/Kernel-Process，默认 90 s、上限 300 s、`.etl` 1 GiB 上限、JSONL 20 万条上限，RAII 守卫确保超时/取消也停止并关闭会话 → `etw_network.etl`、`etw_network_events.jsonl`、`etw_status.txt`）。`cargo check --workspace` 与 `cargo build --release` 均 0 warning。首轮实跑（`out-p1-admin`，10.7 s）：`process_tree`（303 进程、2,355 DLL、56 镜像哈希、13 启发标记）、`time_sync`、`vss`、`bits` 成功，确认无残留进程/服务/ETW 会话；首轮修复 3 处：ETW `Wnode.Guid` 非空校验（解决 `StartTraceW` 87）、WMI 改用实测可用的 `SWbemLocator` + `IDispatch::Invoke`（解决 `IWbemLocator` `E_NOINTERFACE`，且 COM 失败不再静默报 `AVAILABLE`）、`time_sync` 兼容中文 `w32tm` 字段名。3 项复测待执行。后续复测确认 `time_sync`/`wmi_subscriptions` 正常；`etw_network` 手写实时回调 FFI 出现堆损坏（WER `0xc0000374`）后，已改用 Windows 原生 `logman.exe` + `tracerpt.exe`（90 s 抓包 + `.etl` 解码 XML + summary，保留 1 GiB `.etl` 上限、自动清理历史 `WinInfoSC_ETW_*` 残留会话），管理员实跑 90.1 s 抓包（113 MB `.etl`，`EventsLost=0`）、7.8 s 解码出 251 MB 合法 XML，无进程/会话残留。

> **P9 打包归档与校验已实机验证通过（2026-12-21，设计 v1.0）**：新增独立 `wininfosc-archive` crate（纯 Rust、零外部依赖）——`--zip` 或 `strict` 默认在输出根**同级**生成 `Forensic_<IP>_<host>.zip`（碰撞自动 `_01.zip`）：① 打包前回写 `manifest.jsonl` 的 `in_archive`/`zip_entry`，复查磁盘安全线（不足跳过并标 `DISK_LOW`）；② 纯 Rust 流式 Zip64（UTF-8 文件名、Zip64 数据描述符与 EOCD，支持 >4 GiB / >65535 条目；文本/hive/MFT/日志走 LZ77+固定哈夫曼 deflate，`.evtx`/`.etl`/`.dmp`/`.zip`/图片等已压缩格式自动 store）；③ 写完 `.zip.partial` 并 `sync_all` 后原子改名，立即做 Zip64 + archive SHA-256 + 逐条 CRC32 + manifest 100% closure 对账，最后写出 `custody.json`（输出根内 + zip 同名 `.custody.json` 边车各一份，含运行/主机/归档指纹/逐文件 CRC32 与 SHA-256/closure/根哈希/跳过项说明）；④ 打包或校验失败记 `ARCHIVE_ERROR`、退出码 5，绝不删除证据目录。校验命令：`wininfosc verify <archive.zip>`（快速校验 Zip64 + custody + 逐条 CRC32 + closure）与 `wininfosc verify <archive.zip> --deep`（流式解压逐文件重算 SHA-256 并核对 manifest/errors/log 根哈希，O(64 KiB) 内存，不在分析机临时目录留下明文证据）。样本多哈希：`wininfosc --hash-file <样本路径>` 单遍计算 MD5 / SHA-1 / SHA-256，输出 JSON 并写入 `<样本>.hashes.json`。`cargo check --workspace --all-targets` 与 `cargo build --release` 均 0 warning。另完成跨机器可移植性审计：静态依赖仅 12 个系统核心 DLL，清除 3 处路径硬编码，修正 UNC 共享输出空间检测。

---

## 1. 产品定位与边界

WinInfoSC 是一个 Windows 应急响应信息采集器，定位是**通用采集**：在目标机上按采集顺序读取原始 artifact，并同时产出三类结果：

- 原始二进制（hive、evtx、ESE 数据库、ETL、MFT 等）；
- 人可直接查看的文本/表格（`.reg`、`.txt`、`.csv`、`.jsonl`、EFU 等）；
- 机器可解析的 `manifest.jsonl` / `errors.jsonl` / `summary.json`。

它的核心边界是「只采集原始 artifact」：

- 采集端不负责解读、解析、解密、判定或生成结论。Prefetch/Amcache/SRUM/UAL/ShellBags/JumpList/MFT/EVTX 等的解析、DPAPI 解密、SAM 哈希提取、BitLocker 解锁、浏览器密码破解、样本分析、IOC 比对、时间线结论，均放在分析机或后续流程完成。
- 采集端默认只读目标系统，不修改注册表、不启停服务、不清理或删除文件；写入仅限输出目录和临时目录。
- 默认离线运行，不联网、不上传。平台上传是可选扩展，默认关闭。
- 输出在**同一遍采集**中生成，不会对证据目录做第二次遍历，避免二次读取破坏或改变原始状态。

需要管理员权限。部分采集项还需要 `SeBackupPrivilege`（原始 hive、事件日志等）或 `SeDebugPrivilege`（进程模块/DLL、LSA 相关），以及 ETW 权限。权限不足时，工具会把对应项降级或跳过，并写入能力矩阵、`errors.jsonl` 和 `summary.json`，不会静默失败。

---

## 2. 快速开始

### 2.1 运行要求

- 操作系统：**两个 Rust 构建族**。`win10+` 族支持 Windows 10 / 11 / Server 2016、2019、2022（NT 10.0 及以上）；`win7` 族支持 Windows 7 SP1、Server 2008 R2、Server 2012 / 2012 R2（NT 6.1–9.x，x64 已本地验证，x86 待定）。Windows Server 2008（非 R2，NT 6.0）、XP / Server 2003 由瘦启动器转入 legacy bat，使用旧脚本流程；x86 主机在补 32 位导入库前也暂走 legacy bat。
- 架构：使用与系统匹配的 x64 或 x86 版本。
- 权限：以管理员身份运行。
- 磁盘：输出目录所在卷需有足够空间。严格档会同时产生证据目录、归档 zip（默认开启）和诊断包，请预留至少数倍于预计采集量的空间；具体空间由 GUI 显示。打开工具时会自动检测输出卷剩余空间，低于 `max(10%, 2 GB)` 会提前告知并要求确认；运行中跌破该安全线会停止启动新采集并收尾。
- 网络：不需要。默认无任何外联。
- 运行环境：建议直接解压到本地硬盘运行。避免在只读介质、网络驱动器或路径含大量特殊字符的位置运行。

### 2.2 GUI 操作步骤

发布包内含两个可执行文件：`wininfosc-gui.exe`（原生 Win32 图形界面，双击启动、无控制台黑框，支持 Win7 SP1 / Server 2008 R2 及以上）与 `wininfosc.exe`（控制台 CLI，供脚本与 `cmd` 一键采集）。两者共用同一调度器、能力矩阵和全部 92 项采集器，输出契约完全一致。

1. 直接双击 `WinInfoSC.bat`（自动拉起 `wininfosc-gui.exe`）或双击 `wininfosc-gui.exe`。**GUI 默认按当前启动权限安静运行，绝不自动弹 UAC 提权框**；现场常规做法是退出杀软后以管理员权限运行。若非管理员权限启动，右下角状态栏会多一个「以管理员身份重启」小按钮，用户需要时手动点击才走系统原生 UAC（`ShellExecuteW("runas")`）；不点则始终按普通权限采集，受限项降级为 N/A。页眉显示 YMH 黑猫印章 Logo、当前主机名、权限状态与输出卷剩余空间。
2. 左侧选择档位：`严格档 Strict` / `标准档 Standard`（默认）/ `快速分诊 Quick` / `精简 Lite`；手动调整勾选后即为自定义集合。切换档位会同步更新右侧默认勾选与「打包 Zip64 + custody.json」默认值（严格档默认勾选）。
3. 右侧勾选树列出全部 92 项采集器及本机能力状态（可用 / 需管理员权限 / 受限），支持按 P1~P7 阶段筛选、按 ID 或名称搜索、全选、全不选、按档位重置。
4. 左侧「输出与打包」设置输出根目录（默认为 exe 同目录），勾选是否生成 `Forensic_<IP>_<hostname>.zip` + `custody.json`，以及「无人值守：超时自动跳过」。
5. 「高级策略」可覆盖 VSS（随档位/on/off/auto）、Temp（顶层+上限/全量/仅清单）、日志（随档位/全量/预算/仅清单）、超时处置（跳过/中止/重试一次）与 IIS/DB >2 GiB 强拷。
6. 点击「开始采集」：若输出卷低于安全线 `max(10%, 2 GiB)`，先弹窗显示剩余量与安全线，由用户选择继续或取消。运行中显示总进度、当前 job、总耗时/当前耗时/阈值与实时日志；可点「中止采集」安全收尾。
7. 运行中某 job 到达超时阈值且未勾选无人值守时，弹窗提供三选一：`[是] 跳过该采集项`、`[否] 再等 5 分钟`、`[取消] 中止整个采集`。运行中磁盘跌破安全线时弹窗选择继续或停止收尾（`DISK_LOW`）。
8. 结束后弹出摘要（退出码、耗时、成功/失败 job 数），可直接打开输出目录。底部工具栏还提供：`清空日志`、`打开输出目录`、`校验归档…`（选择 zip 流式深度校验）、`样本哈希…`（单遍 MD5/SHA-1/SHA-256 并写 `.hashes.json`）、`关于 YMH`。

### 2.3 CLI 与脚本模式

CLI 与 GUI 共用同一套配置模型和采集器，适合无人值守、批量执行或嵌入现有脚本。示例（输出目录参数以 `wininfosc --help` 为准，默认写在工具包目录）：

- 标准采集：`wininfosc --profile standard`
- 严格采集：`wininfosc --profile strict`
- 严格采集但跳过 ETW：`wininfosc --profile strict --skip volatile.etw_network`
- 仅采集指定项：`wininfosc --profile custom --only volatile.process_tree,registry.hives,eventlog.evtx`
- 查看本机能力矩阵后退出：`wininfosc --capabilities`
- 严格采集并强制打包：`wininfosc --profile strict --zip`
- 对指定样本文件做多哈希：`wininfosc --hash-file <样本路径>`
- 校验归档：`wininfosc verify <Forensic_xxx.zip> --deep`
- 无人值守（不弹超时窗，按策略执行）：`wininfosc --profile strict --no-interactive`
- 严格档关闭 VSS 快照：`wininfosc --profile strict --vss off`
- 标准档启用 VSS 回补（关键项读不到时才建快照）：`wininfosc --profile standard --vss auto`
- 日志全拷（strict 默认）：`wininfosc --profile strict --logs full`
- 日志只出清单不拷贝：`wininfosc --profile standard --logs inventory`
- IIS/DB/第三方日志超 2 GiB 强制整目录拷贝：`wininfosc --profile standard --logs budget --copy-logs`
- Temp 递归全拷（默认只取顶层+上限）：`wininfosc --profile standard --temp full`

脚本使用时建议固定 `--profile` 和 `--skip`/`--only`，并在运行后检查退出码与 `summary.json`；不要只依赖 GUI 弹窗。

### 2.4 瘦启动器与 legacy 模式

发布包根目录提供**两个独立分工的 bat**（均为 GBK + CRLF）：

- **`WinInfoSC.bat`：启动器**。负责把现场操作导向 GUI 或 Rust CLI，并在老系统/缺 exe 时自动回退到 `WinInfoSC-Legacy.bat`。
- **`WinInfoSC-Legacy.bat`：纯原生采集脚本（兜底采集 bat）**。面向老旧系统（XP/2003/Server 2008 非 R2）与极端环境（安全模式缺 DLL、PowerShell 被拦截/缺失、exe 被策略禁止运行）的纯原生兜底采集，**不依赖任何 exe 或 PowerShell 即可完成基础信息采集**，保证失败命令记日志后继续、绝不中途整体中止。它以原 831 行脚本为底（`reg`/`tasklist`/`net`/`ipconfig`/`netstat`/`sc`/`schtasks`/`netsh`/`driverquery`/`systeminfo`/`xcopy`/`regedit /e` 等系统原生命令为主，`call :fail` 统一记错继续），仅做 4 处极端环境加固：
  1. `:fp` 采集足迹改用原生 `%DATE% %TIME%`，不再每条记录起一次 PowerShell（避免上百次 PowerShell 进程在被拦截环境下拖慢或报错）；
  2. 修复 `for /f` 中 `2^>nul` 导致的“系统找不到指定的路径”刷屏；
  3. 输出目录同名时自动追加时分秒后缀（`Forensic_<IP>_<机器名>_HH-MM-SS`），避免新旧证据混写；
  4. `-Hash` 严格哈希改用原生 `certutil -hashfile` 计算 SHA-256（不依赖 PowerShell/.NET），非管理员退出改为 `exit /b 1` 不误关宿主窗口。
  - Everything/`es.exe`、`RawCopy`、`collect_ext.ps1` 存在时才用，缺失自动跳过并留痕，不影响原生主干采集。

注意：bat 文件不能经由类 Bash 环境以 heredoc 方式生成——`/nul` 会被误转换为 `/dev/null` 导致重定向失败（曾因此掉入 legacy 分支），发布脚本统一用构建工具写入。

- **双击运行（无参数）**：直接按系统版本定位并启动 `wininfosc-gui.exe`（不使用任何提权脚本，也不会自动弹 UAC）。普通权限启动时由用户自行决定是否点右下角「以管理员身份重启」按钮（原生 Win32 `ShellExecuteW("runas")`）；不点则按当前权限运行。找不到 GUI 时回退执行 CLI 标准档（需已提升权限）。
- **带参数运行**：视为脚本模式，**不做自动提权**（避免参数二次转义出错），直接转发给 `wininfosc.exe`（控制台等待并透传退出码 0/1/2/3/4/5）；未提升时打印明确提示并以退出码 1 结束。兼容旧参数：`/lite` → `--profile lite`，`/quick` → `--profile quick`，`/strict` 或 `-Hash` / `--hash` → `--profile strict`；显式加 `--legacy` 或 `/legacy` 可直接进入旧批处理。
- **版本与架构分流**：全部使用原生命令——`reg query` 读取内核启动时写入的 `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion`（Win10+ 读 `CurrentMajorVersionNumber`/`CurrentMinorVersionNumber` 并用 `set /a` 转换十六进制；NT 6.x 读 `CurrentVersion`），不读 `ProductName`、不调 PowerShell `Add-Type`（避免被 360 等 HIPS 拦截）、不依赖 WMI；启动时把 `%SYSTEMROOT%\system32` 前置进 PATH 以容忍应急环境的残缺 PATH；`cacls.exe` 缺失（Server Core / 精简 PE）时警告并跳过管理员自检。安全模式 / Server Core 同样可用。
  - NT ≥10.0（Windows 10 / 11、Server 2016/2019/2022）：启动 `win10+` 族 Rust exe。
  - NT 6.1–9.x（Windows 7 SP1、Server 2008 R2、Server 2012 / 2012 R2）：启动 `win7` 族 Rust exe（当前仅 x64，x86 待定）；只查 `bin\win7\` 与 `win7\` 发布布局，**不会**误用 `win10+` 构建；找不到时明确提示并回退 legacy bat。
  - NT ≤6.0（Windows Server 2008 非 R2、XP、Server 2003）或 x86 主机（32 位导入库补齐前）、或**同目录找不到 Rust exe 时**：自动调用根目录的 `WinInfoSC-Legacy.bat` 进行纯原生采集。手动加 `--legacy` 或 `/legacy` 也可直接进入它。
  - 二进制查找顺序：`bin\<族>\wininfosc.exe` → `<族>\wininfosc.exe` → 包根目录（仅 win10+ 族）→ 开发目录 `target\release\`（仅 win10+ 族）。`es.exe` / `Everything-*.exe` 需与所选 exe 同目录。

Rust exe 被直接双击启动时也会自检 NT 版本：`win10+` 族低于 10.0、`win7` 族低于 6.1 会明确提示并退出，避免绕过启动器。`win7` 族使用 `x86_64-win7-windows-gnu` Tier 3 nightly `-Z build-std` 构建（x64 已本地验证，x86 待定）；若构建链不可用则 6.1–9.x 回退 legacy bat，不影响 `win10+` 族发布。

如果系统缺少某个 DLL，工具会禁用对应采集器并记录原因，不会因为单个依赖缺失而整体无法启动。

#### 发布包自动打包（构建/分发方使用）

在开发机上运行根目录的 `pack-release.bat`（无需管理员权限），或直接执行：

```bat
cargo build --release
target\release\wininfosc-pack.exe --family win10+ --no-build
```

- 产出：`dist\WinInfoSC_<version>_x64.zip` 与 `dist\SHA256SUMS.txt`（`<zip 的 SHA-256>`，可用 `sha256sum -c SHA256SUMS.txt` 校验）。
- 包内结构（顶层目录 `WinInfoSC_<version>_x64\`）：`WinInfoSC.bat`（GBK+CRLF 启动器）、`WinInfoSC-Legacy.bat`（纯原生兜底采集 bat）、`wininfosc.exe`（CLI）、`wininfosc-gui.exe`（GUI）、`es.exe`/`Everything-x64.exe`/`Everything-x86.exe`（若存在，与 exe 同目录供 `inventory.everything` 与人工复核使用）、`collect_ext.ps1`（保留 UTF-8 BOM）、`使用说明.txt`（面向现场人员的记事本可读版教程，UTF-8 BOM）、`README.md`（新版快速上手）、`USAGE.md`（全量手册）、`assets\logo-cat.ico`/`logo-cat.png`、`build-info.json`、包内 `SHA256SUMS.txt`。
- 打包器内置强校验：两个 bat 均做严格 GBK 可解码 + 全 CRLF 校验（拒绝 `/dev/null` 污染与 bare LF），兜底脚本主体结构标记齐全，PS1 BOM 在位，拒绝混入证据/测试产物；zip 写完自动逐条解压核对 SHA-256 后才生成外部清单。
- 注意：打包前请关闭正在运行的 `wininfosc-gui.exe` 窗口（Windows 会锁定运行中的 exe，导致链接器报 `拒绝访问`）。打 win7 族包使用 `target\release\wininfosc-pack.exe --family win7`（通过 `E:\wininfosc\rustenv\build-win7-gnu.sh` 构建）。

### 2.5 输出位置

默认输出根目录在工具包目录下，命名为 `Forensic_<IP>_<hostname>\`。启用时间戳命名时（`--naming timestamp`）为 `Forensic_<IP>_<hostname>_<YYYYMMDD-HHMMSS>\`。归档 zip 默认放在输出根目录同级，避免归档把自己包含进去。诊断包 `diagnostics.zip` 也放在输出根目录同级或 GUI 指定位置，不进入证据归档的 closure。

---

## 3. 档位与采集范围

### 3.1 档位总览

| 档位 | 定位 | 采集范围 | 默认打包 | 哈希 |
|---|---|---|---|---|
| `standard` | 标准档，日常一线首选 | 旧脚本原有采集域，即 v0.7 第 4 节中标注「标配」的项目 | 关 | A 类内联 SHA-256；B 类默认 deferred；C 类不算 |
| `strict` | 严格档，深度响应/疑似失陷 | `standard` 全部 + 所有标注「严格」的项目 + 第 8.1 节 P0 扩展项；详见第 4 节 | 开 | 同上；严格档可把 B 类改为内联，GUI/CLI 显示预计耗时并允许超时跳过；生成证据根哈希 |
| `quick` | 快速分诊 | P1 易失快照全部标配项（`volatile.system`/`processes`/`network`/`sessions_accounts`/`services`/`drivers`/`tasks`/`wmi_subscriptions`/`defender`/`bits`/`vss`/`audit`）+ P9 收尾；不含注册表、事件日志、ESE、浏览器、全盘清单 | 关 | 同默认策略 |
| `lite` | 精简档，对应旧 `/lite` | `standard` 去掉重项：Everything、原始 `$MFT`、完整 `.reg`、内存 dump、`Windows.old`、包缓存、卷缓存；其余 `standard` 项保留 | 关 | 同默认策略 |
| `custom` | 自定义 | 完全按 GUI 勾选树或 `--only`/`--skip` 决定 | 按配置 | 按配置 |

说明：五个档位是**同一个 exe 内的预置 profile**，GUI 在档位下拉框选择，CLI 用 `--profile quick|lite|standard|strict|custom`；不提供 `quick.exe`/`lite.exe` 或独立命令行工具。profile 只是预置勾选集合，仍可用 `--only`/`--skip` 或 GUI 勾选树微调；逐项清单已冻结，见设计文档 4.12。

### 3.2 `standard` 包含什么

`standard` 保留旧脚本的采集域，按阶段包括：

- P1 易失快照：系统与补丁、进程/命令行/父进程、网络配置与连接、登录会话与本地账户、服务、驱动、计划任务、WMI 订阅、Defender、BITS、VSS、审计策略。
- P2 注册表：SAM/SECURITY/SYSTEM/SOFTWARE/DEFAULT、每用户 `NTUSER.DAT`/`UsrClass.dat`、`Amcache.hve` 等原始 hive；同时产出定向 `.reg` 文本和 `registry.jsonl`。
- P3 事件日志：`winevt\Logs\*.evtx`、NT5 `.evt`、防火墙日志、netlogon、IIS/DB 发现+清单+可选拷贝、第三方安全产品日志。evtx/IIS/DB 一律整文件拷贝不截断；`standard` 日志预算 `min(4 GiB, 可用空间 50%)`，超预算转清单（`LOG_BUDGET`），`strict` 默认无总量上限。
- P4 ESE 数据库：`SRUDB.dat`、`Windows.edb`、UAL、`WebCacheV01.dat`。
- P5 用户/浏览器/凭据/回收站：Chrome/Edge/Firefox/IE 全 profile、Recent/JumpList、PowerShell 历史、SSH、RDP、ActivitiesCache、Recall（Win11）、CredStore、Temp（默认顶层+256 MiB/2000 上限，嵌套只记清单）、DPAPI 主密钥、Vault、回收站 `$I`/`$R`、远程访问工具。
- P6 执行痕迹：Prefetch、Amcache、启动目录、hosts、System32/Fonts 列表、签名与 shellex 对账。
- P7 文件系统清单：`volumes.jsonl`、USN 全盘清单（默认）、无 journal/ReFS 时的递归枚举回退。
- P9 收尾：schema 校验、兼容投影、summary、可选打包、诊断包、临时文件清理。

Everything EFU、原始 `$MFT`、完整 `.reg`、内存 dump 等重项在 `standard` 中默认关闭，可手动勾选。

### 3.3 `strict` 包含什么

`strict` = `standard` 全部 + v0.7 中所有标注「严格」的采集器 + 第 8.1 节 P0 扩展项 + 严格档哈希/打包/根哈希策略。第 4 节逐项说明。严格档默认包含 `fidelity.lnk` 和 `fidelity.vss_stable`（VSS 快照稳定采集，会创建/删除卷影快照）；`fidelity.ntfs_meta`（ADS/ACL）为可选项，需显式勾选。

### 3.4 采集顺序

工具按易失性从高到低执行：P1 易失快照 → P2 注册表 → P3 事件日志 → P4 ESE → P5 用户/浏览器/凭据 → P6 执行痕迹与持久化 → P7 文件系统清单 → P8 离线（如需要）→ P9 收尾。严格档的 P1 扩展项（进程树、ETW、时间同步）同样先于任何建索引/全盘枚举动作，避免 order of volatility 被破坏。

---

## 4. 严格档采集项说明

本节是本文的重点。`strict` 在 `standard` 的基础上增加以下项目。每一项都写明：采什么、为什么采、输出在哪里、需要什么权限、属于哪个超时档、能否跳过、哈希分级，以及使用注意。

超时档含义：`T-S` 默认 30 s/上限 60 s；`T-M` 默认 120 s/上限 300 s；`T-L` 默认 600 s/上限 1800 s；`T-XL` 默认 1800 s/上限 3600 s。ETW 例外：默认监控 90 s，上限 300 s。所有阈值均可在 GUI 高级页或 CLI 覆盖；到阈值后 GUI 弹窗，CLI 默认 `skip`。

### 4.1 P1 易失快照扩展

| 采集项 | 采什么 | 为什么 | 输出 | 权限/依赖 | 超时/跳过 | 哈希 |
|---|---|---|---|---|---|---|
| `volatile.process_tree` | 进程树、父子关系、命令行、加载模块、DLL、镜像哈希、句柄数 | 还原攻击链，发现注入、DLL 旁加载、异常父子关系；单点进程快照不够 | `ProcessTree.json`、`ProcessModules.csv`、`Dll.csv`、`process_tree.jsonl` | 管理员；完整模块/DLL 需 `SeDebugPrivilege`，否则降级并记录 | `T-M`；可跳过（关键项，GUI 醒目警告） | A（内联 SHA-256） |
| `volatile.etw_network` | 90 s（默认）ETW 网络/DNS/进程事件，抓瞬态外连 | netstat 是单点快照，会漏掉短连接、DNS 查询和进程启动；ETW 提供时间窗口证据 | `etw_network.etl`、`etw_network_events.jsonl` | 管理员 + ETW；部分系统 provider 不可用会降级 | `T-M/L`；可跳过；默认监控 90 s、上限 300 s；`.etl` 默认上限 1 GB，到限停止会话并保留部分文件（`partial` + `ETL_SIZE_CAP`） | B（默认 deferred，目标机不内联） |
| `volatile.time_sync` | `w32tm` 配置、NTP 源、时区、时间偏移 | 时间线校准；没有可信时间锚点，所有 artifact 时间都难解释 | `w32tm.txt` | 普通用户即可 | `T-S`；可跳过 | A |
| `samples.hash_multi` | 现场样本文件的多哈希（MD5/SHA1/SHA256，可选 TLSH/MMD5） | 威胁情报比对、样本去重；与通用采集流程一起完成 | 样本哈希 JSONL | 普通用户 + 读取样本权限 | `T-S/M`；可跳过 | A（样本文件按样本策略） |

另外，严格档默认包含 `fidelity.vss_stable`（见 4.4）：采集过程中会创建并删除卷影快照，现场需知情；不需要时用 `--vss off` 关闭，或删除/校验失败会按 `partial` 记录并给出残留快照 ID。

**ETW 为什么只在严格档默认开启**：ETW 需要管理员权限和额外的内核会话资源；实时消费者如果处理不及时会丢事件；90 s 窗口会引入真实的时间与 I/O 开销；事件量在某些主机上会迅速膨胀，`.etl` 可能很大（默认上限 1 GB）；关闭会话和清理未闭合 `.etl` 需要专门处理，异常退出时可能留下孤儿会话；部分系统/provider 不兼容；ETW 事件可能触发 EDR/AV 告警；同一遍采集内还要把事件写成 JSONL，时间窗口与 P1 其他快照存在冲突。因此 `standard` 不默认开启，`strict` 默认 90 s、上限 300 s，并在 GUI 明示时长、大小上限和超时跳过策略。现场不需要抓瞬态外连时，可用 `--skip volatile.etw_network` 关闭。

### 4.2 P3 事件日志扩展

| 采集项 | 采什么 | 为什么 | 输出 | 权限/依赖 | 超时/跳过 | 哈希 |
|---|---|---|---|---|---|---|
| `eventlog.wef` ✅已实现 | WEF 订阅/转发配置、Collector 配置、订阅 XML | 事件可能被转发或订阅，影响日志可见性；反取证常见 | `WEF\`（`EventCollector.reg`、可选 `EventForwarding.reg`、`wef.jsonl`、`Subscriptions\`/`SubscriptionFilters\` XML 原样拷贝、`ForwardedEvents.evtx`、`_STATUS.txt`） | 管理员；部分配置在用户注册表 | `T-S`；可跳过 | A |
| `eventlog.sysmon` ✅已实现 | Sysmon 配置、事件通道、已安装状态 | 有 Sysmon 时是关键证据；无 Sysmon 则 `not_applicable` | `Sysmon\`（驱动/服务 `.reg`、`Rules.bin` 原始 blob、best-effort `sysmon_rules.txt`、`sysmon.jsonl`、`_STATUS.txt`） | 管理员；需要 Sysmon 已安装 | `T-S`；可跳过 | A |
| `eventlog.evtx` ✅已实现 | `winevt\Logs\*.evtx` 及子目录，含尺寸清单 | 事件日志是核心证据；整文件拷贝不截断 | `Windows_logs\`、`evtx_sizes.txt`、`evtx_inventory.csv` | 管理员/文件读取 | `T-M`；可跳过 | A/B |
| `eventlog.evt` ✅已实现 | NT5 `config\*.evt` | 老系统事件日志 | `Windows_logs\` | 管理员/文件读取 | `T-S`；可跳过 | A |
| `eventlog.firewall` ✅已实现 | `%SystemRoot%\System32\LogFiles\Firewall\pfirewall.log` | 防火墙日志 | `pfirewall.log` | 管理员/文件读取 | `T-S`；可跳过 | A |
| `eventlog.netlogon` ✅已实现 | `%SystemRoot%\Debug\netlogon.log`/`.bak` | 域认证日志 | `netlogon.log`/`.bak` | 管理员/文件读取 | `T-S`；可跳过 | A |
| `eventlog.iis` ✅已实现 | `W3SVC*` 日志发现+清单；总量 ≤2 GiB 自动整目录拷贝，>2 GiB 弹窗 / `--copy-logs` 再拷 | Web 访问与错误日志；不截断 | `IIS_Logs\`、`iis_inventory.csv` | 管理员/文件读取 | `T-L`；可跳过 | A/B |
| `eventlog.db` ✅已实现 | MSSQL ERRORLOG/实例日志、Redis/MySQL 日志发现+清单+可选拷贝（数据文件不拷） | 数据库侧痕迹；数据文件不在通用采集范围 | `DbLogs\`、`db_inventory.csv` | 管理员/文件读取 | `T-M`；可跳过 | A/B |
| `eventlog.thirdparty` ✅已实现 | 360/天擎 `deepscan\Log`、ScreenOn、certutil 缓存 | 安全产品侧痕迹；certutil 缓存用于回溯下载 | `ThirdParty\`、`Virus\certutil\`、`thirdparty_inventory.csv` | 管理员/文件读取 | `T-M`；可跳过 | A/B |

**日志预算与拷贝规则**：evtx/IIS/DB/第三方日志一律整文件拷贝、不做单文件截断。evtx 的 `standard` 预算为 `min(4 GiB, 可用空间 50%)`，按通道优先级（Security/Application/System → 运维通道 → Archive-*/Exchange）消耗；超预算文件只写清单，manifest 标 `status=skipped`、`skip_reason=LOG_BUDGET`，不静默丢弃。`strict` 默认无总量上限（全拷），仅受磁盘安全线约束。IIS/DB/第三方日志按目录整体决策：`--logs inventory` 只写清单；`--logs full` 或 `strict` 全拷；`budget` 下发现总量 ≤2 GiB 自动整目录拷贝，>2 GiB 时需 `--copy-logs` 才拷（否则逐项 `skipped`，note 为 `total > 2 GiB; use --copy-logs`）。可用 `--logs full|budget|inventory` 覆盖。

### 4.3 P5 网络与安全扩展

| 采集项 | 采什么 | 为什么 | 输出 | 权限/依赖 | 超时/跳过 | 哈希 |
|---|---|---|---|---|---|---|
| `network.proxy` | WinHTTP/WinINet/IE 代理、PAC、WPAD、自动配置 URL、DNS 后缀、网络位置 | 外联与合规代理痕迹；入侵和横向排查常用 | `NetworkExt\proxy.jsonl` | 管理员/用户注册表读取 | `T-S`；可跳过 | A |
| `network.vpn` | RAS、WireGuard、OpenVPN、AnyConnect、Tailscale、ZeroTier 配置与日志 | 远程接入与横向入口 | `NetworkExt\vpn\`（配置、日志、JSONL） | 管理员；各客户端文件权限 | `T-S/M`；可跳过 | A |
| `network.wifi` | `netsh wlan show profiles`、Wi-Fi 密钥、配置、DHCP、Bluetooth | 现场网络环境与凭据；也用于判断接入点/侧信道 | `NetworkExt\wifi\`（文本、JSONL） | 管理员；`netsh` 可见密钥 | `T-S`；可跳过 | A |
| `network.smb_rdp_winrm_ssh` | SMB 会话/共享、RDP 配置、WinRM 监听、SSH 服务、NFS/iSCSI | 横向移动与服务暴露面 | `NetworkExt\remote.jsonl` | 管理员；部分会话需 `SeDebugPrivilege` | `T-S`；可跳过 | A |
| `security.kerberos_lsa` | `klist sessions/tickets`、LSA secrets（从 hive 读取）、缓存凭据、Kerberos 策略 | 凭据与横向分析；`klist` 是低成本高价值项 | `Security\kerberos_lsa.jsonl`、相关文本 | 管理员 + `SeBackupPrivilege`/`SeDebugPrivilege` | `T-S`；可跳过 | A |
| `security.certificates` | 证书库导出、CRL 缓存、根证书、证书缓存文件、`certutil` 输出 | 恶意证书、信任链异常、中间人痕迹 | `certutil\`、`Security\certs\` | 管理员；导出私钥需额外权限 | `T-M`；可跳过 | A/B |
| `security.bitlocker_tpm` | BitLocker 状态/恢复信息、TPM、Secure Boot、UEFI | 加密与启动完整性；离线采集前提 | `Security\bitlocker_tpm.jsonl` | 管理员；恢复信息敏感 | `T-S`；可跳过 | A |
| `security.sysmon_edr` | Sysmon、Defender ATP、360、奇安信、深信腾、腾讯等 EDR 配置与日志（存在时） | 了解现场防护配置与告警上下文 | `Security\edr\` | 管理员；各产品文件权限 | `T-M`；可跳过 | A/B |

**注意**：`network.wifi`、`security.kerberos_lsa`、`security.certificates`、`security.bitlocker_tpm`、`security.sysmon_edr` 会采集密钥、票据、凭据、证书或恢复信息等敏感内容。manifest 的 `contains_secrets`/`contains_pii` 会标注；现场已授权，所有输出默认不脱敏，外传前必须按第 9 节处理。

### 4.4 P6 执行痕迹与持久化扩展

| 采集项 | 采什么 | 为什么 | 输出 | 权限/依赖 | 超时/跳过 | 哈希 |
|---|---|---|---|---|---|---|
| `execution.mru` ✅已实现 | TypedPaths、WordWheelQuery、OpenSavePidlMRU、ComDlg32、Office MRU、Notepad、归档软件 MRU | 用户打开/保存过的文件轨迹，是行为重建的高价值线索 | `Execution\mru.jsonl`/`.txt`、`mru_<scope>.reg` | 用户注册表 + 文件读取 | `T-M`；可跳过 | A |
| `execution.wer_crash` ✅已实现 | WER 报告、Minidump、CrashDumps、应用程序错误 | 崩溃前后的执行线索；可能包含命令行、模块、路径 | `WER\` | 管理员；用户级 WER 需对应用户配置 | `T-M`；可跳过 | A/B |
| `execution.setup_logs` ✅已实现 | `setupapi.dev.log`、`CBS.log`、WindowsUpdate、MSI、驱动安装日志 | 安装、驱动、补丁痕迹；恶意驱动落地排查 | `SetupLogs\` | 管理员；部分日志被占用 | `T-M`；可跳过 | A/B |
| `persistence.gpo` ✅已实现 | 本地 GPO、`registry.pol`、登录/注销脚本、GPP、GroupPolicy 历史 | 企业级持久化与策略下发 | `GPO\` | 管理员；部分 GPO 在 SYSVOL/用户配置 | `T-M`；可跳过 | A |
| `persistence.office` ✅已实现 | Office 加载项、Outlook 安全配置、Trusted Locations、Quick Parts、VBA 项目 | 文档型持久化与恶意宏痕迹 | `Office\`（`office.jsonl` + `.reg`） | 管理员/用户配置 | `T-M`；可跳过 | A |
| `persistence.protocol` ✅已实现 | 协议处理器、文件关联、Winsock LSP、SSP、认证包、netsh helper | 经典持久化面，易被忽略 | `Persistence\protocol.jsonl`/`.txt`、`protocol_*.reg` | 管理员 | `T-M`；可跳过 | A |
| `persistence.powershell` ✅已实现 | PowerShell profile、模块自动加载、脚本块日志、PML | 无文件攻击核心；profile 可长期驻留 | `Persistence\powershell\` | 管理员/用户配置 | `T-S/M`；可跳过 | A |
| `fidelity.vss_stable` ✅已实现 | 建快照→拷贝锁定/一致性敏感项（hives、OBJECTS.DATA、Amcache、SRUDB、UAL、USN journal）→删快照→校验已删→写报告 | 避免边采边变造成不一致；严格档默认开启 | `VSS\`、`vss_report.json` | VSS API/管理员 | 严格（默认开）；其余档默认关；`--vss auto` 可选 | `T-L`；可跳过 | A/B |
| `fidelity.ntfs_meta` ✅已实现 | ADS / ACL（保真可选） | 隐藏数据流、权限配置；保真分析前提 | `ntfs_meta\`（`ads\`、`ntfs_meta.jsonl`、`ads_inventory.csv`、`acl_sddl.csv`） | 管理员；部分 ACL/ADS 需卷权限 | `T-L`；可跳过 | A/B |
| `fidelity.lnk` ✅已实现 | 桌面/开始菜单/所有用户快捷方式 | 快捷方式目标、时间线、用户活动 | `Lnk\` | 管理员/用户配置 | `T-M`；可跳过 | A |

v0.7 已定：`fidelity.lnk` 成本低，严格档默认开启；`fidelity.ntfs_meta`（ADS/ACL）需要全盘扫描、成本高，改为可选项，严格档也默认关闭，需在 GUI 勾选树显式勾选或用 `--only fidelity.ntfs_meta`。

P6 的 MRU、WER、setup 日志、GPO、Office、PowerShell 项可能包含用户路径、命令行、文档内容或脚本内容，manifest 会以 `contains_pii` 标注；对外分发证据前请按第 9 节处理。

### 4.5 P7 文件系统与硬件扩展

| 采集项 | 采什么 | 为什么 | 输出 | 权限/依赖 | 超时/跳过 | 哈希 |
|---|---|---|---|---|---|---|
| `inventory.disks` ✅已实现 | 磁盘/分区/SMART/卷扩展信息 | 硬件上下文；离线采集、卷映射、磁盘健康判断的前提 | `disks.jsonl`、`inventory\disks.csv` | 管理员；SMART 需 IOCTL | `T-S`；可跳过 | A |
| `filesystem.motw_ads` ✅已实现 | `Zone.Identifier` / Mark-of-the-Web ADS 扫描与导出 | 下载、邮件附件、钓鱼文件的来源痕迹；恶意文件落地关键 | `inventory\motw.csv`、`.jsonl`、`inventory\motw\` | 文件 API；部分 ADS 需卷权限 | `T-L`；可跳过 | A/B |

### 4.6 严格档默认关闭、可手动勾选的项目

以下项目在 v0.7 中标注为「可选」，即使选择 `strict` 也不会默认开启；需要时在 GUI 勾选树中显式勾选，或用 `--only`/`--modules` 指定：

- 注册表：`registry.full_reg`（完整 hive 的 `.reg` 全文）。v0.7 建议分析机用 hive 生成；如果一线坚持目标机生成，可在严格档勾选。超时 `T-L/XL`，可跳过，哈希 B/C。
- 安全：`security.windows_hello`（Windows Hello/NGC 密钥目录、PIN 相关文件，不导出私钥内容）。
- 浏览器：`browser.domestic`（360/搜狗/QQ/UC/猎豹等国产浏览器 profile，存在时）。
- 执行痕迹：`execution.ide_git`、`execution.docker_vm_db`、`execution.app_caches`、`execution.media_archive`。
- 持久化：`persistence.wsl_containers`（WSL 发行版、Docker 容器/镜像元数据、虚拟机配置）。
- 系统保真：`fidelity.ntfs_meta`（ADS/ACL，需全盘扫描，成本高）、`fidelity.bsod`（`MEMORY.DMP`/Minidump）、`filesystem.raw_meta`（`$LogFile`、`$Bitmap`、`$Secure`、`$Extend`、`$ObjId`、`$Reparse`）、`filesystem.windows_old`、`filesystem.package_cache`、`filesystem.vol_caches`、`filesystem.pagefile_hiberfil`、`filesystem.memory_dump`、`inventory.mft`、`inventory.everything`。
- 离线：`offline.mount`、`offline.hives`、`offline.evtx`、`offline.filesystem`、`offline.user`（P8/WinPE 流程）。

### 4.7 严格档的哈希、打包与根哈希

- 哈希分级沿用 A/B/C：A 类（小/关键证据，单文件 ≤ 512 MB）内联 SHA-256；B 类默认 deferred（只记录 size/mtime，入库/分析机再算）；C 类不算或按 `sampled` 采样。严格档可把 B 类改为内联，但 GUI/CLI 必须显示预计耗时，并允许超时跳过。
- `_HASH_MANIFEST.txt` 在严格档写逐文件 SHA-256 和 `MANIFEST_ROOT_SHA256`，格式与 certutil 输出兼容；默认档仍写 `Mode=DEFAULT_NO_HASH` 及未哈希声明。
- 严格档计算证据根哈希（`evidence_root_sha256`），写入 `summary.json` 的 `integrity` 和 `custody.json`；`manifest.jsonl`、`errors.jsonl`、`collection.log` 的 SHA-256 也写入 `summary.json`。
- 严格档默认开启 zip 归档（见第 6 节）；加密、分卷、上传默认关闭。
- `.etl` 默认上限 1 GB，到限停止会话、保留部分文件并标 `partial` + `ETL_SIZE_CAP`；严格档打包前再次检查磁盘安全线，不足则跳过打包并标 `archive.skipped(DISK_LOW)`，不删证据。

### 4.8 严格档整体影响与使用建议

- 耗时：严格档会在 `standard` 基础上增加 P1 扩展（ETW 90 s 窗口、进程树、时间同步）、P3/P5/P6/P7 扩展、打包和根哈希。总耗时取决于主机性能、卷大小、文件数量和 EDR/权限状态；GUI 会显示各项预计耗时，ETW 会显示倒计时。
- 输出体积：ETW `.etl`、证书导出、MRU/日志、磁盘信息、zip 副本都会增加体积。B 类改内联不会增加文件数量，但会显著增加 CPU/IO 时间。
- 建议：一般失陷主机优先 `strict`；仅需快速分诊用 `standard`/`quick`；TB 级或 ReFS 环境先用 `standard` 或 `custom`，确认 USN/递归回退正常后再加严；磁盘空间紧张时先关闭 zip 或减少可选重项。
- 磁盘安全线：输出卷剩余低于 `max(10%, 2 GB)` 时，工具在打开/点击开始时弹窗告知并要求确认；运行中跌破则停止启动新 job、完成 manifest/summary/诊断后收尾（原因码 `DISK_LOW`，退出码 1），已有证据保留。CLI 默认拒绝在低磁盘下启动，需显式确认后才继续。
- 关键项（进程树、易失快照、注册表 hive）被跳过时，GUI 会醒目警告；如现场无法等待，可选择跳过，但应在 `summary`/`errors` 中留痕，后续补采。

---

## 5. 输出目录与文件说明

### 5.1 根目录命名

- 默认：`Forensic_<IP>_<hostname>\`，位于工具包目录下。
- 可选时间戳：`Forensic_<IP>_<hostname>_<YYYYMMDD-HHMMSS>\`（`--naming timestamp`）。
- 同名目录已存在时：不覆盖、不删除，按 `Forensic_<IP>_<hostname>_01`、`_02` 递增；实际目录和碰撞原因写入 `summary`。
- 归档 zip 默认与输出根同名，放在输出根同级：`Forensic_<IP>_<hostname>.zip`。

### 5.2 新增文件

| 文件 | 说明 |
|---|---|
| `manifest.jsonl` | 权威 artifact 记录，每行一个 JSON 对象；包含来源、路径、大小、mtime、哈希、状态、超时、错误、是否进归档、`contains_pii`/`contains_secrets` 等 |
| `errors.jsonl` | 结构化错误/警告/跳过记录，含 `severity`、`action`、`api`、HRESULT、`error_code`、`user_message`、技术 `message`、耗时和上下文 |
| `summary.json` | 运行级汇总：主机、能力矩阵、计数、collector 状态、top errors、输出清单、完整性哈希、归档信息、超时列表 |
| `summary.txt` | `summary.json` 的人读固定版式，字段顺序稳定，便于 diff |
| `collection.log` | 全程人类可读日志，UTF-8 CRLF，逐行 flush；上限 50 MB，超出轮转为 `collection.log.1` |
| `custody.json` | 启用 `--zip` 时的归档保管链与 closure 记录；必须与 zip 一起交付 |
| `diagnostics.zip` | 仅含日志/manifest/能力矩阵/卷/清单方法/耗时/错误，**不含证据文件**；默认不脱敏 |

### 5.3 兼容目录与文件

旧脚本的子目录和文件名优先保留：`Windows_logs\`、`Prefetch\`、`Recent\`、`JumpList\`、`Temp\`、`Amcache.hve`、`RDPBitmapCache\`、`ActivitiesCache\`、`PSHistory\`、`Startup\`、`ShellBags_CurrentUser\`、`SSH\`、`Recall_CurrentUser\`、`RemoteAccess\`、`UAL\`、`IIS_Logs\`、`SRUDB.dat`、`Windows.edb`、`MFT.bin`、`BSOD_DUMP\`、`Virus\`、`everything.efu`、`hosts.txt`、`pfirewall.log`、`netlogon.log` 等。新增能力放在新增目录：`machine\`、`registry\`、`inventory\`、`users\<SID>\`、`logs\`、`package\`。

兼容投影保留旧文件名和格式：`_COLLECT_FOOTPRINT.txt`（旧表头 + `[NATIVE]` 追加行）、`_COLLECT_ERRORS.log`（旧表头，只映射 `error`/`fatal` 和明确 `NOTE`）、`_HASH_MANIFEST.txt`（默认档 `Mode=DEFAULT_NO_HASH`；严格档逐文件 SHA-256 + 根哈希）、`_COLLECTION_TIME.txt`（保留旧行，追加能力/时区/用户/SID 等）。旧脚本的 `findstr /C:"] FAIL "` 计数逻辑仍然有效。

### 5.4 怎么查某项是否采到、是否被跳过

1. 打开 `summary.txt`/`summary.json` 看计数：`collected`、`partial`、`skipped`、`failed`、`not_applicable`、`duplicate`。
2. 在 `manifest.jsonl` 中按 `artifact_id` 或 `collector` 查找目标项，看 `status`、`skip_reason`、`partial_progress_pct`、`error`、`output_files`。
3. 在 `errors.jsonl` 中看 `action=skipped`、`severity=warn/error` 的记录；`user_message` 可直接给现场人员。
4. 在 `collection.log` 中按时间线查看阶段/collector/job 的开始、结束、超时决策和打包进度。
5. 被跳过的项不会伪造证据：可能有部分文件保留在 `.partial\` 并标记 `partial`，也可能完全没有主文件；`skipped`/`failed`/`not_applicable` 允许没有主文件。

---

## 6. 打包、归档与校验

### 6.1 默认值

| 档位 | 默认 zip | 加密 | 分卷 | 上传 |
|---|---|---|---|---|
| `standard` | 关 | 关 | 关 | 关 |
| `strict` | 开 | 关 | 关 | 关 |
| `quick` | 关 | 关 | 关 | 关 |
| `lite` | 关 | 关 | 关 | 关 |
| `custom` | 按配置 | 按配置 | 按配置 | 按配置 |

`--zip` / `--no-zip` 可随时覆盖默认值。GUI 提供「打包归档」勾选。加密使用可选 AES-256（`--password`），密码不写入 `custody.json` 和日志；分卷使用 `--split <MB>`；上传默认关，Phase 3 才提供。归档默认使用 deflate，证据文件可选 store；必须支持 Zip64（>4 GB、>65535 条目）。归档内使用与 manifest `path` 一致的相对路径、POSIX 分隔，保留 UTF-8 文件名。ADS/ACL 以 `ntfs_meta` 侧文件/JSONL 形式进归档，重解析点只存元数据，稀疏文件按实际数据压缩。

### 6.2 `custody.json` 与 closure

`custody.json` 是归档的保管链和 closure 记录，必须与 zip 一起交付。它记录：

- 运行信息：`run_id`、`tool_version`、起止时间、mode、profile；
- 主机信息：主机名、FQDN、IP、OS build、架构、用户、SID、时区；
- 归档指纹：路径、SHA-256、大小、Zip64、压缩方式、加密方式、分卷、条目数；
- 逐文件保管链：`artifact_id`、路径、来源路径、大小、mtime、SHA-256、可选 MD5/SHA1、CRC32、zip method、offset、evidence_class、是否进归档；
- closure：`expected`、`actual`、`missing`、`extra`、`duplicate`、`verified`、校验时间、校验器版本；
- 完整性锚点：manifest/errors/collection.log/summary/custody 的 SHA-256；严格档另有 `evidence_root_sha256`；
- 可选签名、脱敏信息、备注与警告。

closure 判定：`expected` 为 manifest 中 `collected`/`partial` 且 `in_archive=true` 的 artifact 数；`actual` 为 zip central directory 中可映射到 manifest 的 evidence 条目数；`missing`、`extra`、`duplicate` 必须为空，且每个 entry 的 CRC 与本地头一致，才 `verified=true`。默认只做 CRC + manifest 交叉校验（快）；`--deep` 在分析机重新解压并逐文件算 SHA-256（慢，出正式证据时用）。打包失败不会删除或改写证据目录，只在 `errors.jsonl` 记录 `ARCHIVE` 并返回退出码 5。

### 6.3 `verify` / `deep-verify`

- 默认校验：`wininfosc verify <archive.zip>`。读取 central directory、校验 Zip64、读取 `custody.json`、校验归档 SHA-256、逐 entry CRC、closure 对账，输出 `verified`/`failed` 和缺失/多余清单。
- 深度校验：`wininfosc verify <archive.zip> --deep`（亦写作 `--deep-verify`）。流式解压到内存摘要（O(64 KiB)，不写临时目录），逐文件 SHA-256 与 custody 对比，并校验 manifest/errors/log 的根哈希，输出 `deep_verified`。
- GUI 在打包完成后自动跑默认校验；失败时红字提示，不允许关闭「已归档」状态。
- 校验失败时保留原 zip 和证据目录，在 `errors.jsonl` 写 `ARCHIVE`，建议现场重新打包或改用原始目录交接。

### 6.4 `diagnostics.zip`

`diagnostics.zip` 单独生成、单独交付，不进入证据归档的 closure。它包含 `collection.log`、`errors.jsonl`、`manifest.jsonl`、`summary.json`、`capability_matrix.json`、`volumes.jsonl`、`inventory_method.json`、`timings.json`、`tool_version.json`，可选 `api_trace.txt`。**不包含**任何证据文件、hive、evtx、浏览器 DB、注册表文本、EFU、MFT、ETL、样本。默认不脱敏（现场已获授权），保留原始用户名/SID/IP/路径；如需对外分发，可显式生成脱敏副本。它是反馈给开发者的一线主要输入，可放心回传。

---

## 7. 超时、跳过与取消

### 7.1 超时档位

| 档位 | 默认阈值 | 上限 | 典型采集项 |
|---|---|---|---|
| `T-S` | 30 s | 60 s | 系统信息、网络快照、服务、账户、审计、w32tm、WEF、代理、Wi-Fi、SMB/RDP/WinRM/SSH、Kerberos/LSA、BitLocker、磁盘 |
| `T-M` | 120 s | 300 s | 进程树、任务、WMI、Defender、BITS、计划任务、事件日志、Chrome/Edge、注册表 hive（每个）、定向注册表、证书、WER、setup 日志、MRU、GPO、Office、协议、LNK |
| `T-L` | 600 s | 1800 s | ESE 大库、USN、递归枚举、MOTW/ADS、NTFS 元数据、打包 |
| `T-XL` | 1800 s | 3600 s | 完整 `.reg`、原始 MFT、Everything、内存 dump、Windows.old、离线卷 |

ETW 例外：默认监控 90 s、上限 300 s，超时档 `T-M/L`；`.etl` 默认上限 1 GB，到限停止会话并保留部分文件（`partial` + `ETL_SIZE_CAP`）。所有阈值均可在 GUI 高级页和 CLI 覆盖；不建议任何 job 无上限。

### 7.2 GUI 行为

到达阈值时弹出模态框：`[跳过]`、`[再等 5 分钟]`、`[中止采集]`，并提供「本次同类自动跳过」勾选。对话框显示 collector 名、job 来源、已耗时、阈值、当前进度（如已知）和预计影响。「再等」只延长一次，再次超时仍弹窗。用户不在（无人值守）时按配置默认动作执行，默认 `skip`。中止采集会取消所有 job、完成 manifest 收尾、写 `summary.json`，退出码非 0。打包阶段超时单独弹窗：`[跳过打包]`、`[再等]`、`[中止]`；跳过打包不影响证据目录，但 summary 标记 `archive.skipped`。

磁盘安全线：GUI 打开/点击开始时若输出卷剩余低于 `max(10%, 2 GB)`，弹告知框显示当前剩余、安全线、预计采集量，提供 `[继续（已知风险）]` 与 `[取消]`；运行中跌破安全线时弹 `[停止并收尾]`（默认）或 `[冒险继续]`（需再次确认）。停止后保留已有证据并写 `DISK_LOW`。`.etl` 到 1 GB 上限时不停止整体采集：停止 ETW 会话、保留部分 `.etl`、标 `partial`，后续采集继续。

### 7.3 CLI 行为

- `--timeout <ms>`：全局覆盖。
- `--timeout-class <name>=<ms>`：分级覆盖。
- `--on-timeout skip|abort|retry`：默认 `skip`；`retry` 最多一次，仍超时按 skip/abort 处理。
- `--no-interactive`：绝不弹窗，直接按策略执行。
- `--only` / `--skip`：按 collector ID 精确控制。
- `--capabilities`：只打印能力矩阵后退出。
- 磁盘安全线 `max(10%, 2 GB)`：CLI 启动时检测，低于安全线默认拒绝启动并给出原因；`--no-interactive` 下同样拒绝，只有显式确认后才继续。运行中跌破安全线时停止启动新 job、收尾、退出码 1、原因码 `DISK_LOW`。

### 7.4 跳过后会发生什么

超时不是失败：manifest 写 `status=skipped`、`skip_reason=TIMEOUT`，`errors.jsonl` 写 `severity=warn`、`action=skipped`。已产生可用部分的保留为 `status=partial` 并记录 `partial_progress_pct`；临时文件删除或移到 `.partial\`。禁止 `TerminateThread`；优先 `CancelIoEx`/`CancelSynchronousIo` 和作业对象；WMI、ESE、ETW、Everything、原始 MFT、离线卷等高风险项放在子进程隔离。ETW 超时必须停止会话并清理未闭合 `.etl` 的未闭合部分；`.etl` 达到 1 GB 上限时停止会话但保留部分文件并标 `partial` + `ETL_SIZE_CAP`。磁盘跌破安全线时停止启动新 job、收尾保留证据并标 `DISK_LOW`。打包超时必须保留原输出目录。

### 7.5 退出码

| 退出码 | 含义 |
|---|---|
| 0 | 正常完成 |
| 1 | 部分失败/跳过 |
| 2 | 致命错误（输出不可写、磁盘满、权限不足） |
| 3 | 用户中止 |
| 4 | 配置错误 |
| 5 | 打包/closure 失败 |

磁盘跌破安全线（`DISK_LOW`）以退出码 1 结束（部分完成/中止），保留已有证据；只有输出目录不可写、磁盘已写满（`DISK_FULL`）等致命情况才是退出码 2。

---

## 8. 日志与故障排查

### 8.1 看哪些文件

- `summary.txt`/`summary.json`：先看整体计数、跳过项、top errors、能力降级项、归档校验结果。
- `errors.jsonl`：看每条错误/警告/跳过的 `severity`、`action`、`api`、HRESULT、`error_code`、`user_message`、上下文。
- `collection.log`：按时间线看阶段、collector、job、耗时、API 错误、超时决策、打包进度；`--verbose` 时含 DEBUG。
- `manifest.jsonl`：按 artifact 查来源、状态、哈希、大小、mtime、是否变化、是否进归档。
- `_COLLECT_ERRORS.log`：兼容旧脚本的 FAIL/NOTE 投影，`findstr /C:"] FAIL "` 仍可用。
- `_COLLECT_FOOTPRINT.txt`：旧 footprint 投影，新增原生 API 以 `[NATIVE]` 行追加。

### 8.2 常见原因码

错误按来源分为：`PRIVILEGE`、`DLL`、`SERVICE`、`FILESYSTEM`、`REGISTRY`、`ESE`、`WMI`、`ETW`、`NETWORK`、`TIMEOUT`、`CANCELLED`、`OUTPUT`、`SCHEMA`、`SOURCE_CHANGED`、`ARCHIVE`、`UNKNOWN`。正常「文件不存在」记 `info/NOTE`，不算失败；「本该存在却打不开/复制失败」记 `error`。同类错误按 `dedupe_key` 聚合，避免刷屏。

常见原因码：`DISK_LOW`（剩余空间低于 `max(10%, 2 GB)`，停止启动新 job 并收尾，退出码 1）；`DISK_FULL`（写入已失败，退出码 2）；`ETL_SIZE_CAP`（`.etl` 达到 1 GB 上限，标 `partial`，继续后续采集）；`OS_TOO_OLD`（Rust 核心被 NT 10.0 以下系统直接启动，提示走 legacy bat）。

现场排查建议：

1. 某项 `skipped` 且 `skip_reason=TIMEOUT`：看是阈值太低、主机 I/O 太慢，还是该项确实卡死；可调高 `--timeout-class` 或在 GUI 勾选重试。
2. 某项 `failed` 且 `error_code=PRIVILEGE`：确认以管理员运行，并检查 `SeBackupPrivilege`/`SeDebugPrivilege`。
3. 某项 `not_applicable` 或能力矩阵 `unavailable`：通常是缺 DLL/服务/文件系统不支持，工具已降级；对应项在分析机可用离线方式补采。
4. `SOURCE_CHANGED`：采集前后 size/mtime 不一致，说明源文件在采集期间被修改；保留 manifest 记录，必要时重新采集。
5. `ARCHIVE`：打包/closure 失败；证据目录不受影响，可重新打包或改用原始目录交接。
6. 诊断包回传：把 `diagnostics.zip` 发给开发者；它不含证据，默认不脱敏。

### 8.3 反馈闭环

TB/ReFS/无 journal 等边界只能实战遇到。一线人员把 `diagnostics.zip` 回传后，开发者据此判断 USN 覆盖率、journal 状态、耗时分布、跳过项、DLL 缺失、超时阈值、ETW 事件量、打包耗时，并更新阈值表和 collector 降级规则，不把个案硬编码成 OS 分支。

---

## 9. 权限、安全与隐私

### 9.1 权限要求

- 基础运行：管理员权限。
- 原始 hive、事件日志、安全日志：`SeBackupPrivilege`。
- 进程模块/DLL、LSA 相关、部分会话/句柄：`SeDebugPrivilege`。
- ETW：管理员 + ETW 权限；部分 provider 需要额外权限。
- 离线卷、原始 MFT、内存 dump：管理员 + 卷/设备访问权限。

权限不足时对应项降级或跳过，并写入能力矩阵、`errors.jsonl`、`summary.json`；不会用空文件假装采集成功。

### 9.2 敏感采集项

严格档尤其会采集：SAM/SECURITY hive、DPAPI 主密钥、Vault 凭据、浏览器 Cookie/登录数据、IM/邮件（可选）、Wi-Fi 密钥、Kerberos 票据/LSA secrets、证书与 CRL、BitLocker 恢复信息、进程命令行、PowerShell 脚本块日志/PML、MRU、WER、ETW 事件。manifest 用 `contains_pii` / `contains_secrets` 标注。现场已获客户授权，所有输出（证据、诊断包、`custody.json`）默认不脱敏，保留原始路径和值；对外分发前按组织的数据处理规范执行，需要时显式生成脱敏副本。

### 9.3 保管与外传

- 证据目录和 zip 是同一批证据的两种形态；交接时优先使用 zip + `custody.json`，并跑默认校验或 `--deep`。
- 证据目录、hive、evtx、浏览器 DB、EFU、ETL 含敏感内容，外传前按组织规范执行；需要给开发者排查时传不含证据的 `diagnostics.zip`。
- 不要修改、重命名、删除证据目录中的文件；哈希和 manifest 会记录 `source_changed`。
- 需要删除原证据目录时，必须在归档校验通过后显式确认；默认不删除。
- 密码、token 不写入 custody 和日志；AES-256 密码只在 GUI/CLI 会话中使用。

### 9.4 工具行为边界

工具默认只读目标系统，写入仅限输出目录、临时目录和归档。它不解析 Prefetch/Amcache/SRUM/UAL/ShellBags/JumpList/MFT/EVTX 成报告，不解密 DPAPI，不提取 SAM 哈希，不破解浏览器密码，不解密 BitLocker，不做样本分析/IOC 命中/威胁情报比对，不生成时间线结论，不修改系统、不清理恶意项、不恢复文件。解析和研判交给分析机。

---

## 10. 兼容性与限制

### 10.1 操作系统

- `win10+` 构建族：Windows 10 22H2、Windows 11 23H2/24H2、Server 2016/2019/2022（NT 10.0 及以上），x64 已在本地隔离环境验证（`x86_64-pc-windows-gnu`）；x86 待定（缺 32 位导入库），补齐前 x86 主机走 legacy bat。
- `win7` 构建族：Windows 7 SP1、Server 2008 R2（NT 6.1）、Server 2012/2012 R2（NT 6.2/6.3），当前 x64 已在本地隔离环境验证（NT 6.1–9.x）；x86 待定。该族使用 `x86_64-win7-windows-gnu` Tier 3 目标 + nightly `-Zbuild-std` 构建，真实老系统首次发布前需实测。
- Windows Server 2008（非 R2，NT 6.0）、Windows XP / Server 2003：只走 legacy bat；两个 Rust 构建族都不覆盖。
- x86 的 NT 6.1–9.x 在补齐 32 位导入库前暂走 legacy bat（x86 GNU 待定）。
- 安全模式 / Server Core：提供 headless CLI 最小集；GUI 可能不可用。
- 严重损坏系统：建议 WinPE/WinRE 离线采集（P8）。

分流依据是 `RtlGetVersion` 返回的真实 NT 版本与 build，不读产品名（产品名可被篡改）；Rust exe 被直接启动时也会自检版本。缺 DLL 只禁用对应采集器，不影响整体启动；运行时能力矩阵记录 OS build、架构、权限、服务、DLL 状态和原因码。

### 10.2 特殊环境

- TB 级卷：默认 USN 枚举；无 journal/ReFS 自动回退递归枚举；Everything 和原始 MFT 为可选，不默认全盘跑，避免卡死。
- ReFS / 无 USN journal：`inventory.volumes` 会记录 FS 类型和 journal 状态；`inventory.usn` 返回 `not_applicable` 或 `degraded`，`inventory.recursive` 接管。
- 长路径、隐藏文件、系统文件、重解析点：递归枚举支持长路径和属性；归档使用 Zip64/UTF-8 flag 处理长路径和非 ASCII 文件名。
- 文件在采集期间变化：manifest 记录 `source_changed`，不覆盖、不重试到无限；必要时重新采集。
- 系统时间异常：先采 `volatile.time_sync`，再采其他；所有时间同时写 Unix 毫秒和 RFC3339 本地时间，耗时用单调时钟。

### 10.3 待实战调整

- `quick`/`lite` 的逐项清单已在 v0.7 冻结（同一 exe 的 profile，GUI 下拉 + CLI `--profile`），见 3.1 和设计文档 4.12。
- 超时默认值（30 s / 120 s / 600 s / 1800 s）、`.etl` 1 GB 上限和严格档 B 类内联仍需一线试用后调整；首批 `diagnostics.zip` 与 `timings.json` 回填。
- 完整 `.reg` 默认关，推荐分析机用 hive 生成；如果一线坚持目标机生成，可在严格档勾选。
- ETW 在部分系统/provider 上可能不可用或事件量异常；GUI 显示降级原因，`.etl` 大小上限和超时跳过必须明示。
- `win7-gnu` 族（Win7/Server 2008 R2/2012/2012 R2）的 x64 构建已在本地隔离环境验证，但实机尚未验证；x86 6.x 仍待定。在拿到测试机前不承诺。
- 所有输出默认不脱敏（现场已获客户授权）；可选脱敏副本默认关，需要时显式生成。

### 10.4 明确保留的可选能力

- Everything EFU：保留为可选项，供人工复核/手动排查时加载；默认全盘清单使用 USN/递归。
- 原始 `$MFT`：可选项，含已删元数据，成本高。
- 完整 `.reg`：可选项，与 hive/定向 `.reg` 存在冗余。
- 内存 dump / pagefile / hiberfil：可选项，极大。
- 离线 WinPE 流程：可选项，按现场需要使用。

---

## 11. 常见问题

**Q1：`strict` 一定会比 `standard` 慢很多吗？**
不一定。ETW 固定增加 90 s 监控窗口；进程树、MRU、GPO、证书、日志等项的耗时取决于主机规模。GUI 会显示预计耗时，超时项可跳过。一般失陷主机建议 `strict`；只需快速分诊时用 `standard` 或 `quick`。

**Q2：为什么 ETW 默认只在严格档开？**
见 4.1 的说明：权限/会话资源、事件量与性能扰动、实时消费者丢事件风险、provider 兼容性、同遍 JSONL 的时间窗口冲突、会话清理与孤儿风险、隐私/EDR 告警。`standard` 不默认开启，`strict` 默认 90 s、上限 300 s，`.etl` 默认上限 1 GB。

**Q3：Everything 的 EFU 在哪里？**
Everything 是可选项，默认不跑。在 GUI 勾选树中勾选 `inventory.everything`，或用 `--only inventory.everything`；产物为输出根目录的 `everything.efu`，供人工复核时加载。默认全盘清单看 `usn_journal_<vol>.csv` / `inventory\usn_*.jsonl`。

**Q4：完整注册表 `.reg` 在哪里？**
`registry.full_reg` 默认关闭。需要时在严格档/GUI 勾选树中勾选，或用 `--only registry.full_reg`；产物为 `FULL_<hive>.reg`。v0.7 更推荐在分析机用原始 hive 生成，避免目标机二次遍历和冗余。

**Q5：某项被跳过后还能补采吗？**
可以。重新运行对应 collector（GUI 勾选树或 `--only <collector_id>`），或按现场策略补采；不要覆盖已有证据目录，工具会用 `_01`/`_02` 或新时间戳目录。跳过的项在 `manifest.jsonl`、`errors.jsonl`、`summary` 中都有记录。

**Q6：为什么有的文件算哈希，有的不算？**
A 类（小/关键证据）内联 SHA-256；B 类（大但常用）默认 deferred，只记录 size/mtime，入库或分析机再算；C 类（TB 级/原始卷）不算或按 `sampled` 采样。严格档可把 B 类改为内联，但会显示预计耗时并允许超时跳过。`_HASH_MANIFEST.txt` 和 manifest 的 `hash_mode`/`hash_status` 会写清楚。

**Q7：诊断包里有证据吗？**
没有。`diagnostics.zip` 只含日志、manifest、能力矩阵、卷/FS、清单方法、耗时、错误，不含 hive、evtx、浏览器 DB、注册表文本、EFU、MFT、ETL、样本。默认不脱敏（现场已获授权），可放心回传给开发者。

**Q8：采集会修改目标系统吗？**
不会。工具默认只读，写入仅限输出目录、临时目录和归档；不改注册表、不启停服务、不清理恶意项、不删除文件。

**Q9：XP/2003 能跑 Rust 版吗？**
不能。XP/Server 2003 是 NT 6.0 及以下，由瘦启动器转入 legacy bat，使用旧脚本流程；两个 Rust 构建族（`win10+` 与 `win7`）都不覆盖 NT 6.0 及以下。

**Q10：为什么 SECURITY hive 采不到？**
Win10/11 上 `HKLM\SECURITY` 的 ACL 只授 SYSTEM/TrustedInstaller，管理员即使启用 SeBackupPrivilege 也打不开：`RegOpenKeyExW` 返回 5（拒绝访问），备份语义直读文件返回 32（共享冲突），`reg.exe query/save HKLM\SECURITY` 同样被拒。SAM 不受影响（实测可保存）。需要 SECURITY 时用 SYSTEM 上下文（如以 SYSTEM 身份运行采集器）或 VSS 快照离线拷贝（`fidelity.vss_stable`，严格档）；`_STATUS.txt` 会逐项标注失败码。

**Q11：保存 hive 时系统卡几秒正常吗？**
正常。保存 SYSTEM/活跃用户 NTUSER 时配置管理器会刷新注册表，可能造成数秒全局卡顿（实测约 3 s）；严格档 SOFTWARE 约 1 GB 的写入也会有 IO 停顿。建议避开业务高峰执行；卡顿时不要强杀进程，否则可能留下半截 hive 文件。

**Q10：缺 DLL/权限不够会导致整个工具失败吗？**
不会。运行时能力矩阵会禁用对应采集器并记录原因；其他项继续采集。只有输出不可写、磁盘满、基础权限不足等致命错误才会以退出码 2 结束。

**Q11：归档默认加密/分卷/上传吗？**
不。默认只有 zip（严格档）+ `custody.json` + closure 校验；加密、分卷、上传都默认关闭，需要时显式开启。

**Q12：`custody.json` 必须和 zip 一起给吗？**
必须。它是保管链和 closure 记录，缺少它表示归档未完成或校验无法闭合。`diagnostics.zip` 单独交付，不进入证据归档的 closure。

**Q13：Server 2008 / Server 2008 R2 能跑 Rust 版吗？**
分两种情况：Server 2008 R2 是 NT 6.1（与 Win7 同），由 `win7` 构建族（`x86_64-win7-windows-gnu` Tier 3 nightly 构建）覆盖，当前仅 x64（已本地验证）；该构建在拿到测试机实测前不承诺。Server 2008（非 R2）是 NT 6.0，两个 Rust 构建族都不覆盖，只能走 legacy bat。现场请先确认是 R2 还是非 R2（`winver` 或 `systeminfo`）。

**Q14：quick/lite 是单独的命令或 exe 吗？**
不是。它们是同一个 `wininfosc.exe` 内的 profile：GUI 在档位下拉框选，CLI 用 `--profile quick` / `--profile lite`；瘦启动器也可以带这个参数。不存在 `quick.exe`/`lite.exe`，也不会另开命令行工具。

**Q16：为什么有的产物是 0 字节/算失败？**
工具把「预期产物为空」视为失败：主文件为 0 字节或未达该 artifact 声明的最小长度时，manifest 记 `status=failed`、`reason_code=EMPTY_OUTPUT`，并写入 `errors.jsonl`，不会标成 `collected`。常见原因是权限不足、文件被占用、目标路径不存在或采集器降级。可以按 Q5 补采；诊断包会保留完整原因码。

**Q15：磁盘只剩不到 10% 或 2 GB 会怎样？**
打开工具/点击开始时先检测并弹窗告知；运行中每 5 s 和每个大采集器前复查，跌破安全线就停止启动新 job、完成收尾并保留已有证据（`DISK_LOW`，退出码 1）。CLI 默认拒绝在低磁盘下启动，只有显式确认后才继续。`.etl` 另有 1 GB 上限，到限只停止 ETW 会话、保留部分文件，不影响后续采集。

---

## 12. 附录 A：CLI 参数速查

| 参数 | 说明 |
|---|---|
| `--profile <standard|strict|quick|lite|custom>` | 选择档位 |
| `--modules <id,id,...>` | 自定义模块列表（与 GUI 勾选树等价） |
| `--only <id,id,...>` | 仅采集指定 collector |
| `--skip <id,id,...>` | 跳过指定 collector |
| `--capabilities` | 打印能力矩阵后退出 |
| `--timeout <ms>` | 全局超时覆盖 |
| `--timeout-class <name>=<ms>` | 分级超时覆盖（如 `T-M=180000`） |
| `--on-timeout skip|abort|retry` | 超时动作，默认 `skip` |
| `--logs <full|budget|inventory>` | 日志采集策略；`standard` 默认 `budget`，`strict` 默认 `full` |
| `--copy-logs` | IIS/DB 日志总量 >2 GiB 时确认整目录拷贝 |
| `--vss <on|off|auto>` | 卷影快照稳定采集；默认随 profile（strict 开、其余关） |
| `--temp <full|top|inventory>` | 临时目录策略；默认 `top`（顶层+上限+嵌套清单） |
| `--no-interactive` | 无人值守，不弹超时窗 |
| `--zip` / `--no-zip` ✅已实现 | 覆盖打包默认值（`strict` 默认开，其余默认关） |
| `--custody` | 随 `--zip` 自动生成 `custody.json`（输出根 + zip 同名边车），无需单独开关 |
| `--split <MB>` / `--password` | 分卷 / AES-256 加密（Phase 3 可选项，尚未接线，默认关） |
| `verify <archive.zip>` / `--verify <archive.zip>` ✅已实现 | 快速校验归档（Zip64 + custody + 逐条 CRC32 + closure 对账） |
| `--deep` / `--deep-verify` ✅已实现 | 配合 `verify` 使用：流式解压逐文件重算 SHA-256（O(64 KiB) 内存） |
| `--hash-file <path>` ✅已实现 | 对指定样本单遍计算 MD5 / SHA-1 / SHA-256，输出 JSON 并写 `<样本>.hashes.json` |
| `--naming timestamp` | 输出根目录带时间戳 |
| `--verbose` | `collection.log` 写入 DEBUG |
| `--help` | 查看发布版实际参数（输出目录等参数以 `--help` 为准） |

输出目录参数未在 v0.7 中冻结名称；默认输出根目录为工具包目录下的 `Forensic_<IP>_<hostname>\`。使用脚本时请先跑 `--capabilities` 和 `--help` 确认发布版行为。`--profile quick|lite` 与 `standard|strict` 在同一个 exe 内生效，不需要切换可执行文件。

## 13. 附录 B：严格档清单速查

以下项目构成 `strict` 相对 `standard` 的新增/变化；`--only`/`--skip` 时使用 collector ID。

**P1 易失快照扩展**

- `volatile.process_tree`
- `volatile.etw_network`（默认 90 s，上限 300 s）
- `volatile.time_sync`
- `samples.hash_multi`

**P3 事件日志扩展**

- `eventlog.wef`
- `eventlog.sysmon`（存在时）

**P5 网络与安全扩展**

- `network.proxy`
- `network.vpn`
- `network.wifi`
- `network.smb_rdp_winrm_ssh`
- `security.kerberos_lsa`
- `security.certificates`
- `security.bitlocker_tpm`
- `security.sysmon_edr`

**P6 执行痕迹与持久化扩展**

- `execution.mru`
- `execution.wer_crash`
- `execution.setup_logs`
- `persistence.gpo`
- `persistence.office`
- `persistence.protocol`
- `persistence.powershell`
- `fidelity.lnk`（严格档默认开）
- `fidelity.ntfs_meta`（可选，默认关，需显式勾选）

**P7 文件系统与硬件扩展**

- `inventory.disks`
- `filesystem.motw_ads`

**严格档收尾变化**

- 默认开启 zip 归档
- 计算 `evidence_root_sha256`
- `_HASH_MANIFEST.txt` 写逐文件 SHA-256 + `MANIFEST_ROOT_SHA256`
- B 类可改为内联（显示预计耗时，允许超时跳过）
- `fidelity.lnk` 默认开；`fidelity.ntfs_meta` 仍需显式勾选
- `.etl` 上限 1 GB；磁盘安全线 `max(10%, 2 GB)` 启动检测 + 运行中停止

**严格档默认关闭、可手动勾选**

- `registry.full_reg`
- `security.windows_hello`
- `browser.domestic`
- `execution.ide_git`、`execution.docker_vm_db`、`execution.app_caches`、`execution.media_archive`
- `persistence.wsl_containers`
- `fidelity.bsod`
- `filesystem.raw_meta`、`filesystem.windows_old`、`filesystem.package_cache`、`filesystem.vol_caches`、`filesystem.pagefile_hiberfil`、`filesystem.memory_dump`
- `inventory.mft`、`inventory.everything`
- `offline.mount`、`offline.hives`、`offline.evtx`、`offline.filesystem`、`offline.user`

## 14. 附录 C：超时档位与耗时说明

- `T-S`：30 s / 60 s。轻量 API、单文件、短命令。
- `T-M`：120 s / 300 s。多文件、WMI/ESE、用户 profile、注册表 hive、MRU/日志。
- `T-L`：600 s / 1800 s。USN、递归枚举、大 ESE、ADS/ACL、VSS 快照创建/校验、打包。
- `T-XL`：1800 s / 3600 s。完整 `.reg`、原始 MFT、Everything、内存 dump、Windows.old、离线卷。
- ETW：默认 90 s，上限 300 s，超时档 `T-M/L`；`.etl` 默认上限 1 GB，到限停止会话并保留部分事件为 `partial`（`ETL_SIZE_CAP`）。

耗时受主机 CPU/IO、文件数量、卷大小、EDR/AV 扫描、权限和磁盘空间影响。GUI 显示各项预计耗时；CLI 可通过 `--timeout` / `--timeout-class` 调整。超时后默认 `skip`，不会删除已采集证据。

## 15. 文档基线与变更

- 本文基线：`RUST_REDESIGN.md` v1.0（2026-12-21）。
- 严格档清单：以 v0.7 第 4 节中标注「严格」的行 + 第 8.1 节 P0 表为准。
- 档位形态：`standard`/`strict`/`quick`/`lite`/`custom` 是同一个 exe 的 profile；GUI 下拉 + CLI `--profile`；quick/lite 逐项清单已冻结（设计文档 4.12）。
- 打包默认值：`standard`/`quick`/`lite` 默认不 zip；`strict` 默认 zip；加密/分卷/上传默认关；`--zip` 可覆盖。
- ETW 默认值：`standard` 不默认开启；`strict` 默认 90 s、上限 300 s、`.etl` 上限 1 GB。
- 哈希默认值：A 类内联 SHA-256；B 类默认 deferred；C 类不算；严格档可把 B 类改为内联并显示预计耗时。
- 磁盘安全线：`max(10%, 2 GB)`，启动检测并提前告知，运行中跌破停止启动新 job 并收尾（`DISK_LOW`，退出码 1）。
- OS 支持面：`win10+` 族覆盖 Windows 10 / Server 2016 及以上（NT 10.0+，x64 已本地验证，x86 待定）；`win7` 族覆盖 NT 6.1–9.x（x64 已本地验证，x86 待定）；NT ≤6.0 与 x86 主机走 legacy bat。
- 日志默认值：`standard` 整文件不截断，预算 `min(4 GiB, 可用空间 50%)`，超预算转 inventory-only（`LOG_BUDGET`）；`strict` 无总量上限；IIS/DB ≤2 GiB 自动拷贝，>2 GiB 需 `--copy-logs` 或 GUI 确认。
- VSS 默认值：`strict` 默认开（创建/删除/校验快照），其余档默认关；`--vss on|off|auto` 可覆盖。
- Temp 默认值：仅 `%TEMP%` 与 `%SYSTEMROOT%\TEMP` 顶层文件，合并上限 256 MiB/2000 个，超出按 mtime 新→旧取；嵌套目录只写 `temp_inventory.csv`；`--temp full` 才递归全拷。
- 空产物规则：预期产物 0 字节或未达最小长度 → `status=failed` + `EMPTY_OUTPUT`，不得标 `collected`。
- 输出契约：原始二进制 + 文本（`.reg`/`.txt`/`.csv`/EFU）+ JSONL，同一遍采集生成。
- 如实现阶段调整上述默认值，请先更新设计文档，再更新本说明书；现场以发布版 GUI/`--help` 为准。