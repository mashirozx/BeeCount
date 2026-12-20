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
## 本地外部接口报告

- **位置与用途**：`.docs/beecount-external-requests.html` 是本机离线源码清单，不是 QA 报告。保留现有中文页面、搜索和筛选，不将其加入 Git、公开附件或发布包。新 checkout 缺失时按当前源码重建；基线不明或历史因 rebase 改写时，核对等价文件树或重新盘点，不能只更新 SHA。
- **更新时点**：每次拉取上游，完成 CI 预检后对照已同步基线与固定的上游 SHA。尚未重放时将待同步变化单列，不混入当前版本统计；重放完成后按最终 Fork 代码复核并清除待同步标记。每次新增功能也要复查增删改，包括本地入口复用旧接口、SDK 更新、默认地址变化及回退逻辑。核对后记录日期、实测源码基线和结论；未提交的代码注明工作树状态，提交或重排后核实最终 SHA。无变化也记录已复核，不把未检查写成无变化。
- **收录边界**：排除自建 BeeCloud API。仅靠用户提供服务器地址才可用的服务（如无预设地址的 WebDAV、S3、Supabase、自定义 AI）不列入。按调用路径判断，不按服务名一刀切。应用或实际使用的 SDK 提供内置、预填、默认或回退服务地址时保留对应路径，即使另需密钥或用户可修改地址。示例、输入提示、仅默认端口或桶名不是默认服务。App 自带的官网文档、帮助跳转及内置功能加载的动态外链单独判断。上游重放前的聊天预检仍只排除自建 BeeCloud API。
- **复核要求**：逐项维护 URL 模板、方法、服务、触发条件、用途、数据类别、风险与源码位置，不写真实凭据、私人地址或用户数据。同步更新范围说明、附录、唯一 URL 数、分类及风险计数和筛选选项，离线验证搜索、筛选和重置。交付时给出本地路径和变化摘要。

## 主分支直推

`mashirozx/BeeCount` 的长期历史是上游基线加可独立回滚的 Fork 提交。上游使用 rebase 同步，同一需求的后续修改会归并回原提交，因此不通过 PR、合并提交或整批 squash 交付。日常开发不必为了推送而同步上游。

1. **锁定远端基线。** 核对 `origin` 的 fetch 与全部 push 地址均只指向 `mashirozx/BeeCount`，`upstream` 仅用于读取。改写前在干净的本地 `main` 上执行 `git fetch --no-tags origin refs/heads/main:refs/remotes/origin/main`，记录 `expected=$(git rev-parse --verify 'refs/remotes/origin/main^{commit}')` 和改写前 HEAD，保留本地恢复引用。用 `git merge-base --is-ancestor "$expected" HEAD` 核对原历史已包含远端提交；如已变基则以保存的改写前历史核对。远端有未知差异、无法证明已整合或工作区有无关改动时先停下，不覆盖。
2. **整理和验收。** 如本次也要拉取上游，先执行 [CI 与第三方接口预检](../SKILL.md#同步上游先预检再重放)。按功能自动归并本次涉及的修正、测试及冲突修复，独立功能分开提交，不仅凭标题、类型或文件相同合并。核对 `range-diff`、文件树和测试结果，按最终提交登记本地验收报告。纯文档或流程变更按范围验证即可。
3. **直推。** 用户授权更新主分支后，确认本地 `main` 指向已核验的交付 SHA，且 `git ls-remote --exit-code origin refs/heads/main` 仍返回步骤 1 的 SHA。仅执行以下定向推送，不用裸 `--force` 或隐式租约：

   ```sh
   git push --force-with-lease="refs/heads/main:${expected:?缺少已核实的远端基线}" origin refs/heads/main:refs/heads/main
   ```

4. **回读。** 租约失败或分支保护拒绝时停止并报告，不自动换新 SHA 重试、不绕过保护、不回退到开 PR。成功后核对远端 `main` SHA 与已测提交一致，报告旧、新 SHA、归并关系、验收结果和自动发布状态。推送成功不代表发布成功。

## 验收与后续记录

- 按实际范围验证：官方共存、Provider、分享、桌面图片及占格、跳转、更新来源、版本比较、补丁去重和签名一致性。首次上线需用两个连续构建及合成账本验证覆盖升级保留账本、附件和设置；未测写明，不在用户包上执行 Flutter 集成测试。
- 每次 Fork 实现或维护决策变动，同步修订本手册对应段落。在下方按需追加重要同步记录：日期、旧基线 → 新上游、Fork 功能及位置、新 CI 提醒和处理状态、获准丢弃的具体范围与理由、实际验证和待办。未获许可的丢弃记为待决，不能写成已完成。只追加有长期价值的变化；不存聊天原文、凭据、私人路径或用户数据。
