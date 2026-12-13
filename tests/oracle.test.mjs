import {run_json} from '../_build/host/engine.mjs'
import {readFileSync,readdirSync} from 'node:fs'
import test from 'node:test'
import assert from 'node:assert/strict'
const call = request => JSON.parse(run_json(JSON.stringify(request)))
function solve(input,options={}){
 const r=call({input,...options})
 assert.equal(r.ok,true,JSON.stringify(r))
 assert.equal(call({input,audit:r.result}).ok,true,JSON.stringify(r))
 return r.result
}
test('node limit returns a useful but uncertified selection',()=>{
 const {input}=JSON.parse(readFileSync('examples/smoke.json'))
 const p=solve(input,{limit:1})
 assert.equal(p.optimal,false)
 assert.equal(p.score,27)
 assert.equal(call({input,audit:{...p,optimal:true}}).ok,false)
})
test('reject bad numeric fields, typos and forged results',()=>{
 const {input}=JSON.parse(readFileSync('examples/smoke.json'))
 const p=solve(input)
 assert.equal(call({input,audit:{...p,cost:p.cost+.5}}).ok,false)
 assert.equal(call({input:{...input,extra:1}}).ok,false)
 assert.equal(call({input,typo:1}).ok,false)
 assert.equal(call({input,limit:1.1}).ok,false)
 const q=solve(input,{selected:['login']})
 assert.equal(q.score,4)
 assert.equal(call({input,audit:{...q,evidence:p.evidence}}).ok,false)
 input.cases[0].cost=1.5
 assert.equal(call({input}).ok,false)
})
let seed=71397
function rand(k){
 seed=(Math.imul(1664525,seed)+1013904223)>>>0
 return Math.floor(seed/4294967296*k)
}
for(const path of readdirSync('examples').filter(n=>n.endsWith('.json'))){
 test(path,()=>{
  const {input}=JSON.parse(readFileSync('examples/'+path))
  const p=solve(input)
  assert.deepEqual(solve(input),p)
  assert.equal(call({input,audit:{...p,cost:p.cost+1}}).ok,false)
  check(input,p)
 })
}
function check(s,p){
 let best=[-1,0,0]
 for(let mask=0;mask<2**s.cases.length;mask++){
  const group=s.cases.filter((_,i)=>mask>>i&1)
  const names=group.map(c=>c.id)
  const cost=group.reduce((t,c)=>t+c.cost,0)
  if(cost>s.budget || s.mandatory.some(k=>!names.includes(k)) || s.excluded.some(k=>names.includes(k)))continue
  const score=s.needs.reduce((t,n)=>t+n.weight*Math.min(n.copies,group.filter(c=>c.covers.includes(n.id)).length),0)
  if(score>best[0] || score===best[0] && (cost<best[1] || cost===best[1] && names.length<best[2])) best=[score,cost,names.length]
 }
 assert.ok(p.optimal)
 assert.deepEqual([p.score,p.cost,p.selected.length],best,JSON.stringify(s))
}
test('400 fixed-seed suites vs exhaustive subsets',()=>{
 for(let i=0;i<400;i++){
  const needs=Array.from({length:1+rand(6)},(_,j)=>({id:'n'+j,copies:1+rand(3),weight:1+rand(9)}))
  const cases=Array.from({length:2+rand(8)},(_,j)=>({id:'c'+j,cost:rand(7),covers:needs.filter(()=>rand(2)).map(n=>n.id)}))
  const input={needs,cases,mandatory:rand(2)?['c0']:[],excluded:rand(2)?['c1']:[],budget:cases[0].cost+rand(12)}
  check(input,solve(input))
 }
})
test('invalid inputs',()=>{
 const {input}=JSON.parse(readFileSync('examples/smoke.json'))
 for(const patch of [{budget:0},{mandatory:['x']},{excluded:['login']},{needs:[]},{cases:[...input.cases,...input.cases]}])assert.equal(call({input:{...input,...patch}}).ok,false)
})
