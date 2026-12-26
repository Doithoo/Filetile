<h1 align="center"><img src="https://doithoo.github.io/Filetile/images/filetile.png" width="54" height="54" align="absmiddle" alt=""> Filetile</h1>

<p align="center">
  文件格，免费开源的 Mac 多窗格文件管理器。<br>
  <sub>macOS 26+ &nbsp;·&nbsp; Apple 芯片</sub>
</p>

<p align="center">
  <a href="https://github.com/Doithoo/Filetile/releases/latest/download/Filetile-arm64.dmg"><img src="https://doithoo.github.io/Filetile/images/readme/zh-Hans-download.svg" alt="下载 Filetile Mac 版（DMG）"></a>&nbsp;
  <a href="https://doithoo.github.io/Filetile/zh/#demo-drop-stack"><img src="https://doithoo.github.io/Filetile/images/readme/zh-Hans-demos.svg" alt="观看 Filetile 演示"></a>
</p>

<p align="center">
  <a href="https://doithoo.github.io/Filetile/zh/">官网</a> ·
  <a href="https://doithoo.github.io/Filetile/zh/guide/">指南</a> ·
  <a href="https://doithoo.github.io/Filetile/zh/changelog/">更新</a> ·
  <a href="README.md" lang="en">English</a>
</p>

<a href="https://doithoo.github.io/Filetile/zh/#features">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://doithoo.github.io/Filetile/images/readme/zh-Hans-dark-workspace.webp">
    <img src="https://doithoo.github.io/Filetile/images/readme/zh-Hans-workspace.webp" alt="Filetile 中文界面：项目和照片并排打开，左上角的暂存区已收集两个文件，右侧信息栏正在预览 Alpine.jpg。">
  </picture>
</a>

## 试试暂存区

项目说明和封面照分散在两个文件夹里。用暂存区把它们一起拷贝到交付目录，原件仍留在各自的位置。

1. **并排打开。** 如果只有一个窗格，右键点击空白处，选择「垂直分割（左右）」。在左边展开项目文件夹，在右边选中照片，按 <kbd>⌘4</kbd> 进入画廊，用 <kbd>←</kbd> 和 <kbd>→</kbd> 挑选封面。
2. **边看边选。** 把 `Brief.pdf` 和 `Alpine.jpg` 分别拖进侧栏顶部的「暂存区」。这里只记下文件的位置，原件还在原处。
3. **一次拷贝。** 打开目标文件夹，选中暂存区里的两项，按住 <kbd>⌥</kbd> 拖出，确认提示为「拷贝」后再松手。清空暂存区也不会删除文件。

想直接发到 iPhone？把暂存区里的两项一起拖到「最近」下方的「隔空投送」，再在 macOS 窗口选择接收设备。

