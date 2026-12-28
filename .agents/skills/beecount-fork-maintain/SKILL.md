---
name: beecount-fork-maintain
description: 维护 mashirozx/BeeCount 的 Android Fork。用于同步上游、pull --rebase、处理变基冲突、审查新增 CI、维护独立包名、签名、自动发布、更新来源和 Fork 文档。非 TNT-Likely 官方发版流程。
---

# BeeCount Fork 维护

先读 [维护手册](references/maintenance.md)，区分已落地内容和待实施方案。后续 Fork 决策、实现位置、验证结论和同步例外都在本目录维护，不另建根目录 `FORK.md`。任务仅限咨询、记录或检查时，不做同步、签名、推送或发布。

## Fork 交付：不走 PR

`mashirozx/BeeCount` 按[主分支直推](references/maintenance.md#主分支直推)交付。使用 rebase 同步上游，自动归并同一功能的 Fork 历史提交，验收后按授权用显式租约强推 `origin/main`。不推需求分支开 PR，不发布 PR 验收附件，不以 PR 合并作为验收回收条件。不要据此擅自关闭已有 PR 或删除远端分支。

## 日常开发与同步：按功能整理 Fork 提交

- 优先减少下次 rebase 需要重复处理的冲突。提交前查看 Fork 独有历史，按需求和代码块确定归属，不按文件或开发轮次划分。已有功能的修正、补充和测试尽量并回原需求提交；跨功能改动分块处理。独立回滚的功能分开提交，必要的共享前置改动可单独置于依赖它的功能之前。
- 将本地 Fork 提交分成两段：明确计划贡献上游、可独立应用且不依赖 Fork 专属功能的提交，按依赖顺序放在 `chore(fork): 建立个人版维护、上游预检和主分支直推流程` 之前；该提交是排序分界，Fork 专属改动放在它之后。分界以提交主题识别，不固定 SHA，变基后继续保持两段顺序。纯本地排序不等于同步、推送或提交上游 PR。
- 重放时，当前需求的冲突修复直接随该提交暂存并继续。若事后发现还需修正已重放的功能，按功能分别标记目标提交，在本轮重放完成后再整理，不在进行中的 rebase 内启动另一轮。不要把多个功能的修复混成一个同步提交。
- 仅在获准整理的 Fork 独有范围内使用 `git commit --amend` 或 `git commit --fixup=<目标SHA>` 配合交互式 `rebase --autosquash`。保留原 HEAD，核对重放顺序和依赖，沿用下文防止静默丢弃的选项。不得改写上游提交；用户授权直推主分支时，自动整理本次涉及的同需求 Fork 提交（含已发布的提交）；未获改写授权时报告计划，不重写已发布历史。
- 纯提交整理前后用 `git diff --exit-code <整理前HEAD> HEAD` 确认最终文件树不变，并逐项核对功能归属和回滚边界。同步引入的上游变化和冲突修复另按下文 `range-diff` 与测试核验。

## 同步上游：先预检，再重放

在代理代为执行 `git pull --rebase upstream main` 或等效操作时，拆成 fetch、预检和对**同一已检查 SHA** 的 rebase，不直接一步 pull。本 Skill 不是 Git hook，不能监控用户自行执行的终端命令。

1. 核对 `origin` 和推送地址为 `mashirozx/BeeCount`，`upstream` 为 `TNT-Likely/BeeCount`，当前分支为 `main`。检查 `git status --short --branch`；有未保存改动、身份不符或进行中的操作时先停下，别自动清理、暂存或重新开始变基。接续已开始的变基时从原始 HEAD 和实际 onto 恢复检查范围。
2. 记录原 HEAD、上次同步基线和 Fork 独有提交。若本次获准同步，执行以下预检（仓库根目录）。只读检查已有引用时可省略 fetch，并明确远端新鲜度未知。

   ```sh
   old=$(git rev-parse HEAD)
   git fetch --no-tags upstream refs/heads/main:refs/remotes/upstream/main
   tip=$(git rev-parse --verify 'refs/remotes/upstream/main^{commit}')
   python3 .agents/skills/beecount-fork-maintain/scripts/check_upstream_ci.py "$old" "$tip"
   ```

3. **发现上游新 CI 立即在聊天中提醒用户，先于 rebase 和推送。** 点名文件、工作流用途、触发事件、写权限、是否涉及 Secrets 或发布，以及是否会随 `main` 自动运行；若尚未核实，先报路径再补充。新增、复制、改名、已有工作流新增任务或触发器均需检查。不得自行禁用、删除或运行上游 CI；由用户决定如何处理。预检返回 2 时先审阅变更，发现新 CI 暂停等用户确认；返回 1 或 fetch 失败、缺失共同祖先、浅历史不足时停止，不得当成无变化。检查脚本只看 Git 文件，不能判断 GitHub 后台启用状态。
4. **每次拉取上游后、重放前，在聊天中列出新增的第三方接口调用。** 对比上次已同步的上游 SHA 与本次固定的 `tip`，检查直接请求、封装调用及 SDK 新增的联网行为，包括已有服务新增的接口或调用场景。只排除已确认发往自建 BeeCloud（BeeCount Cloud）的 API；第三方服务地址可配置也要检查。逐项列明服务商、域名与接口路径、请求方式、用途和触发条件、发送的数据类别及代码位置。隐去凭据、参数值与私人地址。无新增时明确写“未发现新增第三方接口调用”；基线不明、历史不全或调用目标无法确认时列出待核实项，不得当作无新增。
   同时按[本地外部接口报告](references/maintenance.md#本地外部接口报告)更新 `.docs/beecount-external-requests.html`，区分待重放上游和当前 Fork。若 CI 预检要求暂停，获准继续后再更新。同步完成后按最终代码复核。报告排除无默认地址的自配服务，不缩减上述聊天预检。

   **同轮核查新增、迁移或重新启用的其他产品推荐入口。** 使用同一上游差异检查页面、菜单、横幅、路由、远端控制的入口及其本地化文案和外链；不要只按现有产品名或“更多产品”搜索。发现时在重放前提醒用户，说明入口位置、产品或目标链接及出现条件（如平台、渠道或远端开关），请用户决定是否也隐藏，不自动扩大隐藏范围。只比较到旧入口改名、换位置或恢复可见时也要说明。复核重放结果，防止[已约定隐藏的入口](references/maintenance.md#应用与上游边界)恢复可见。这是代为拉取更新时执行的预检，不是后台监控。

5. 记录 `base=$(git merge-base "$old" "$tip")`，查看 `git log --oneline "$base..$old"` 和 `git cherry -v "$tip" "$old"`。若上游改写历史、Fork 有合并提交或已包含等价补丁，先核实影响，避免遗漏本地修改。保留原 SHA 及本次决策在会话中，变基中途本 Skill 可能暂时不在工作树。仅在核对通过、HEAD 未移动且有同步授权时执行：

   ```sh
   git rebase --no-fork-point --reapply-cherry-picks --empty=stop --no-autostash --no-update-refs --no-rerere-autoupdate "$tip"
   ```

   这些选项防止自动跳过等价补丁、静默丢弃重放后变空的提交或自动暂存旧冲突解法。Git 不支持时先停，不降级成会静默丢弃的命令。

## 冲突裁决：Fork 优先，丢弃必须逐项征得同意

- 默认保留 Fork 的行为和实现，并合入兼容的上游改进。逐块比对 `git rebase --show-current-patch`、冲突文件与维护手册；rebase 中 `ours` 通常是上游加已重放部分，`theirs` 才是正在重放的 Fork 提交，禁止整树选边。
- **只有两种情况可以提议舍弃 Fork 实现：① 上游已有等价功能；② 与上游功能矛盾，确实无法同时实现。两种都必须先取得用户明确同意。** 说明具体文件、提交、功能差异、等价证据或不可兼容原因及可选方案。同步授权、无冲突、用户沉默和测试通过都不表示同意。未获同意时保留实现或停在现场，不自行 `--skip`、删除、覆盖、重置或用上游替换。
- 等价补丁、重放变空、自动合并后行为消失也适用同一规则。即使获准放弃一部分，也只能移除已批准部分。只有整笔提交都获准跳过且没有其他改动时才可 `git rebase --skip`。其余逐文件暂存，检查 `git diff --cached` 后 `git rebase --continue`。
- 完成后运行 `git range-diff "$base..$old" "$tip..HEAD"`，检查最终差异、CI 清单、维护手册及受影响测试。发现意外遗漏先报告、恢复保护，不推送。汇报基线、新 HEAD、新 CI、冲突决策和未验证项。
- **同步不等于推送。** 获准更新主分支后执行[主分支直推](references/maintenance.md#主分支直推)，不写入 `upstream`。
