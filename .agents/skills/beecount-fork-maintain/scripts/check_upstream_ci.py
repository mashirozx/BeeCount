"""Read-only CI preflight. Exit 0: unchanged, 2: review required, 1: incomplete."""

import subprocess
import sys


def git(*args):
    return subprocess.check_output(['git', *args])


def check(old, tip):
    old, tip = (git('rev-parse', '--verify', '--end-of-options', ref + '^{commit}').strip().decode()
                for ref in (old, tip))
    bases = git('merge-base', '--all', old, tip).decode().splitlines()
    if len(bases) != 1:
        raise ValueError('无法确定唯一的共同基线')
    base = bases[0]
    print(f'上游检查范围：{base}..{tip}')
    # Diff from the shared base, not the Fork tip. Treat renamed workflows as
    # new paths: disabling the old workflow does not guarantee the new one is off.
    changes = git('diff', '--no-renames', '--name-status', '-z', base, tip, '--',
                  ':(top).github/workflows', ':(top).github/actions')
    if not changes:
        print('上游工作流与本地 Actions 目录无净变化。')
        return 0
    fields = changes.split(b'\0')[:-1]
    for status, path in zip(fields[::2], fields[1::2]):
        label = '新增 CI 路径，立即提醒用户' if status == b'A' else 'CI 变更，检查新增任务和触发器'
        print(f'{label} [{status.decode()}] {path.decode(errors="backslashreplace")!r}')
    print('请先审阅差异；发现新增 CI 时提醒用户并等待确认，不要继续变基或推送。')
    return 2


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit('用法：python3 check_upstream_ci.py <变基前的HEAD> <已获取的上游提交>')
    try:
        sys.exit(check(*sys.argv[1:]))
    except (OSError, ValueError, subprocess.CalledProcessError):
        sys.exit('CI 预检未完成。请核实引用、历史深度与共同基线，停止同步。')
