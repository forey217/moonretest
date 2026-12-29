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
  const request=JSON.parse(readFileSync('examples/'+path))
  assert.ok(call(request).ok)
  const {input}=request
  const p=solve(input)
  assert.deepEqual(solve(input),p)
  assert.equal(call({input,audit:{...p,cost:p.cost+1}}).ok,false)
  check(input,p)
 })
}
function enumerate(s){
 let best=[-1,0,0]
 for(let mask=0;mask<2**s.cases.length;mask++){
  const group=s.cases.filter((_,i)=>mask>>i&1)
  const names=group.map(c=>c.id)
  const cost=group.reduce((t,c)=>t+c.cost,0)
  if(cost>s.budget || s.mandatory.some(k=>!names.includes(k)) || s.excluded.some(k=>names.includes(k)))continue
  const score=s.needs.reduce((t,n)=>t+n.weight*Math.min(n.copies,group.filter(c=>c.covers.includes(n.id)).length),0)
  if(score>best[0] || score===best[0] && (cost<best[1] || cost===best[1] && names.length<best[2])) best=[score,cost,names.length]
 }
 return best
}
function check(s,p){
 const best=enumerate(s)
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

test('1000 bounded searches bracket the exhaustive optimum, including all tie-breaks', () => {
 for (let i=0;i<1000;i++) {
  const needs=Array.from({length:1+rand(6)},(_,j)=>({id:'n'+j,copies:1+rand(4),weight:1+rand(10000)}))
  const cases=Array.from({length:2+rand(8)},(_,j)=>({id:'c'+j,cost:rand(4)?rand(1000001):0,covers:needs.filter(()=>rand(2)).map(n=>n.id)}))
  const input={needs,cases,mandatory:rand(2)?['c0']:[],excluded:rand(2)?['c1']:[],budget:cases[0].cost+rand(1200000)}
  const best=enumerate(input)
  const r=call({input,review:true,limit:1+rand(8)})
  assert.ok(r.ok,JSON.stringify(r))
  const {plan,score_ceiling,gaps}=r.result
  assert.ok(plan.score<=best[0] && best[0]<=score_ceiling && score_ceiling<=plan.target,JSON.stringify({input,best,plan,score_ceiling}))
  if(plan.optimal) assert.deepEqual([plan.score,plan.cost,plan.selected.length],best)
  assert.ok(call({input,audit:plan}).ok)
  const missing=plan.evidence.filter(e=>e.missing>0)
  assert.equal(gaps.length,missing.length)
  for(const [j,e] of missing.entries()) {
   const choices=cases.filter(c=>c.covers.includes(e.need) && !plan.selected.includes(c.id) && !input.excluded.includes(c.id))
    .sort((a,b)=>a.cost-b.cost).slice(0,e.missing)
   const extra_cost=choices.reduce((a,c)=>a+c.cost,0)
   assert.deepEqual(gaps[j],{need:e.need,additions:choices.map(c=>c.id),extra_cost,
    extra_budget:Math.max(0,plan.cost+extra_cost-input.budget),unavailable:e.missing-choices.length})
  }
  const full=solve(input)
  assert.deepEqual([full.score,full.cost,full.selected.length],best)
 }
})
test('timing integration, conflicting options and ambiguous numbers',()=>{
 const req=JSON.parse(readFileSync('examples/timing-review.json'))
 const {input,timings}=req
 const {plan,gaps}=call(req).result
 assert.deepEqual(plan.selected,['login','checkout'])
 assert.deepEqual([plan.cost,plan.score],[6,17])
 assert.deepEqual(gaps,[{need:'pay',additions:['wallet'],extra_cost:7,extra_budget:3,unavailable:0}])
 assert.ok(call({input,timings,audit:plan}).ok)
 assert.equal(call({input,audit:plan}).ok,false)
 assert.equal(call({...req,review:false}).ok,false)
 assert.equal(call({...req,selected:[]}).ok,false)
 assert.equal(call({...req,timings:[{...timings[0],typo:1}]}).ok,false)
 for(const n of ['10.000000000000000001','1e1','10,"budget":1','10,"\\u0062udget":1']){
  assert.equal(JSON.parse(run_json(JSON.stringify(req).replace('"budget":10','"budget":'+n))).ok,false,n)
 }
})
