"""Build release notes from the last published tag, including across rebases."""
import argparse
from pathlib import Path
import subprocess


def git(*args):
    return subprocess.check_output(['git', *args], text=True).strip()


def patches(revision):
    # Stream the history, not a potentially huge concatenation of binary diffs.
    command = ['git', 'log', '--no-merges', '--reverse', '--topo-order',
               '--no-renames', '--no-ext-diff', '--no-textconv', '--binary',
               '--pretty=format:commit %H', '-p', revision, '--']
    with subprocess.Popen(command, stdout=subprocess.PIPE) as log:
        output = subprocess.check_output(['git', 'patch-id', '--stable'], stdin=log.stdout, text=True)
        if log.wait():
            raise RuntimeError('git log failed')
    return [line.split() for line in output.splitlines()]


def changes(previous, head):
    if git('rev-parse', '--is-shallow-repository') != 'false':
        raise ValueError('完整历史缺失，无法计算补丁集合')
    base = git('rev-parse', '--verify', f'refs/tags/{previous}^{{commit}}')
    head = git('rev-parse', '--verify', f'{head}^{{commit}}')
    revision = f'{base}..{head}'
    seen = {pid for pid, _ in patches(base)}
    titles = dict(line.split(' ', 1) for line in git(
        'log', '--no-merges', '--format=%H %s', revision, '--').splitlines() if ' ' in line)
    return [(sha, titles.get(sha) or sha[:7]) for pid, sha in patches(revision) if pid not in seen]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--previous', required=True)
    parser.add_argument('--sha', required=True)
    parser.add_argument('--version', required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    repo = 'https://github.com/mashirozx/BeeCount'
    lines = ['## 更新内容', '']
    if args.previous:
        for sha, title in changes(args.previous, args.sha):
            lines.append(f'- {title} ([{sha[:7]}]({repo}/commit/{sha}))')
        if len(lines) == 2:
            lines.append('本次构建无新增补丁。')
    else:
        lines.append('首次发布个人维护版。支持与官方版共存，应用更新和更新日志来自本仓库。')
    lines += ['', '## 构建信息', '', f'- 版本：{args.version}（北京时间）',
              '- Android ARM64 · `eu.mashiro.beecount`',
              f'- 源码：[{args.sha[:7]}]({repo}/commit/{args.sha})', '',
              '基于 [TNT-Likely/BeeCount](https://github.com/TNT-Likely/BeeCount) 的非官方个人维护版本。']
    args.output.write_text('\n'.join(lines) + '\n', encoding='utf-8')


if __name__ == '__main__':
    main()
