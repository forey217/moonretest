import {readFileSync} from 'node:fs'
import {run_json} from '../_build/host/engine.mjs'
try {
 const path = process.argv[2] ?? '-'
 const raw = readFileSync(path === '-' ? 0 : path,'utf8').replace(/^\uFEFF/u,'')
 const response = JSON.parse(run_json(raw))
 console.log(JSON.stringify(response,null,2))
 if(!response.ok) process.exitCode=2
} catch (error) {
 console.error(error.message)
 process.exitCode=1
}
