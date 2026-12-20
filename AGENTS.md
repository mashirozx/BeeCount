# Agent Instructions

## Localization

- When adding or changing source strings, update the corresponding Traditional Chinese entries (`app_zh_TW.arb`) in the same change.
- Add or change Korean (`app_ko.arb`) and Russian (`app_ru.arb`) translations only when the user explicitly asks.
- Default localization verification covers Simplified Chinese, Traditional Chinese, and English. Run Korean or Russian localization checks only when the user explicitly asks. This applies to automated tests, manual QA, and screenshots.
- These instructions apply to agent work. Follow the project's localization generator and fallback behavior for untranslated entries.

## Git Workflow

- Commit messages must follow the project's Conventional Commits format and use Chinese for the subject and body.
- **`mashirozx/BeeCount` 不使用 PR 管理。** 下列 PR 约定仅适用于其他仓库。Fork 按下文的主分支直推流程交付，不创建、绑定、更新或合并 PR，不要求线上 PR 附件。
- Pull request titles and descriptions must use Chinese. PR titles must follow the same Conventional Commits format as commit messages.
- Merge pull requests using **Squash Merge** (`method: "squash"` / `gh pr merge --squash`) by default to keep a clean single-commit linear history on `main`, unless the user explicitly asks to preserve individual commits.

## Local Device Data

- Never run Flutter integration tests against the user's installed app package. Flutter uninstalls the application when integration tests finish, deleting its local data.
- Device integration tests must use a separate application ID or bundle ID, verified from the built artifact before installation. Otherwise use unit/widget tests and normal app runs.
- Preserve a private backup of the device database, preferences and attachments before any operation that can reinstall, clear or replace the app. Do not print credentials or commit backups.

## Local-First Architecture

BeeCount 是本地优先（Local-First）应用，UI 始终以本地 SQLite 与本地持久状态为第一事实源，远端变化通过同步引擎落本地后响应式驱动 UI。改动页面、Provider、云同步或数据库前，必须遵守 [Local-First 工程基准原则](docs/architecture/local-first-principles.md)：

- **禁止 Network-First 阻塞页面**：业务页面进入、切 Tab/账本或后台同步刷新时，不得用全屏 `CircularProgressIndicator` 等待网络返回；云端主导对象采用本地缓存优先 + 后台静默刷新（SWR），并在同步链路预热缓存。
- **写操作本地即时生效**：不得在本地保存路径或 SQLite `db.transaction()` 锁内发起网络请求（含 token refresh、能力探测、汇率拉取）；读取当前用户 ID 优先使用同步本地态（`cachedCurrentUser` / `currentUserId`）。
- **断网不丢状态、请求必有超时**：临时网络/5xx 故障不得清除本地持久化 session；所有 HTTP 请求必须设置明确超时。
- **零闪屏与防丢草稿**：高频本地 Provider 不滥用 `.autoDispose`，监听同步/刷新 tick 的 `AsyncValue.when` 默认加 `skipLoadingOnReload: true`，禁止在 `build()` 中反复新建 `Future`；高频 SQL 过滤与 JOIN 列需在 `_ensureQueryIndexes()` 补齐索引并避免 N+1 查询。

## Delivery Workflow

处理 BeeCount 项目开发任务时，先读取 [开发流程](.agents/skills/beecount-delivery/SKILL.md) 并按任务授权分流。用户指定单独阶段时从对应 Skill 开始，实质 UI 改动先出 HTML。
社区维护任务按对象选用 [社区 Issue 分流](.agents/skills/beecount-issue-triage/SKILL.md) 或 [外部 PR 审查与收口](.agents/skills/beecount-external-pr/SKILL.md)。

## Fork Maintenance

维护 `mashirozx/BeeCount`、同步上游或接续 rebase 前，先读 [Fork 维护](.agents/skills/beecount-fork-maintain/SKILL.md)。后续 Fork 方案和维护记录统一更新到该 Skill 目录。同步须先 fetch 并检查上游 CI，发现新增工作流、任务或触发器立即提醒用户，确认后再继续。每次拉取上游后、重放前，汇总新增的第三方接口调用，仅排除自建 BeeCloud API。冲突优先保留 Fork 实现；只有上游已实现等价功能或两者确实无法兼容时，才可提议舍弃，并且两种情况都须事先取得用户明确同意。不得静默跳过等价或变空的提交。

### 本地外部接口报告

每次拉取上游代码和新增功能时，按[报告维护规则](.agents/skills/beecount-fork-maintain/references/maintenance.md#本地外部接口报告)更新 `.docs/beecount-external-requests.html`，即使没有新增请求也要更新核对基线。报告仅保留在本地，不提交或上传。除自建 BeeCloud API 外，报告还排除完全由用户自行添加、应用未提供默认地址的服务；应用内置、预填或回退使用的服务仍须记录。此筛选不改变上游重放前的聊天预检范围。

### Fork 主分支交付

- Fork 规则优先于通用开发、PR 和验收交接流程。默认在本地 `main` 维护线性历史；临时分支只用于隔离工作，不作为远端交付目标。同步上游使用先预检再 rebase 的方式，不用 merge 或 PR squash。
- 用户授权更新 Fork 主分支时，按下述粒度自动归并同一需求的历史提交，复核差异并验收最终版本，按[主分支直推](.agents/skills/beecount-fork-maintain/references/maintenance.md#主分支直推)用显式 `--force-with-lease=refs/heads/main:<已核实的远端SHA>` 直接更新 `origin/main`。禁止裸 `--force`；远端有未整合提交、租约失败或归属不明时停止，不能刷新租约后直接覆盖。
- 推送 `main` 会自动发版。仅开工、同步、验收或更新规则不代表要求立即推送。保留本地验收报告和复核环境，不等待 PR 合并。

### Fork 提交粒度

- 日常开发和同步上游都以**尽量减少后续 rebase 工作量**为首要目标。以可独立回滚的功能点为单位，原则上一项需求一个提交。尽量减少 Fork 独有提交，避免多个提交反复修改同一文件的同一段代码；不要仅因改了同一文件就合并无关功能。
- 同步时，将冲突修复按功能点拆分，分别并入对应的原 Fork 需求提交，不在分支末尾堆积同步修补提交。日常开发同样优先将已有需求的修正、补充和测试并回原提交；独立新功能或需单独回滚的改动另行提交。
- 只整理 Fork 独有提交，不改上游历史。授权直推 Fork 主分支时，包含为本次交付所需的同需求历史归并；不包含丢弃功能、改写上游或覆盖他人新增提交。未授权改写时仅列出已发布提交的归并计划。
