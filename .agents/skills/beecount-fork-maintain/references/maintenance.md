# mashirozx/BeeCount · Android Fork 维护手册

这是 Fork 的长期维护文档，而非已经完成的发布清单。同步时遵循 [Skill 的 CI 预警、第三方接口增量检查与冲突裁决](../SKILL.md)。所有版本、路径和状态以当前工作树、产物和实测为准，不能只凭历史 SHA 判断某个补丁是否还在。

## 当前基线与保护项

- 个人仓库 [mashirozx/BeeCount](https://github.com/mashirozx/BeeCount) 为 `origin`；[TNT-Likely/BeeCount](https://github.com/TNT-Likely/BeeCount) 为只读同步来源 `upstream`。双方主分支均为 `main`。建档时本地 `main` 跟踪 `upstream/main`，不能依赖默认 `git push`。
- 建档时上游基线 `14eb91e`，Fork `3703d12`：已实现 HyperOS 小部件空白及多占一行修复。保护 `WidgetArtwork.kt` 的采样 Bitmap、昼夜资源分流、缺图兜底，以及 `res/xml/*_widget_info.xml` 小号 2×2、中号 4×2、两行最低高度 110dp。不要盲目恢复双图或单图 `Icon.createWithData`，HyperOS 4 两者都曾报 `BAD_VALUE`。旧桌面可能缓存尺寸，需新建实例确认。
- 实测记录：小米 14 Ultra（HyperOS 4）中号图片恢复、小号实际 2×2；Android 17 / API 37 Pixel 选择器显示 2×2、4×2，6 项 Android 原生测试通过。区分选择器预览与实际占格。该轮使用独立 QA 包，不代表新 Fork 正式包已验收。
- 已在本地生成独立签名库，并用临时样本验证签名。用户已确认在 GitHub 配置签名项并独立备份；是否配置正确以首次 CI 的签名校验为准。

## 应用与上游边界

- [Fork 提交整理](../SKILL.md#日常开发与同步按功能整理-fork-提交)以减少后续 rebase 工作量为先，按可独立回滚的功能保留最少必要提交。例如，壁纸取色的兼容修复并回动态取色提交；即使同改组件库，从组件库添加小组件仍是可独立回滚的另一项功能。
- 只维护 Android ARM64 APK；保留其他平台源码，不做全局包名替换。尽量将配置和脚本集中到独立文件，减少重放冲突。使用仓库 Git 身份，中文 Conventional Commits，不加 AI 署名。按原项目 [许可证](../../../../LICENSE) 保留作者、版权与许可，公开修改源码，不冒充官方构建，遵守非商业及商标要求。
- `android/app/build.gradle` 的正式 `applicationId` 为 `eu.mashiro.beecount`，Dev Debug 为 `eu.mashiro.beecount.dev.debug`。保留 Kotlin namespace、类名、MethodChannel、应用内名称和图标。Fork 应用显示名为简中「嗡嗡账」、繁中「嗡嗡帳」、英文「Bumble Count」。`launcher_name` 和玻璃图标跟随 `app_name`，测试包 `app_name_test` 保留测试后缀。更名不改包名、协议、备份路径、BeeCount Cloud 及原项目署名。检查**最终 APK** 的合并 Manifest：FileProvider、图片、分享、OpenFile、AndroidX Startup 等 authority 均不得与官方冲突。确认文件分享、安装和小部件能指向本包。
- 暂保留 `beecount://`，包内跳转明确指定本包；第三方未指定包名时可能出现应用选择器。独立沙箱不是数据迁移，不覆盖官方或已有 Dev 的数据库和附件。
- 更新来源为 `https://api.github.com/repos/mashirozx/BeeCount/releases/latest`。检查 `lib/services/update/` 的自动/手动检查、附件选择、下载与失败跳转，及 `lib/cloud/cloud_version_policy.dart` 中**客户端**升级入口。只选择本版本 ARM64 APK，核验包名、签名和校验和；不影响 Cloud 服务端版本策略。
- 关于页 `lib/pages/settings/about/bindings/support_about_controls.dart` 中官方网站和小红书之间的 GitHub 社交入口指向 Fork；更新日志指向 [Fork Releases](https://github.com/mashirozx/BeeCount/releases)。保留官方源项目、官网、作者、社区、Star、赞助、文档和其他社交链接。不要全局替换 `TNT-Likely`。
- Fork 的入口可见性要求：隐藏「资产 → 更多」的蜜蜂家当（BeeAssets）、「我的」的产品投票、首页投票横幅及「关于 → 更多产品」整组推荐。保留现有官网、署名、社区、反馈、更新日志和隐私政策。代为同步上游时，按 [同步预检](../SKILL.md#同步上游先预检再重放) 提醒用户新增、迁移或恢复的其他产品推荐入口，由用户决定是否继续隐藏。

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

## 发布、版本和签名约定

- 新增独立 `.github/workflows/mashiro-android-release.yml`，仅在 `mashirozx/BeeCount` 的 **push 到 main** 时构建并正式发布。无手动、PR、Tag、定时或其他触发器。其他 Workflow 保留，由用户自行在 GitHub 禁用；新工作流不能假设已禁用。避免并发造成旧构建抢占 Latest；不要为构建号向 main 回写提交。
- 以同一 Unix 秒生成 `versionCode` 和 `Asia/Shanghai` 的 `YYYY.MM.DD-HH.MM.SS`。例如 `2026.09.01-12.30.00` 原样用于 `versionName`、`CI_VERSION` 和 Tag，无 `v`、无上游版本前缀。不改 `pubspec.yaml` 的占位版本，不依赖上游 Tag。注入 Commit SHA、构建时间和 APK 渠道。留意 Android 版本码上限及 ABI 偏移，验收以 APK 实际值为准。
- Fork 更新器单独严格校验并比较日期时间，覆盖跨年、同秒、旧版和非法值；不能把带前导零的时间戳交给现有 SemVer 比较器。保留其他场景的 SemVer 行为。
- 构建基线 Flutter 3.27.3、JDK 17、Android SDK 36、NDK 27.0.12077973，随上游验证调整。仅构建 `arm64-v8a`，复核现有 Gradle 的 `BEECOUNT_APK_ABI` 和 `BEECOUNT_REQUIRE_PRODUCTION_SIGNING` 开关。不得回退到临时调试签名。按触发 SHA 创建正式 Release，附件 `beecount-<版本>.apk` 和对应 `.apk.sha256`。构建、验签或身份检查失败不发布，不覆盖已有同名版本。
- [Repository secrets](https://github.com/mashirozx/BeeCount/settings/secrets/actions)：`ANDROID_KEYSTORE_BASE64`、`ANDROID_KEYSTORE_PASSWORD`、`ANDROID_KEY_ALIAS`、`ANDROID_KEY_PASSWORD`；[Repository variables](https://github.com/mashirozx/BeeCount/settings/variables/actions)：`ANDROID_SIGNING_CERT_SHA256`（证书摘要而非 APK 摘要）。发布作业用 GitHub 自动提供的 `GITHUB_TOKEN` 和 `contents: write`，无需另申请 PAT。签名和写权限仅用于可信发布步骤。
- **禁止读取、回显、提交或打包 `build/akey/sc.md`、签名材料及私密备份。** `build/akey/` 在清理范围内；执行 `flutter clean`、`git clean`、Gradle 清理或删除构建目录前，先确认用户已在 Vaultwarden 等位置独立备份且能恢复，否则停止或改用隔离副本。保持签名连续，GitHub Secrets 不是备份。

## Release 变更日志算法

发布说明只列更新内容和构建信息，以当前 Fork 源码链接收尾，不再追加上游仓库与非官方个人维护版的固定说明。保留原项目许可与作者信息。

1. 基线为 Fork 上一次成功发布的正式 Release 所指提交，不是上次 push、上次 CI 或上游最新 Tag。取完整历史和准确的旧 Tag；旧提交不必是新 HEAD 的祖先。确认确实首次发布才写首次发布说明；接口失败、旧 Tag 无法解析或历史缺失不能冒充首次发布。
2. 用一致的差异参数对旧提交树**全部普通提交**批量计算 `git patch-id --stable` 并建集合。候选遍历 `旧提交..当前提交` 的普通提交，按时间拓扑从旧到新；可用 `git log --no-merges --no-renames --no-ext-diff --no-textconv --binary -p --pretty=medium <范围> | git patch-id --stable`，检查管道各步骤状态。
3. 只按**旧树集合**判断：旧树没有的补丁全部列入，不按作者、类型或路径过滤。保留原始标题与当前 Commit 链接，作为数据处理而非 Shell 指令。重放或 cherry-pick 后等价的补丁不重复；冲突解法改变补丁则列入。无补丁的空提交和 Merge 节点不直接列入，注意仅在合并时产生的修改可能未被统计。没有新增补丁也正常发布并注明。此规则只用于写日志，**不是丢弃 Fork 提交的授权**。

## 验收与后续记录

- 按实际范围验证：官方共存、Provider、分享、桌面图片及占格、跳转、更新来源、版本比较、补丁去重和签名一致性。首次上线需用两个连续构建及合成账本验证覆盖升级保留账本、附件和设置；未测写明，不在用户包上执行 Flutter 集成测试。
- 每次 Fork 实现或维护决策变动，同步修订本手册对应段落。在下方按需追加重要同步记录：日期、旧基线 → 新上游、Fork 功能及位置、新 CI 提醒和处理状态、获准丢弃的具体范围与理由、实际验证和待办。未获许可的丢弃记为待决，不能写成已完成。只追加有长期价值的变化；不存聊天原文、凭据、私人路径或用户数据。

### 首次 Fork 改造（基线 `3703d12`）

- `lib/config/fork_config.dart` 统一 Android 仓库地址和附件路径，`lib/utils/app_version.dart` 负责时间戳校验与比较；下载和缓存复核 GitHub API 的 APK SHA-256，`MainActivity` 在提交系统安装器前核对应用 ID、递增版本码和签名。新版本必须提供带 `digest` 的精确同名 APK。独立调试包不用于覆盖正式版。
- `.github/workflows/mashiro-android-release.yml` 串行排队处理 main push；`scripts/fork/changelog.py` 计算上个已发布版本以来的新增补丁，`scripts/fork/verify_apk.py` 验证最终安装包。其他六个工作流建档时已由用户停用。新 CI 仍须单独预警。
- 维护入口：`python3 -B -m unittest discover -s scripts/fork`，Flutter 回归见 `test/services/fork_update_test.dart`、`test/services/update_version_precedence_test.dart`、`test/github_community_test.dart` 和 `test/widgets/` 的关于与下载用例。首次线上发布和覆盖升级结果需待 CI 实验后记录。

### 2026-12-21 · 同步上游 `14eb91e` → `ae04742`

- 无 CI 增量；保留全部 Fork 需求。沿用上游首页升级横幅和“我的 → 关于”版本标签，自动检查和手动检查统一使用本仓库的 GitHub Releases，不接入官网 `app-latest.json` 或上游 APK。原生安装前校验不变。Cloud 推荐版本跟随上游 1.12.0。
- 自动检查按尝试时间节流 6 小时，手动检查可绕过节流并复用在途请求；首页关闭后同一版本免打扰 7 天。缓存仅接受合法时间戳、ARM64 和有效摘要，按版本重建可信地址；离线保留已验证提示。升级时核对版本比较、缓存清理和下载摘要传递。

### 2026-12-20 · 首次线上验证

- [首次 CI](https://github.com/mashirozx/BeeCount/actions/runs/50535724701) 成功，从 `f287a1c` 发布 `2026.12.20-04.26.33`（1797711993）。下载的 APK 与 GitHub 摘要、校验文件一致，验签通过，5 个 Provider 均使用 Fork 包名前缀。在隔离 Android 17 ARM64 模拟器与官方 4.1.1 共存，已保存带图合成账单作为升级基线。
- 后续版本进入“关于”时后台检查，不阻塞页面、自动下载或弹窗。手动检测可复用在途请求。维护测试包含静默提示及版本比较，升级验证应同时检查账单、图片和语言设置。

### 2026-12-20 · 升级与匿名限流处理

- 第二版 `122e25d`（`2026.12.20-04.39.45`）的日志只含一个新增补丁，两版签名一致。通过模拟器覆盖安装验证合成账单、附件原图及简中设置均保留。首次应用内检测曾实际命中 GitHub API 匿名限流。
- `UpdateChecker` 遇到 GitHub API 限流时，改用不带授权头的 GitHub 公开 `releases/latest` 重定向和同版本 `.apk.sha256`。只接受本仓库的严格时间戳标签、正确文件名和 SHA-256；校验失败则保留原限流提示。备用路径不依赖第三方服务，完整发布日志从“关于 → 更新日志”阅读。

### Android 记账入口与个性化

- 社区典藏皮肤按免费皮肤处理，选择和编辑不读取 GitHub 身份；解绑不再撤换皮肤。保留荣誉等级、徽章及付费合集原有规则。
- 月度记账 2×2 由 `BeeCountMonthlyEntryWidgetProvider` 单独注册，复用 `glanceSmall` 的账期和共享缓存；`MonthlyEntryView` 渲染收支及菜单开合四个状态，桌面切换仅更新本实例，保留 HyperOS 位图路径。
- `TransactionEditorPage` 新增支出、收入或转账时传入 `RecordingAssistantInput`。文字与快捷提问通过账本绑定、单次消费的 `AIChatEntry` 交给现有会话，午餐仅预填。图片使用首页 `ImageBillingHelper`，不是聊天附件。编辑与复制不更改布局。
- 月度记账左上角使用首页 `Sparkles.svg`，在单帧离屏绘制前解码；修改图标时同步生成 Android 选择器预览。`widgetThemeColorProvider` 为空时沿用应用及皮肤的日夜色，选色后仅覆盖桌面组件及组件库的强调色，保存在本机 `widgetThemeColor`，不写应用主题或云端个人资料。
- Android 桌面配置分为普通卡片与桌面图标两套。图标仍单独读写 `glassLauncher.v1`。普通卡片材质在 `WidgetCardSurface` 绘制，不对文字应用透明度；磨砂为模拟纹理和柔光，不读取真实壁纸图像。组件库按尺寸使用 `WidgetSpec.androidPinProvider`，图标和月度记账各有独立 receiver；`requestPinAppWidget` 只表示发出请求，是否成功由桌面决定。
- 动态取色与固定颜色互斥，使用 `WallpaperManager.FLAG_SYSTEM`（API 27+）。只有带 `dynamicFallback` 的缓存使用品红强调色标记，原生 `WidgetArtwork` 按壁纸色板还原，保留透明度和收支语义色。系统回调触发重绘；进程已回收且壁纸广播受限时由下一次系统更新重新取色。验收：API 37 私有 AVD 添加月度卡片，蓝色壁纸切换至日落图后未打开 App 即自动换色；金额区域打开首页、底部记账、右上切换收支。未验证 HyperOS 的固定确认及后台广播策略。
