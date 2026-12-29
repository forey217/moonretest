import { spawnSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import assert from 'node:assert/strict'
import test from 'node:test'

const run = (args = [], input = '') => spawnSync(process.execPath, ['scripts/cli.mjs', ...args],
  { encoding: 'utf8', input, timeout: 15000 })

test('file, BOM-prefixed stdin and audit agree', () => {
  const file = 'examples/smoke.json'
  const raw = readFileSync(file, 'utf8')
  const a = run([file])
  const b = run(['-'], '\uFEFF' + raw)
  assert.equal(a.status, 0, a.stderr)
  assert.equal(b.status, 0, b.stderr)
  assert.deepEqual(JSON.parse(a.stdout), JSON.parse(b.stdout))
  const {input} = JSON.parse(raw)
  const audit = JSON.parse(a.stdout).result
  const checked = run([], JSON.stringify({input, audit}))
  assert.equal(checked.status, 0, checked.stderr)
  assert.deepEqual(JSON.parse(checked.stdout), {ok: true, result: true})
})

test('help, invalid requests, extra arguments, and missing files have distinct statuses', () => {
  const help = run(['--help'])
  assert.equal(help.status, 0)
  assert.match(help.stdout, /Usage:/)
  const bad = run([], '{')
  assert.equal(bad.status, 2)
  assert.equal(JSON.parse(bad.stdout).ok, false)
  assert.equal(run(['-', '-']).status, 2)
  assert.equal(run(['examples/does-not-exist.json']).status, 1)
})
