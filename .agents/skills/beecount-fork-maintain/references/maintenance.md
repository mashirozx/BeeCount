# mashirozx/BeeCount · Android Fork 维护手册

这是 Fork 的长期维护文档，而非已经完成的发布清单。同步时遵循 [Skill 的 CI 预警、第三方接口增量检查与冲突裁决](../SKILL.md)。所有版本、路径和状态以当前工作树、产物和实测为准，不能只凭历史 SHA 判断某个补丁是否还在。

## 当前基线与保护项

- 个人仓库 [mashirozx/BeeCount](https://github.com/mashirozx/BeeCount) 为 `origin`；[TNT-Likely/BeeCount](https://github.com/TNT-Likely/BeeCount) 为只读同步来源 `upstream`。双方主分支均为 `main`。建档时本地 `main` 跟踪 `upstream/main`，不能依赖默认 `git push`。
- 建档时上游基线 `14eb91e`，Fork `3703d12`：已实现 HyperOS 小部件空白及多占一行修复。保护 `WidgetArtwork.kt` 的采样 Bitmap、昼夜资源分流、缺图兜底，以及 `res/xml/*_widget_info.xml` 小号 2×2、中号 4×2、两行最低高度 110dp。不要盲目恢复双图或单图 `Icon.createWithData`，HyperOS 4 两者都曾报 `BAD_VALUE`。旧桌面可能缓存尺寸，需新建实例确认。
- 实测记录：小米 14 Ultra（HyperOS 4）中号图片恢复、小号实际 2×2；Android 17 / API 37 Pixel 选择器显示 2×2、4×2，6 项 Android 原生测试通过。区分选择器预览与实际占格。该轮使用独立 QA 包，不代表新 Fork 正式包已验收。

## 应用与上游边界

- [Fork 提交整理](../SKILL.md#日常开发与同步按功能整理-fork-提交)以减少后续 rebase 工作量为先，按可独立回滚的功能保留最少必要提交。例如，壁纸取色的兼容修复并回动态取色提交；即使同改组件库，从组件库添加小组件仍是可独立回滚的另一项功能。
- 只维护 Android ARM64 APK；保留其他平台源码，不做全局包名替换。尽量将配置和脚本集中到独立文件，减少重放冲突。使用仓库 Git 身份，中文 Conventional Commits，不加 AI 署名。按原项目 [许可证](../../../../LICENSE) 保留作者、版权与许可，公开修改源码，不冒充官方构建，遵守非商业及商标要求。
- `android/app/build.gradle` 的正式 `applicationId` 为 `eu.mashiro.beecount`，Dev Debug 为 `eu.mashiro.beecount.dev.debug`。保留 Kotlin namespace、类名、MethodChannel、应用名和图标。检查**最终 APK** 的合并 Manifest：FileProvider、图片、分享、OpenFile、AndroidX Startup 等 authority 均不得与官方冲突。确认文件分享、安装和小部件能指向本包。
- 暂保留 `beecount://`，包内跳转明确指定本包；第三方未指定包名时可能出现应用选择器。独立沙箱不是数据迁移，不覆盖官方或已有 Dev 的数据库和附件。
## 验收与后续记录

- 按实际范围验证：官方共存、Provider、分享、桌面图片及占格、跳转、更新来源、版本比较、补丁去重和签名一致性。首次上线需用两个连续构建及合成账本验证覆盖升级保留账本、附件和设置；未测写明，不在用户包上执行 Flutter 集成测试。
- 每次 Fork 实现或维护决策变动，同步修订本手册对应段落。在下方按需追加重要同步记录：日期、旧基线 → 新上游、Fork 功能及位置、新 CI 提醒和处理状态、获准丢弃的具体范围与理由、实际验证和待办。未获许可的丢弃记为待决，不能写成已完成。只追加有长期价值的变化；不存聊天原文、凭据、私人路径或用户数据。