[暂存区演示](https://doithoo.github.io/Filetile/zh/#demo-drop-stack) · [隔空投送演示](https://doithoo.github.io/Filetile/zh/#demo-airdrop) · [同一磁盘和跨磁盘拖放有什么区别？](https://doithoo.github.io/Filetile/zh/guide/#files)

## 安装与更新

**Apple 芯片 · macOS 26 或更高版本**。目前不提供 Intel 版。Filetile 可以和访达一起使用。

[下载最新版 DMG](https://github.com/Doithoo/Filetile/releases/latest/download/Filetile-arm64.dmg)，双击打开，将 **Filetile** 拖入「应用程序」。拷贝完成后推出磁盘映像，再从「应用程序」打开 Filetile。

> [!NOTE]
> Filetile 由维护者签名，尚未经过 Apple 公证。首次打开时，若 macOS 提示无法验证开发者，请仅在确认下载来源可信后，前往「系统设置 → 隐私与安全性」点击「仍要打开」。[首次打开与问题排查](https://doithoo.github.io/Filetile/zh/guide/#install)

选择「Filetile → 检查更新…」可以手动升级。也可以在「设置 → 关于与更新」中开启自动更新，由 Sparkle 验证更新签名，并在退出应用时安装。

## 常用功能

每个窗口最多可以分成 [**16 个窗格**](https://doithoo.github.io/Filetile/zh/#demo-panes)，各自保留独立的标签页。拖动分隔线就能调节大小，下次打开时会恢复文件夹、标签页和分割比例。

- **[搜索这台 Mac](https://doithoo.github.io/Filetile/zh/#demo-search)**：按 <kbd>⌘F</kbd> 按名称查找，按 <kbd>⇧⌘F</kbd> 筛选当前窗格。常用条件可以存为[智能文件夹](https://doithoo.github.io/Filetile/zh/#demo-smart-folders)。
- **[画廊选片](https://doithoo.github.io/Filetile/zh/#demo-gallery)**：用方向键切换大图，按住 ⌘ 点击缩略图，挑选多张照片。
- **[浏览 iCloud 云盘](https://doithoo.github.io/Filetile/zh/guide/#sidebar)**：打开应用文稿文件夹，或将指针移到云盘名称上，查看根目录的同步状态。
- **[批量重命名](https://doithoo.github.io/Filetile/zh/#demo-rename)**：先预览 `旅行-001.jpg` 这样的新名字，再整批应用。按 <kbd>⌘Z</kbd> 可以一起撤销。
- **[处理图片](https://doithoo.github.io/Filetile/zh/#demo-images)**：把封面裁成正方形、调整副本尺寸，或一次转换多张图片的格式。
- **[编辑压缩包](https://doithoo.github.io/Filetile/zh/#demo-archives)**：把遗漏的文件直接拖进 ZIP、7z 或 TAR 压缩包，放错了也能单独移除。
- **[比较文件夹](https://doithoo.github.io/Filetile/zh/#demo-sync)**：对照 Mac 和外置硬盘上的两个目录，逐项确认差异和拷贝方向。
- **[连接服务器](https://doithoo.github.io/Filetile/zh/#demo-servers)**：将挂载的 SMB、WebDAV 或 NFS 共享目录和本地文件夹并排打开。
- **[保护文件](https://doithoo.github.io/Filetile/zh/#demo-vault)**：把常用的私密文件放进加密保险库，分享时可以另建带密码的 7z 副本。

初次使用可在「帮助 → 快速上手…」重播引导，按 <kbd>⌘K</kbd> 输入操作名称就能查找命令。

[全部 19 段演示](https://doithoo.github.io/Filetile/zh/#tour) · [组合工具栏按钮](https://doithoo.github.io/Filetile/zh/#demo-toolbar) · [快捷键速查](https://doithoo.github.io/Filetile/zh/guide/#shortcuts)

## 常见问题

<details>
<summary>需要注册账号或联网吗？</summary>

无需注册。整理本地文件可以离线完成，最近访问记录保留在你的 Mac 上。检查更新时会连接 GitHub；使用云盘或网络共享时，由你选择的服务商或服务器处理传输。

</details>

<details>
<summary>一定要开启完全磁盘访问权限吗？</summary>

浏览普通文件夹不需要。macOS 提示时，按需授权相应目录即可。访问废纸篓等受保护的位置时，可能需要完全磁盘访问权限。[检查文件夹权限](https://doithoo.github.io/Filetile/zh/guide/#permissions)

</details>

<details>
<summary>如何切换语言或自定义工具栏？</summary>

在「设置 → 通用」里选择简体中文、英文或跟随系统，完全退出后重新打开即可。右键点击工具栏空白处，可自由组合或拆分按钮，并选择是否显示文字。[工作区设置](https://doithoo.github.io/Filetile/zh/guide/#toolbar)

</details>

## 构建与贡献

Filetile 使用 **SwiftUI 和 AppKit** 构建。在 Mac 上安装 Python 3，并将 Xcode 26 或更新版本设为当前开发工具后，运行：

```sh
git clone https://github.com/Doithoo/Filetile.git
cd Filetile
FILETILE_ADHOC_BUILD=1 python3 scripts/build.py
open .build/pro/Filetile.app
```

首次构建会下载并校验指定版本的 Sparkle。以上命令使用本地临时签名，无需维护者的证书。开发版和已安装的发行版共用偏好设置。

运行 `python3 scripts/build.py --test` 可执行回归测试。反馈问题时，请附上 Filetile 和 macOS 版本、复现步骤、预期和实际结果。向 **Doithoo/Filetile** 提交拉取请求时，请说明改动内容和验证方式。

[反馈问题或建议](https://github.com/Doithoo/Filetile/issues) · [开发指南](docs/DEVELOPMENT.md) · [稳定性与性能实测](docs/STABILITY.md) · [发布流程（英文）](docs/UPDATES.md)

## 许可与致谢

Filetile 由 [Doithoo](https://github.com/Doithoo) 独立维护，采用 [MIT 许可证](LICENSE)。感谢 David Praznik 开发的 [Filetor](https://github.com/davidpraznik/Filetor)，Filetile 在其基础上发展而来。Filetor 原图标由 David Praznik 设计，Filetile 使用独立设计的图标。

Sparkle 和可选的 libwebp 保留各自的许可证。加密副本使用内置的独立 7-Zip 程序，作者为 Igor Pavlov。[7-Zip 许可声明](Filetile/SevenZip.bundle/Contents/Resources/LICENSE.txt) · [对应版本源码](https://github.com/ip7z/7zip/releases/tag/26.06)
