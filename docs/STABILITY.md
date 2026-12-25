# Filetile 稳定性评估 / Stabilization

## 工作区交互回归 / Workspace interaction checks

| 操作 / Scenario | 应有结果 / Expected behavior |
| --- | --- |
| 两个窗格查看同一目录 / Same folder in two panes | 仅发起操作的窗格编辑名称；列表原位编辑，图标和画廊使用小窗口。Only the initiating pane renames. Return submits and Esc cancels. |
| 刷新与筛选 / Refresh and filtering | 保留仍显示的选择；文件消失、失去标签或读取失败后不再对它执行快捷键。Only visible selections survive a completed refresh. |
| 标签、最近项目、智能文件夹和递归搜索 / Virtual locations | 比较、同步、终端和目录扫描不能操作之前的文件夹。Folder tools never use an unrelated backing path. |
| 右键、工具栏、命令面板 / Action entry points | 检查空选择、混合选择、无有效目标窗格；不支持的操作不可用。Check empty and mixed selections and missing destinations. |
| 项目与报告 / Projects and reports | 新建项目不得随窗格切换而改写目标；显示报告结果时应滚动到并选中文件。Preserve creation scope and reveal the exact report item. |

隔空投送还应检查：空选择时在访达中浏览设备；选中文件夹及其子项时只发送一次；拖放时不夹带其他选择；连续两次取消后仍能重新打开。使用两台设备另行确认传输和接收，自动测试不发送文件。AirDrop tests use an isolated service. Verify device discovery, repeat cancellation and real transfers separately.

运行完整检查：<code>python3 scripts/build.py --test</code>。针对上述场景可单独运行：

~~~sh
python3 scripts/build.py --test --airdrop-only
python3 scripts/build.py --test --cloud-only
python3 scripts/build.py --test --polish-only
python3 scripts/build.py --test --navigation-scene --rename-scene
~~~

在开启 Spotlight 的 Mac 上，还可运行以下两组实测。它们在「下载」中临时创建随机命名的测试目录，结束时移除。These checks use temporary Downloads fixtures to exercise live indexing.

~~~sh
python3 scripts/build.py --test --smart-folders-live
python3 scripts/build.py --test --navigation-scene --global-search-live
~~~

全局搜索需要检查「在文件夹中显示 → 返回 → 立即重搜 → 回车打开」。本轮英文窗口联测曾在等待批量重命名窗口成为键盘输入窗口时超时一次，同一程序重跑通过。复测时关注弹窗焦点与前台窗口切换。Watch for sheet focus when switching windows: the combined run timed out once waiting for the batch rename sheet to become key, then passed on the same binary.

窗口测试需要已登录的图形桌面。临时目录无法代替真实外接盘、断线的网络共享或完整的 Spotlight 索引；发布前请单独验证这些环境。Window checks require a desktop session. Verify removable media, interrupted network shares and live indexing separately.

## 0.38.0 正式发布 / Release verification

构建 91 通过 1,296 项检查：主回归 1,098 项、首次启动 3 项、英文窗口 95 项、中文专项 38 项、中文窗口 62 项。磁盘映像为 7,579,679 字节，自动更新 ZIP 为 7,272,309 字节。下节性能数据来自开发期间的对照构建，并非最终安装包大小。

Build 91 passed 1,296 checks. The published DMG, ZIP and signed appcast
match the local release artifacts. AirDrop tests cover selection and handoff
to the sharing service, not a transfer between two physical devices.

## 0.38.0 开发期间的工作区优化对照 / Local performance comparison

同一台 Apple M1（16 GB），同一份基准脚本，对照修改前的工作区（Swift `-O`）和优化工作区（`-Osize`，链接时移除未用代码）。使用本机临时目录，4,937 个空白 TXT 文件和 63 个文件夹。每次预热一轮，表内为接下来五次的中位数。不同格式、外接盘、网络盘和冷缓存的结果会不同。

