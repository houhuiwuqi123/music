# AURU MUSIC 云端归档

本文件记录工作流参数。Apple 端的首个工作流需要在 Xcode 中创建。仓库中的 ci_scripts 只有在工作流启动后才会执行。

## 首次连接

1. 在 Xcode 的 Accounts 中登录具有相应团队权限的 Apple 账号。核对 Team ID 为 `69GLHCQRGL`，App ID 为 `com.jiabin.aurumusic`，已启用 ShazamKit。
2. 打开 `MusicPlayer.xcodeproj`，选择共享方案 `AURU MUSIC`。在 Product → Xcode Cloud → Create Workflow 中选择对应 App。如果已有工作流，在 App Store Connect 的 Xcode Cloud → Manage Workflows 中编辑。
3. 为 Xcode Cloud 授权 GitHub 仓库 `houhuiwuqi123/music`，仅选择这个仓库。确认发布分支已推送，再选择首次构建的分支。不要从仍含旧密钥的 main 构建。

## 工作流参数

| 项目 | 设置 |
| --- | --- |
| Name | AURU MUSIC App Store |
| Start Condition | Branch Changes，仅 codex/app-store |
| Environment | 最新正式版 Xcode，至少 26，兼容的 macOS |
| Action | Archive，iOS，AURU MUSIC，Release |
| Distribution Preparation | TestFlight and App Store |
| Post-Actions | 首次暂不自动分发给测试组 |
| Build Number | 在 Xcode Cloud 设置中核对下一个编号，高于该版本已上传的编号，1.0.8 (1) 已上传后下一次应为 2 |

## 验收

- 核对日志中的分支和提交。ci_scripts/ci_post_clone.sh 检查隐私清单、工程、传输模块和识曲凭据。归档要求 iOS 26 SDK 或更高版本。
- 待 TestFlight 出现已处理的构建，真机检查文件导入、锁屏播放、识曲、广场开关、举报和拉黑。
- 核实公开隐私页和支持页、审核联系方式、隐私申报、出口合规、年龄分级及各地区所需资料。发行范围选择除中国大陆外的所有可用地区，保留香港、澳门和台湾。
- 在 App Store Connect 为 1.0.8 选择验证过的构建并提交审核。归档成功不会自动提交审核。

[Apple 首次配置说明](https://developer.apple.com/documentation/xcode/configuring-your-first-xcode-cloud-workflow)
