import os
import subprocess
import tempfile
import unittest
from pathlib import Path

from changelog import changes


class ChangelogTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.addCleanup(os.chdir, os.getcwd())
        os.chdir(tmp.name)
        self.git('init', '-q', '-b', 'main')
        self.git('config', 'user.name', 'Fixture')
        self.git('config', 'user.email', 'fixture@example.invalid')
        self.commit('base', 'base')
        self.git('branch', 'upstream')
        self.commit('personal', 'original')
        self.git('tag', 'old')

    def git(self, *args):
        subprocess.run(['git', '-c', 'commit.gpgsign=false', *args], check=True)

    def commit(self, file, title, content='fixture'):
        Path(file).write_text(content)
        self.git('add', file)
        self.git('commit', '-qm', title)

    def test_replayed_patch_is_not_a_new_change(self):
        self.git('switch', '-q', 'upstream')
        self.commit('feature', 'feat: 上游新增')
        self.commit('personal', 'different SHA, same patch')
        self.commit('docs', 'docs: 新文档')
        self.commit('personal', 'fix: 冲突修改', 'changed')
        self.git('commit', '--allow-empty', '-qm', 'empty')
        self.assertEqual([t for _, t in changes('old', 'HEAD')],
                         ['feat: 上游新增', 'docs: 新文档', 'fix: 冲突修改'])

    def test_no_change(self):
        self.assertEqual(changes('old', 'HEAD'), [])