| 模型操作 | 优化前 | 优化后 |
| --- | ---: | ---: |
| 读取 5,000 项及元数据 | 385.63 ms | 144.30 ms |
| 名称自然排序 | 105.54 ms | 18.01 ms |
| 修改日期降序 | 44.86 ms | 1.05 ms |
| 从已排序列表筛选文件夹名称后清空筛选 | 113.04 ms | 3.40 ms |
| 获取应用大小扫描请求 100 次（无应用包） | 7.00 ms | 0.54 ms |
| 已准备的组合筛选条件 | 6.96 ms | 6.37 ms |
| 准备 63 个同级文件夹的批量操作 | 6.06 ms | 6.37 ms |

复测命令：

```sh
python3 scripts/build.py --benchmark
/usr/bin/time -l .build/pro/BrowsingBenchmark --stress
```

第二条命令包含创建、预热、基准、100 轮读取/排序/筛选及清理。总耗时 61.73 → 18.70 秒，用户态与系统态 CPU 时间合计 60.21 → 18.57 秒；峰值 RSS 49,905,664 → 43,057,152 字节。优化后第 40～100 轮的四次采样均为 41,320,448 字节。RSS 不等同于独占内存，短时稳定也不能证明不存在泄漏。

**完整应用。** 签名应用内普通文件合计 14,492,766 → 13,041,470 字节（不重复计算符号链接），主程序 5,579,840 → 4,128,544 字节。优化后的同一份模型代码使用速度优先构建时，读取和名称排序分别为 139.03 和 16.49 毫秒；体积优先构建在这两项各多花约 5 和 1.5 毫秒。保留完整图标、解压和更新组件。

在本机恢复同一工作区，从发出打开命令到检测到首个窗口，普通重开各采一次为 819 → 779 毫秒，安装后首次启动为 1,565 毫秒，不据此判断冷启动有改善。工作区恢复后，进程物理内存占用约 102.1 → 101.9 MiB，短时空闲采样均约 0.18% CPU。主回归 965 项、英文窗口 69 项、中文专项 38 项、中文窗口 38 项通过。原生拖放测试先前在完整流程中超时，改为等待系统协商后释放鼠标，仍核对文件内容、移动结果和反馈次数。

**English:** The table measures model work on a local, warm 5,000-entry text fixture, not time to render a window. Common types avoid redundant system lookups. Stable sorts move indices and reuse ordered roots while filtering. Large directory reads prepare common orders in the background; changed sort options or newer loads invalidate those results. The stress run includes setup and cleanup. It does not model network volumes, media decoding or a full day of use. The signed app shrank from 14.49 to 13.04 MB. Idle footprint remained around 102 MiB in the restored workspace.

## 0.36.0 工作区与搜索 · 2026-12-12

使用本机临时目录中的 4,937 个文件和 63 个文件夹，运行优化构建 `python3 scripts/build.py --benchmark`。预热后取五次中位数，以下是本次采样，不与旧版可执行文件跨版本比较。

| 场景 | 耗时 |
| --- | ---: |
| 读取 5,000 项元数据 | 407.43 ms |
| 按名称排序 | 112.05 ms |
| 同一组扩展名、文件名和日期条件，每项单独准备 | 27.52 ms |
| 同一组条件，每次筛选准备一次 | 7.11 ms |
| 已排序结果读取 10,000 次（总耗时） | 3.76 ms |

另运行 `.build/pro/BrowsingBenchmark --stress` 连续读取、排序和筛选 100 次。第 20、40、60、80、100 次的进程驻留内存均为 52,101,120 字节，峰值 53,821,440 字节。该测试覆盖窗格数据模型，不含缩略图、完整窗口或长时间网络访问。后退记录按标签页保存在内存中，最多 64 步；已关闭的保险库不应从历史中重新打开。

**English:** On this Mac, preparing the filter once per 5,000-entry listing took 7.11 ms versus 27.52 ms when preparing the same conditions for each item. This comparison isolates filtering, not end-to-end browsing. Five memory samples remained flat over 100 listing cycles; this is a model stress test, not a day-long UI soak.

