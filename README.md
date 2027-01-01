# ScreenHiDPI

在 Mac 菜单栏为外接显示器选择 **2× HiDPI** 分辨率和刷新率。确认一次后，应用会记住每块屏幕的选择，在登录、唤醒或重新连接时尝试恢复。

**[下载 ScreenHiDPI v0.1.1 通用安装包（DMG）](https://github.com/MichaelSongDev/ScreenHiDPI/releases/download/v0.1.1/ScreenHiDPI-0.1.1-universal.dmg)**　·　[发布记录与校验文件](https://github.com/MichaelSongDev/ScreenHiDPI/releases/latest)　·　[English](README.en.md)

适用于 macOS 13 及以上版本。Apple 芯片和 Intel Mac 共用一个安装包。使用菜单栏应用无需编译，也无需安装 Xcode 或 Python。

## 安装与使用

### 通过 Homebrew 安装

使用[独立 Homebrew 软件源](https://github.com/MichaelSongDev/homebrew-tap)一行安装。Homebrew 会自动添加软件源，下载并校验正式版 DMG。

```sh
brew install --cask michaelsongdev/tap/screenhidpi
```

**旧版软件源用户**　原有安装仍能更新，不必重复安装。如要迁移，先退出应用，执行 `brew uninstall --cask michaelsongdev/screenhidpi/screenhidpi`，再执行上面的一行安装命令。请勿使用 `--zap`，以保留偏好设置。

安装后从「应用程序」打开 ScreenHiDPI。若已通过 DMG 手动安装，先退出应用并移走原有的 `ScreenHiDPI.app`，再由 Homebrew 接管。两种方式使用相同的安装包，首次打开时的 macOS 安全检查也相同。

**更新**　退出 ScreenHiDPI 后运行

```sh
brew update
brew upgrade --cask michaelsongdev/tap/screenhidpi
```

**卸载**　如曾添加自定义分辨率，请先按下文恢复型号配置。关闭「登录时启动」并退出应用，再运行

```sh
brew uninstall --cask michaelsongdev/tap/screenhidpi
```

### 通过 DMG 安装与首次使用

1. 打开下载的 `.dmg`，把左侧的 **ScreenHiDPI** 拖到右侧的 **Applications（应用程序）** 文件夹。复制完成后推出磁盘映像。
2. 从「应用程序」打开 ScreenHiDPI。点击菜单栏里的 **2×**，选择外接屏、分辨率和刷新率。应用常驻菜单栏，没有主窗口。
3. 切换模式后，在 **15 秒内**点「保留并记住」。超时会尝试恢复原模式。带勾的条目代表当前模式，点击它可以直接记住。
4. 如需开机自动运行，在菜单中勾选「登录时启动」。若系统要求确认，请在「系统设置」的登录项中允许。

> **首次打开**　这个实验版采用本地临时签名，尚未使用 Developer ID 签名或通过 Apple 公证。如果 macOS 提示无法验证开发者，请先核对下载来源和校验值。确认信任后，可以按 [Apple 官方说明](https://support.apple.com/zh-cn/102445) 在「系统设置 → 隐私与安全性」中选择「仍要打开」。若提示文件已损坏或包含恶意软件，请停止安装。

<details>
<summary>如何校验下载的 DMG？</summary>

把发布页中的 DMG 和同名 `.sha256` 文件下载到同一目录。若文件位于「下载」文件夹，打开终端并运行

```sh
cd ~/Downloads
shasum -a 256 -c ScreenHiDPI-0.1.1-universal.dmg.sha256
```

结果为 `OK` 表示文件与发布的校验值一致。如不一致，请不要安装。

</details>

## 支持范围

- 应用只列出启用扩展桌面的外接屏，跳过内屏和镜像屏，不调整色彩、亮度、EDID 或显示器固件。
- 支持按显示器标识和旋转角度分别保存设置。系统仍提供相同尺寸和刷新率时，才会恢复。更换接口或转接器后，可能需要重新选择。请避免让多个工具同时自动管理同一屏幕。
- 不限显示器品牌。具体可选档位取决于系统、芯片、接口和面板。以 1728 × 972 的 2× 模式为例，系统报告的渲染尺寸为 3456 × 1944，最终输出仍可为 1920 × 1080。缩小采样可能增加 GPU 负担或柔化细节。HiDPI 无法增加物理像素或开启 ProMotion。

## 菜单里没有合适的分辨率

先确认屏幕使用扩展模式。如果系统没有提供所需档位，安装包内附的可选工具可以请求额外分辨率。它需要 **Python 3**，无需编译。macOS 可能忽略新增的档位。

<details>
<summary>高级操作 · 预览、安装和撤销自定义分辨率</summary>

工具会修改 `/Library/Displays/Contents/Resources/Overrides` 下的型号配置，**影响本机所有用户及所有厂商编号、产品编号相同的显示器**。安装或恢复时需要管理员权限。建议先确保还有一块可用屏幕。

先在菜单里找到显示器名称旁边的编号。以下以编号 **7** 的 1920 × 1080 屏幕为例。请替换为实际编号和适合面板比例的逻辑尺寸。即使屏幕竖放，也按面板未旋转时的方向填写。

```sh
cd /Applications/ScreenHiDPI.app/Contents/Resources
python3 override.py plan 7 1728x972 1600x900
```

如果使用源码，将第一行换成在仓库根目录运行 `cd tools`。预览不会写入文件。核对型号、路径、渲染尺寸并保存输出的恢复命令后，再执行安装。

```sh
python3 override.py install 7 1728x972 1600x900
```

用普通账户运行，按提示输入厂商和产品编号确认。脚本仅在操作系统文件时调用 sudo。工具合并已有缩放记录，在 `/Library/Application Support/ScreenHiDPI` 中备份原文件内容。遇到符号链接、非 root 持有的配置或待恢复的备份时会拒绝覆盖。重新连接显示器或重启后，从 **2×** 菜单选择实际可用的模式。

**恢复型号配置**　先停止自动恢复并退出应用。使用安装时输出的恢复命令，即使显示器已断开也可执行。下面的编号为示例，请替换为实际编号。

```sh
python3 override.py restore aaaa:bbbb
```

若文件已被其他程序修改，恢复会中止并保留备份。恢复后重新接入或重启。单独删除应用不会撤销型号配置。

</details>

## 停用与卸载

在对应屏幕的菜单中点「停止自动恢复此模式」，取消「登录时启动」并退出。退出会保留当前显示模式，可在「系统设置 → 显示器」中切换回来。若遇到持续黑屏，请先断开外接屏。如果安装过自定义分辨率，请先按上文恢复，再从「应用程序」删除 ScreenHiDPI。

## 自动构建与发布

[查看 GitHub Actions](https://github.com/MichaelSongDev/ScreenHiDPI/actions/workflows/release.yml) · [查看工作流](.github/workflows/release.yml)

- 推送到 `main`、提交面向 `main` 的拉取请求，或在 Actions 页面手动运行工作流，都会编译、测试并打包通用 DMG。测试产物保留 3 天，普通构建不会创建 Release。
- 维护者发布时，先更新 `Sources/Info.plist` 中的 `CFBundleShortVersionString` 和构建号 `CFBundleVersion`，合并到 `main`。在对应提交上创建并推送 `vX.Y.Z` 标签，版本必须与应用一致。
- 标签构建通过后，工作流将 DMG 和 SHA-256 文件发布到 GitHub Releases，再更新本仓库的 Homebrew Cask 和中英文下载链接。只有发布任务拥有仓库内容写入权限，使用 GitHub 自动提供的令牌。
- [独立 Tap 的同步任务](https://github.com/MichaelSongDev/homebrew-tap/actions/workflows/sync.yml) 每 30 分钟检查一次正式版，并验证 DMG、校验文件及 GitHub 记录的摘要。同步可能延迟，维护者可手动触发。无需跨仓库写入令牌。

- 如果 Release 已成功发布而同步失败，可以重跑失败任务。工作流会取回已发布的文件并校验，不会替换已发布的安装包。若主分支保护规则禁止直接推送，需由维护者审核并合并相应更新。

## 从源码构建

仅开发者需要这一步。安装 Apple 命令行开发工具后运行

```sh
git clone https://github.com/MichaelSongDev/ScreenHiDPI.git
cd ScreenHiDPI
make list
make run
```

`make list` 只读取显示模式。`make test` 运行原生模式检查和模拟文件操作测试。要生成通用 DMG 和 SHA-256 校验文件，请在项目根目录运行

```sh
python3 -m venv build/package-env
build/package-env/bin/python3 -m pip install -r Packaging/requirements.txt
make dmg
```

构建产物位于 `build/`。目前已在 Apple 芯片 Mac 和一块竖放的 1080p 外接屏上验证模式枚举与菜单构建。Intel 实机运行、模式切换、登录注册和管理员安装流程仍待完整验证。

[模式筛选](Sources/Modes.h) · [菜单栏应用](Sources/main.m) · [自定义分辨率工具](tools/override.py) · [打包配置](Packaging/dmg.py)
