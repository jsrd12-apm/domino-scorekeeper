import {readFileSync} from 'node:fs'
import assert from 'node:assert/strict'
import {a,b,advance,baselineBot as bot,bot as experiment,countTable,deal,deck,duelLimit,legal,observation,solveDeal} from '../../../online/engine.ts'
const rules={scoring:'hands-v1',bestOf:3,target:2,all:false,first:0,cap:0,run:0}
const norm=t=>Math.min(t,10*b(t)+a(t))
const read=path=>JSON.parse(readFileSync(new URL(path,import.meta.url)))
const fixtures=read('rows.json')
function replay(f,stop=f.line.length){
  const g=deal(undefined,'duel',rules)
  g.racks=structuredClone(f.racks)
  g.opener=g.turn=0
  f.line.forEach((t,i)=>g.racks[i%2].push(norm(t)))
  assert.deepEqual(g.racks.map(r=>r.length),[14,14])
  assert.deepEqual(g.racks.flat().sort(),[...deck].sort())
  for(const tile of f.line.slice(0,stop))advance(g,rules,{tile:norm(tile),left:false})
  assert.deepEqual(g.line,f.line.slice(0,stop))
  return g
}
const solve=(g,r=rules)=>solveDeal(observation(g,r),g.racks,{left:500000,until:Infinity})
function decision(g,values,l,r=rules){
  const v=observation(g,r), pick=experiment(v,l)
  const i=legal(g).findIndex(m=>m.tile===pick?.tile&&m.left===pick.left)
  assert.ok(i>=0)
  assert.equal(values[i],Math.max(...values),JSON.stringify({l,pick,values,line:g.line}))
  return pick
}
for(const [name,f] of Object.entries(fixtures)){
  const g=replay(f),v=observation(g,rules)
  const row=countTable(v).rows.find(r=>r.n===0)
  assert.equal(row.kind,({dead:'danger',cleanBlock:'block',earlyBlock:'safe',squeeze:'danger'})[name]??name)
  const pv=[]
  while(g.winner===null){
    const ms=legal(g),values=solve(g)
    assert.ok(values)
    if(!pv.length)for(const level of [3,4])decision(g,values,level)
    if(name==='squeeze'&&pv.length===1)assert.deepEqual(ms.map(m=>m.tile),[6])
    const m=ms[values.indexOf(Math.max(...values))]
    pv.push(m?.tile??-1)
    advance(g,rules,m)
  }
  assert.equal(g.winner,f.winner)
  assert.equal(g.finishKind,f.end)
  if(name==='cleanBlock'){
    assert.deepEqual(pv.filter(t=>t>=0&&t<10),[1,3,2,4])
    assert.ok(g.racks[0].includes(0)&&g.racks[1].includes(5)&&g.racks[1].includes(6))
    console.log('tranque racks',g.racks)
  }
  if(name==='dead')assert.deepEqual(g.racks[f.holder],[0])
  if(name==='safe')assert.ok(pv.includes(0))
  if(name==='squeeze')assert.deepEqual(pv.slice(0,3),[45,6,0])
  if(name==='earlyBlock')assert.ok(g.racks[f.holder].includes(0))
  console.log(name,row.h+1,row.c,'principal variation',pv.join(','),g.finishKind,'winner',g.winner)
}
// Reconstruct BEFORE each decision. The historical last-turns file's
// chain already includes the recorded play, so never subtract it as-is.
const {chain,orders}=read('orders.json')
const points={target:1000,first:0,run:0,cap:0,all:false}
let winning=0,passes=0,checked=0
assert.equal(orders.length,21)
for(const order of orders){
  const g=deal(undefined,'duel',points)
  const opener=(order.length-1)%2
  g.turn=g.opener=opener
  g.racks=[[],[22,33,12]]
  const targets=[]
  order.forEach((k,i)=>{
    const seat=(opener+i)%2
    if(seat===1)targets.push(i)
    if(k>=0)g.racks[seat].push(norm(chain[k][0]*10+chain[k][1]))
  })
  const selected=new Set([...targets.slice(-3),...targets.filter(i=>order[i]>=0).slice(-3)])
  assert.deepEqual(g.racks.flat().sort(),[...deck].sort())
  assert.deepEqual(g.racks.map(r=>r.length),[14,14])
  order.forEach((k,i)=>{
    if(selected.has(i)){
      checked++
      const vs=solve(g,points)
      if(!vs.length){
        passes++
        for(const l of [3,4])assert.equal(experiment(observation(g,rules),l),undefined)
      }else{
        if(Math.max(...vs)>0)winning++
        for(const l of [3,4]){
          decision(g,vs,l,points)
          decision(g,solve(g),l)
        }
      }
    }
    advance(g,points,k<0?undefined:{tile:norm(chain[k][0]*10+chain[k][1]),left:k<22})
  })
  assert.deepEqual(g.line,chain.map(([x,y])=>10*x+y))
  assert.deepEqual(g.racks,[[],[22,33,12]])
}
assert.deepEqual([checked,passes,winning],[67,4,0])
console.log('G',checked,'turns',passes,'passes',winning,'winning turns')
const cases=read('early.json')
assert.equal(Object.keys(cases).length,6)
for(const [name,f] of Object.entries(cases)){
  const g=replay(f),values=solve(g)
  assert.equal(g.racks.flat().length,duelLimit+1)
  assert.deepEqual([...new Set(values)].sort(),[-1,1])
  const original=observation(g,rules)
  const protectedGame={...g,racks:g.racks.map((r,i)=>i===g.turn?r:new Proxy(r,{
    get(target,key){assert.equal(key,'length');return target.length}
  }))}
  const v=observation(protectedGame,rules)
  assert.deepEqual(v,original)
  const row=countTable(v).rows.find(r=>r.n===0)
  assert.equal(countTable(v).rows.some(r=>r.n===6),false)
  assert.deepEqual(countTable(v).other.slice().sort(),g.racks[0].slice().sort())
  for(const l of [0,1,2])assert.deepEqual(experiment(v,l),bot(v,l))
  for(const l of [3,4]){
    const m=decision(g,values,l)
    assert.deepEqual(experiment(v,l),m)
    const next=structuredClone(g)
    advance(next,rules,m)
    if(name==='squeeze'){
      assert.equal(row.h,3)
      assert.equal(row.c,3)
      assert.ok(legal(next).length&&legal(next).every(q=>q.tile<10))
    }
    if(name==='cash')assert.equal(m.tile,0)
    if(name==='reserve'){assert.ok(m.tile>=10);assert.ok(bot(v,l).tile<10)}
    if(name==='close')assert.ok(m.tile<10&&a(next.line[0])!==0&&b(next.line.at(-1))!==0)
    if(name==='safe'||name==='block')assert.equal(row.kind,name)
    const after=observation(next,rules)
    assert.deepEqual(experiment(after,l),bot(after,l))
    for(const legacy of [{...v,rules:points},{...v,sizes:[7,7,7,7]}]){
      if(legacy.sizes.length===2)assert.deepEqual(experiment(legacy,l),bot(legacy,l))
      else assert.equal(countTable(legacy),undefined)
    }
  }
  console.log('13 left',name,experiment(v,4),'exact values',values)
}