## 0.34.3 发布验证 · 2026-12-10

发布构建 83 的本机回归通过 886 项基础检查、36 项英文真实窗口检查、35 项中文专项检查及 3 项中文真实窗口检查。工具栏专项在 1200 和 780 点宽的窗口切换文字，检查按钮的水平位置和溢出菜单。签名 ZIP 为 7,264,550 字节，包内普通文件合计 13,971,509 字节。以下性能数据仍是 0.29.x 的历史实测，不代表在 0.34.3 上重新跑过基准。

## 历史基线

**2026-12-03 · 0.29.3 → 0.29.4 · Apple M1、macOS 27.2.1、arm64。** 当前目标是把已有的文件操作做得可预测。0.29.4 是维护版本；不同文件系统、系统版本和长时间运行仍需要实际使用验证。

**English:** This maintenance cycle focuses on consistent file destinations, responsive selection and repeatable releases. The figures below are local warm-cache medians, not guarantees. Before 1.0, repeat the disk, network, accessibility and upgrade scenarios below on more than one Mac.

## 产品判断

多窗格、标签页和可展开的目录树是最值得保护的组合：在同一窗口比较目录，选中明确的目标，再进行操作。风险集中在同一种操作有多个入口，而两个视图分别由 AppKit 和 SwiftUI 绘制。

- **位置与结果。** 普通文件夹是一个位置，最近、标签、跨子目录的搜索是来自多个位置的结果。后者可以复制所选文件或明确拖到一个文件夹，却没有默认粘贴位置。此版本让列表、图标、空白区域、粘贴快捷键以及新建入口使用同一个窗格规则；仅在当前文件夹内按名称筛选仍可粘贴。操作时会再次检查目标。
- **界面密度。** 保留现有工具栏、自定义顺序和快捷键。本轮没有再加按钮。下一轮应观察新用户能否在没有说明的情况下完成“展开→多选→移动→撤销”，再决定是否调整菜单分组。
- **可访问性。** 中文和英文都有自动检查；这不等于完成 VoiceOver 验收。还需用键盘和 VoiceOver 走一遍窗格切换、标签关闭、冲突选择以及撤销，确认焦点停在预期位置。

## 性能基线

同一台 Mac、本地临时目录，使用发布优化参数 `-O`，4,937 个空文件、63 个目录，含数字和中文名称。每种实现预热一次再取五次的中位数。运行 `python3 scripts/build.py --benchmark` 可重建这一场景，不访问用户文件或清除系统缓存。

| 测量（毫秒） | 0.29.3 | 0.29.4 |
|---|---:|---:|
| 读取 5,000 个条目及元数据 | 383.09 | 382.52 |
| 在窗格模型进行首次名称排序 | 145.52 | 105.85 |
| 准备 63 个同级文件夹的批量操作，未开始传输 | 277.27 | 6.09 |

排序仍使用 Foundation 的自然比较；原有的升降序、文件夹优先以及中英文名称都有对照测试。批量选择中，只有能证明为同级的项目才跳过父子关系检查。混合深度的选择仍走完整检查。刷新没有选中项的窗格时，不再为整棵展开树创建用于比对选择的 URL 集合。菜单复用已读到的文件类型。

这里测的是模型阶段，不包含图标解码、首屏绘制、网络延迟或实际复制字节。读取元数据基本持平。5,000 项的排序仍占用约 0.1 秒；若后续实测超大目录的首次绘制有明显停顿，优先研究可取消的后台排序，并验证改动不会使旧结果覆盖新排序。对单次 RSS 样本不作内存泄漏判断。

## 安装体积与交付

0.29.3 ZIP 为 7,151,035 字节；应用内普通文件合计 13,694,244 字节（不重复计算符号链接，不等于 APFS 分配空间）。主要部分：主程序 4.80 MB、7-Zip 3.03 MB、Sparkle 2.90 MB、图标资产目录 2.75 MB，均为十进制单位。图标涉及 Dock、调度和应用列表的不同显示场景，单靠压缩率不足以证明应该更换。

