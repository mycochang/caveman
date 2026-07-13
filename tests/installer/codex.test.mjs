// Codex native install: global AGENTS.md, user-scope skills, prompt fallbacks.

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(HERE, '..', '..');
const INSTALLER = path.join(REPO_ROOT, 'bin', 'install.js');
const CAVEMAN_SKILL = fs.readFileSync(path.join(REPO_ROOT, 'skills', 'caveman', 'SKILL.md'), 'utf8');

function freshEnv() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'cm-codex-'));
  const home = path.join(root, 'home');
  const codexHome = path.join(root, 'codex');
  fs.mkdirSync(home, { recursive: true });
  fs.mkdirSync(codexHome, { recursive: true });
  return {
    root,
    home,
    codexHome,
    env: {
      ...process.env,
      HOME: home,
      USERPROFILE: home,
      CODEX_HOME: codexHome,
      CLAUDE_CONFIG_DIR: path.join(root, 'claude'),
      OPENCLAW_WORKSPACE: path.join(root, 'openclaw', 'workspace'),
      XDG_CONFIG_HOME: path.join(root, 'xdg'),
      NO_COLOR: '1',
      PATH: pathWithout(['codex', 'claude', 'gemini']),
    },
  };
}

function pathWithout(binNames) {
  const sep = process.platform === 'win32' ? ';' : ':';
  const exts = process.platform === 'win32' ? ['.exe', '.cmd', '.bat', ''] : [''];
  return (process.env.PATH || '')
    .split(sep)
    .filter(dir => {
      if (!dir) return false;
      for (const bin of binNames) {
        for (const ext of exts) {
          try { if (fs.existsSync(path.join(dir, bin + ext))) return false; } catch (_) {}
        }
      }
      return true;
    })
    .join(sep);
}

function runInstaller(ctx, args = ['--only', 'codex']) {
  return spawnSync(process.execPath, [
    INSTALLER,
    ...args,
    '--non-interactive',
    '--no-mcp-shrink',
    '--config-dir', path.join(ctx.root, 'claude'),
  ], {
    env: ctx.env,
    encoding: 'utf8',
  });
}

function read(p) {
  return fs.readFileSync(p, 'utf8');
}

function count(haystack, needle) {
  return haystack.split(needle).length - 1;
}

test('codex install writes global AGENTS, user skills, prompts, and refreshes legacy skill', () => {
  const ctx = freshEnv();
  try {
    const legacy = path.join(ctx.codexHome, 'skills', 'caveman');
    fs.mkdirSync(legacy, { recursive: true });
    fs.writeFileSync(path.join(legacy, 'SKILL.md'), 'stale');

    const r = runInstaller(ctx);
    assert.equal(r.status, 0, r.stderr);

    const agents = read(path.join(ctx.codexHome, 'AGENTS.md'));
    assert.match(agents, /<!-- caveman-begin -->/);
    assert.match(agents, /Respond terse like smart caveman/);
    assert.match(agents, /skills\/caveman\/SKILL\.md/);

    assert.equal(read(path.join(ctx.home, '.agents', 'skills', 'caveman', 'SKILL.md')), CAVEMAN_SKILL);
    assert.ok(fs.existsSync(path.join(ctx.home, '.agents', 'skills', 'cavecrew', 'SKILL.md')));
    assert.equal(read(path.join(legacy, 'SKILL.md')), CAVEMAN_SKILL);

    assert.match(read(path.join(ctx.codexHome, 'prompts', 'caveman.md')), /Switch caveman/);
    assert.match(read(path.join(ctx.codexHome, 'prompts', 'caveman-commit.md')), /Conventional Commits/);
  } finally {
    fs.rmSync(ctx.root, { recursive: true, force: true });
  }
});

test('codex install uses non-empty AGENTS.override.md instead of AGENTS.md', () => {
  const ctx = freshEnv();
  try {
    const agents = path.join(ctx.codexHome, 'AGENTS.md');
    const override = path.join(ctx.codexHome, 'AGENTS.override.md');
    fs.writeFileSync(agents, 'user agents\n');
    fs.writeFileSync(override, 'user override\n');

    const r = runInstaller(ctx);
    assert.equal(r.status, 0, r.stderr);

    assert.doesNotMatch(read(agents), /<!-- caveman-begin -->/);
    assert.match(read(override), /user override/);
    assert.match(read(override), /<!-- caveman-begin -->/);
  } finally {
    fs.rmSync(ctx.root, { recursive: true, force: true });
  }
});

test('codex AGENTS merge is idempotent', () => {
  const ctx = freshEnv();
  try {
    const first = runInstaller(ctx);
    const second = runInstaller(ctx);
    assert.equal(first.status, 0, first.stderr);
    assert.equal(second.status, 0, second.stderr);

    const agents = read(path.join(ctx.codexHome, 'AGENTS.md'));
    assert.equal(count(agents, '<!-- caveman-begin -->'), 1);
    assert.equal(count(agents, '<!-- caveman-end -->'), 1);
  } finally {
    fs.rmSync(ctx.root, { recursive: true, force: true });
  }
});

test('uninstall strips Codex markers and removes prompt and skill files', () => {
  const ctx = freshEnv();
  try {
    fs.writeFileSync(path.join(ctx.codexHome, 'AGENTS.md'),
      'prefix\n\n<!-- caveman-begin -->\nold\n<!-- caveman-end -->\n\nsuffix\n');
    fs.writeFileSync(path.join(ctx.codexHome, 'AGENTS.override.md'),
      'override\n\n<!-- caveman-begin -->\nold\n<!-- caveman-end -->\n');
    fs.mkdirSync(path.join(ctx.codexHome, 'prompts'), { recursive: true });
    fs.writeFileSync(path.join(ctx.codexHome, 'prompts', 'caveman.md'), 'prompt');
    fs.mkdirSync(path.join(ctx.home, '.agents', 'skills', 'caveman'), { recursive: true });
    fs.writeFileSync(path.join(ctx.home, '.agents', 'skills', 'caveman', 'SKILL.md'), 'skill');

    const r = runInstaller(ctx, ['--uninstall']);
    assert.equal(r.status, 0, r.stderr);

    assert.equal(read(path.join(ctx.codexHome, 'AGENTS.md')), 'prefix\n\nsuffix\n');
    assert.equal(read(path.join(ctx.codexHome, 'AGENTS.override.md')), 'override\n');
    assert.equal(fs.existsSync(path.join(ctx.codexHome, 'prompts', 'caveman.md')), false);
    assert.equal(fs.existsSync(path.join(ctx.home, '.agents', 'skills', 'caveman')), false);
  } finally {
    fs.rmSync(ctx.root, { recursive: true, force: true });
  }
});
