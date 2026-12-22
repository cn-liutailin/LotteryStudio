# LotteryStudio 的 Git 版本管理

在 GitHub Desktop 中选择「文件 → 添加本地仓库」，选中包含本文件所在 docs 目录的源码根目录，即 Source/LotteryStudio。这里同时包含 Godot 工程、网页、测试和相机源码。Windows 运行目录、活动数据库和发行压缩包在仓库外。

## 版本与分支

- main 是当前开发分支。提交前用 `git status --short` 和 `git diff` 核对改动，只暂存本次修改的文件。
- 发布前在独立测试目录完成验证，提交源码后按软件版本创建带说明的标签，例如 `git tag -a v0.3.4 -m "LotteryStudio 0.3.4"`。这个命令仅用于实际发布对应的新版本。
- archive/0.2.3 保留此前回退的 0.2.3 系列。主线从 v0.2.2 继续到便携版，再进入 0.3 系列。
- 导入 Git 之前的历史由本机 15 份源码压缩包整理而成。提交时间为导入时间，提交说明记录原包路径和 SHA-256。13 个发行版本有独立标签，另两份便携版中间快照保留在主线。

## 对比与恢复

在源码根目录打开 PowerShell。以下命令依次列出版本、对比大屏代码、将旧版本检出到独立目录。最后一条仅在需要恢复旧版时运行，目标目录需空闲。

```powershell
git tag --list --sort=-version:refname
git diff v0.3.2 v0.3.3 -- godot/ui/stage.gd
git worktree add --detach ../LotteryStudio-v0.3.2 v0.3.2
```

干净检出的源码不含编译生成的 LotteryCamera.exe。如需在新目录使用扫码功能，可在安装 Windows SDK 后运行 camera/build.ps1，或从同版本的正式包复制 camera/LotteryCamera.exe。现场运行前请单独备份主程序旁的 data 目录。切换 Git 版本不会恢复或回退活动数据。

## 发布前检查

仓库内的 web/config/events.json 是公开网页配置，正式包默认留空。准备活动时可在独立部署目录替换配置。提交网页前检查配置、活动链接和问卷地址是否适合公开。原始答卷、真实名单、个人票根、密钥及备份留在仓库外。tests/rehearsal.csv 只存放自动生成的虚构测试数据。