此后发布脚本在 `release.json` 中记录该版本的 ZIP 和应用字节数，方便比较。正式包从空目录构建，测试使用单独的资源目录，避免旧文件混进新包或测试改写已签名的构建产物。发布前核对 Xcode 与脚本的产品身份、版本、更新密钥和最低系统版本；GitHub 的轻量检查无需私钥。完整的 UI、签名与安装检查仍在 Mac 上运行。

## 本次发布的验收记录

| 0.29.4 正式包 | 本次结果 |
|---|---|
| 体积 | ZIP **7,153,044 字节**；应用普通文件 **13,694,788 字节**。与 0.29.3 相比分别增加 2,009 字节和 544 字节。 |
| 功能与界面 | 主回归 861 项；另有英文窗口导航 36 项、中文专项 35 项、中文窗口 3 项。 |
| 外置盘 | 在实际连接的 exFAT SSD 上只用临时数据测试：从外盘拖入内置 APFS 目录默认复制，源文件保留，两端测试内容一致，成功提示一次。没有做传输中拔盘测试。 |
| 升级 | 8 种隔离的 Sparkle 场景通过：正常升级、签名迁移、更名、自动安装、篡改包、篡改索引、无更新、更新源不可达。公开 ZIP 及索引签名通过；macOS URLSession 从默认更新地址读到的索引与签名产物逐字节相同。 |
| 本机替换 | 使用公开下载包替换并正常启动，验证签名身份、工作区和自定义工具栏保持不变。 |
| 启动与驻留 | 从调用 `open` 到首次检测到主窗口 **1.20 秒**（升级后一次正常启动，检测间隔约 20 毫秒，非冷启动对比）。恢复该工作区后，四个相隔两秒的进程样本均为 **155.5 MiB RSS、0.0% CPU**。这不是持续负载、应用独占内存或泄漏测试。 |

## 工程与稳定版准入

主要维护风险是 `FileTableView`、`PaneModel`、`Commands` 和 `AppModel` 同时承担界面、状态和文件操作。今后先给行为补回归，再随需求提取单一职责。这次提取的是“当前窗格有无隐式目的地”，没有整体重写文件管理器。

| 优先级 | 进入 1.0 前需要的证据 |
|---|---|
| P0 · 文件完整性 | 内置 APFS、外置 APFS/exFAT、真实 SMB 分别测试复制、移动、重名、取消和撤销；传输中断开磁盘或网络后，源文件完整，有可理解的错误，重新连接能继续使用。任何已知的误删、错写、覆盖或丢失撤销记录都阻止晋级。 |
| P0 · 升级与恢复 | 在另一台 Mac 或干净账号完成首次安装、授权、跨版本更新及重启。验证签名身份、自动更新开关、自定义工具栏、窗格、标签与语言保留。不把开发机上的签名验证当作所有机器的权限保证。 |
| P1 · 交互与资源 | 在最低支持的 macOS 26 和 macOS 27 上检查窗口、预览、菜单与键盘焦点。用固定数据重复打开和关闭窗格、批量展开、预览，再退回同一布局；记录首次窗口、峰值和回落后的内存及空闲 CPU。重点覆盖大量文件、慢盘与长会话。 |
| P1 · 日常观察 | 建议冻结新增功能，至少 1–2 周用这个版本作主文件管理器，收集中英文反馈。无未解决的可复现崩溃、数据问题或阻断日常操作的回归后，再考虑 1.0 候选版。 |

维护者复测：`python3 scripts/build.py --test`（功能与双语窗口）、`python3 scripts/test-updater.py`（隔离的更新安装与错误场景）、`python3 scripts/build.py --benchmark`（耗时）。不要在唯一一份真实数据上做拔盘或断网测试。
