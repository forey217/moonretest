import { readFileSync } from 'node:fs'
import { parseArgs } from 'node:util'

const usage = `Usage: node scripts/cli.mjs [file.json | -]
Reads one JSON request from a file or stdin. Run npm run build first.
Example: node scripts/cli.mjs examples/smoke.json
Exit codes: 0 success, 1 I/O or build error, 2 invalid request or arguments.`

async function main() {
  let args
  try {
    args = parseArgs({
      options: { help: { type: 'boolean', short: 'h' } },
      allowPositionals: true
    })
  } catch (error) {
    console.error(error.message + '\n' + usage)
    return 2
  }
  if (args.values.help) {
    console.log(usage)
    return 0
  }
  if (args.positionals.length > 1) {
    console.error(usage)
    return 2
  }
  const path = args.positionals[0] ?? '-'
  const { run_json } = await import('../_build/host/engine.mjs')
  const raw = readFileSync(path === '-' ? 0 : path, 'utf8').replace(/^\uFEFF/u, '')
  const response = JSON.parse(run_json(raw))
  console.log(JSON.stringify(response, null, 2))
  return response.ok ? 0 : 2
}

try {
  process.exitCode = await main()
} catch (error) {
  console.error(error.code === 'ERR_MODULE_NOT_FOUND' ? 'Build the engine with npm run build first.' : error.message)
  process.exitCode = 1
}
