import { execFileSync } from 'node:child_process';

const git = (...args) => execFileSync('git', args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
const base = process.argv[2] ?? '';
const plainProse = /^(?:README|CONTRIBUTING|AGENTS|global\/(?:agents|chat-claude|chat-chatgpt)|docs\/.+|baseline\/(?:project-standard|conditional-rules|fork-standard))\.md$/;
const skill = /^(?:skills|\.(?:agents|claude)\/skills)\/[\w-]+\/SKILL\.md$/;
const platform = /^(?:\.github\/workflows\/validate\.yml$|\.githooks\/|baseline\/(?:apply\.sh$|repo-settings\.sh$|agents-(?:block|skeleton)\.md$|managed\/|seed\/|managed-history\.txt$)|global\/(?:apply-global|apply-push-guard|push-guard)\.sh$|tools\/(?:ci-scope(?:\.test)?\.mjs|(?:test-hooks|test-apply|refresh-projects|check-projects|audit-projects)\.sh)$)/;
const frontMatter = (s) => s.match(/^---\r?\n[\s\S]+?\r?\n---(?:\r?\n|$)/)?.[0];
const locate = (s) => s.match(/<!-- ysm-locate:start -->[\s\S]*?<!-- ysm-locate:end -->/)?.[0];
const managed = (s) => s.match(/<!-- ysm-baseline:start [^\n]*\n[\s\S]*?<!-- ysm-baseline:end -->/)?.[0];

function classify() {
  if (!/^[a-f\d]{40}$/.test(base)) return 'platform';
  git('merge-base', '--is-ancestor', base, 'HEAD');
  const changes = git('diff', '--name-status', '-z', '--no-renames', base, 'HEAD').split('\0');
  let scope = 'none';
  for (let i = 0; i < changes.length - 1; i += 2) {
    const [status, path] = changes.slice(i, i + 2);
    if (platform.test(path)) return 'platform';
    if (path === 'AGENTS.md' && (status !== 'M' ||
      managed(git('show', `${base}:${path}`)) !== managed(git('show', `HEAD:${path}`)))) return 'platform';
    if (plainProse.test(path) && (status === 'M' || path.startsWith('docs/'))) continue;
    if (skill.test(path) && status === 'M') {
      const before = git('show', `${base}:${path}`);
      const after = git('show', `HEAD:${path}`);
      const other = path.replace(/^\.(agents|claude)\//, (_, tool) => tool === 'agents' ? '.claude/' : '.agents/');
      if (frontMatter(before) === frontMatter(after) && locate(before) === locate(after) &&
        (other === path || after === git('show', `HEAD:${other}`))) continue;
    }
    scope = 'common';
  }
  return scope;
}

try { console.log(classify()); } catch { console.log('platform'); }
