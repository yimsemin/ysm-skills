import { execFileSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';
import assert from 'node:assert/strict';

const script = fileURLToPath(new URL('./ci-scope.mjs', import.meta.url));
const sample = '---\nname: example\ndescription: a sample description\n---\n\nInstructions.\n';
const original = {
  'README.md': 'intro', 'global/agents.md': 'instructions',
  'skills/example/SKILL.md': sample,
  '.agents/skills/example/SKILL.md': sample, '.claude/skills/example/SKILL.md': sample,
  'baseline/apply.sh': 'echo setup', 'AGENTS.md': '<!-- ysm-baseline:start rev=1 -->\nkeep\n<!-- ysm-baseline:end -->',
};

for (const [label, changed, expected] of [
  ['README prose', { 'README.md': 'better intro' }, 'none'],
  ['global instructions prose', { 'global/agents.md': 'revised instructions' }, 'none'],
  ['deleted instructions', { 'global/agents.md': null }, 'common'],
  ['skill prose', { 'skills/example/SKILL.md': sample + 'New instructions.' }, 'none'],
  ['skill metadata', { 'skills/example/SKILL.md': sample.replace('a sample', 'a different') }, 'common'],
  ['unsynchronized local skill copy', { '.agents/skills/example/SKILL.md': sample + 'New instructions.' }, 'common'],
  ['apply script in a mixed change', { 'README.md': 'better intro', 'baseline/apply.sh': '#!/bin/sh' }, 'platform'],
  ['push guard', { 'global/push-guard.sh': '#!/bin/sh' }, 'platform'],
  ['managed rules', { 'AGENTS.md': original['AGENTS.md'].replace('keep','different') }, 'platform'],
  ['uncertain comparison', {}, 'platform'],
]) {
  test(label, () => {
    const cwd = mkdtempSync(join(tmpdir(), 'ci-scope-'));
    try {
      const git = (...args) => execFileSync('git', args, { cwd, encoding: 'utf8' });
      const files = (obj) => Object.entries(obj).forEach(([path, body]) => {
        const file = join(cwd, path);
        if (body === null) return rmSync(file);
        mkdirSync(dirname(file), { recursive: true });
        writeFileSync(file, body);
      });
      const commit = () => {
        git('add', '-A');
        git('commit', '-qm', 'test', '--allow-empty');
        return git('rev-parse', 'HEAD').trim();
      };
      git('init', '-q');
      git('config', 'user.email', 'test@example.invalid');
      git('config', 'user.name', 'Fixture');
      files(original);
      const base = commit();
      files(changed);
      commit();
      const result = execFileSync(process.execPath, [script, label === 'uncertain comparison' ? '0'.repeat(40) : base], { cwd, encoding: 'utf8' });
      assert.equal(result.trim(), expected);
    } finally { rmSync(cwd, { recursive: true, force: true }); }
  });
}
