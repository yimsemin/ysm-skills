const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');

const workflow = fs.readFileSync(path.join(__dirname, '../.github/workflows/ysm-contribution.yml'), 'utf8');
const [, script] = workflow.match(/<<'JS'\r?\n([\s\S]*?)^\s*JS\s*$/m);
const AsyncFunction = Object.getPrototypeOf(async function () {}).constructor;
const run = new AsyncFunction('fetch', 'process', 'readFileSync', script.replace(/^ *import .+;\r?\n/m, ''));
const repo = { full_name: 'example/fixture' };
const commit = (message, sha = 'head') => ({ sha, commit: { message } });

function check(overrides = {}, commits = [commit('fix: clean change')]) {
  const pr = {
    number: 7, title: 'fix: clean title', body: '', commits: commits.length,
    head: { sha: 'head', ref: 'fix/clean-name', repo }, base: { ref: 'main', repo },
    user: { login: 'fixture' }, ...overrides,
  };
  const env = {
    GITHUB_API_URL: 'https://api.github.invalid', GITHUB_REPOSITORY: repo.full_name,
    GITHUB_EVENT_PATH: 'fixture', GH_TOKEN: 'fixture',
  };
  const event = { pull_request: { number: 7, head: { sha: 'head' }, base: { ref: pr.base.ref } } };
  return run(async (url) => {
    const page = new URL(url).searchParams.get('page');
    const data = page ? commits.slice((page - 1) * 100, page * 100) : pr;
    return { ok: true, json: async () => data };
  }, { env }, () => JSON.stringify(event));
}

test('allows human coauthors', async () => {
  await check({}, [commit('fix: change\n\nCo-authored-by: Person <person@example.invalid>')]);
});

test('rejects AI attribution in both the PR title and body', async () => {
  await assert.rejects(check({ title: 'Generated with Claude' }), /PR 제목/);
  await assert.rejects(check({ body: 'first line\n\tCLAUDE-SESSION: example' }), /PR 제목/);
});

test('validates all commit pages and rejects truncated lists', async () => {
  const commits = Array.from({ length: 100 }, (_, index) => commit('fix: clean change', String(index)));
  commits.push(commit('fix: clean change\n\nCo-authored-by: Codex <fixture@example.invalid>'));
  await assert.rejects(check({}, commits), /PR 커밋 메시지/);
  await assert.rejects(check({ commits: 2 }), /일부만 조회/);
  await assert.rejects(check({ commits: 251 }), /PR을 나누세요/);
});

test('checks branch names and permits only same-repository maintenance syncs', async () => {
  await check({ head: { sha: 'head', ref: 'develop', repo } });
  await assert.rejects(check({ head: { sha: 'head', ref: 'develop', repo: { full_name: 'fork/fixture' } } }), /작업 브랜치/);
  await assert.rejects(check({ head: { sha: 'head', ref: 'fix/Bad_Name', repo } }), /작업 브랜치/);
});

test('allows the Dependabot branch name and still checks its commit messages', async () => {
  const head = { sha: 'head', ref: 'dependabot/npm/example', repo };
  const bot = { head, user: { login: 'dependabot[bot]' } };
  await check(bot);
  await assert.rejects(check({ head }), /작업 브랜치/);
  await assert.rejects(check(bot, [commit('build: update\n\nAssisted-by: ChatGPT')]), /PR 커밋 메시지/);
});

test('does not pass a check for a superseded PR head', async () => {
  await assert.rejects(check({ head: { sha: 'changed', ref: 'fix/clean-name', repo } }), /PR이 변경/);
});
