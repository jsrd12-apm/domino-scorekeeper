import {deal,advance,deck,observation,baselineBot as bot,duelLimit,bot as experiment} from '../../../online/engine.ts'
import assert from 'node:assert/strict'
const rules={scoring:'hands-v1',bestOf:3,target:2,all:false,first:0,cap:0,run:0}
// Fixed prospective seeds. The two observations within a pair are dependent,
// so compute the standard error from paired means, not individual hands.
const confirm=process.argv.includes('--confirm')
const n=confirm?2048:256
for(const level of [3,4]){
  let seed=(confirm?20261221:141218)+level,changed=0
  const pairs=[],early=[],all=[]
  const random=()=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)/4294967296)
  for(let i=0;i<n;i++){
    const tiles=[...deck]
    for(let k=27;k>0;k--){
      const j=Math.floor(random()*(k+1))
      ;[tiles[k],tiles[j]]=[tiles[j],tiles[k]]
    }
    let wins=0
    for(const seat of [0,1]){
      const g=deal(undefined,'duel',rules)
      g.racks=[tiles.slice(0,14),tiles.slice(14)]
      g.turn=g.opener=g.racks[0].includes(66)?0:1
      while(g.winner===null){
        const v=observation(g,rules)
        let m
        if(g.turn===seat){
          const t=performance.now()
          m=experiment(v,level)
          const elapsed=performance.now()-t
          all.push(elapsed)
          if(28-g.line.length>duelLimit){
            early.push(elapsed)
            const old=bot(v,level)
            if(old?.tile!==m?.tile||old?.left!==m?.left)changed++
          }
        }else m=bot(v,level)
        advance(g,rules,m)
      }
      wins+=Number(g.winner===seat)
    }
    pairs.push(wins/2)
  }
  const p=pairs.reduce((x,y)=>x+y,0)/n
  const half=1.96*Math.sqrt(pairs.reduce((x,y)=>x+(y-p)**2,0)/(n*(n-1)))
  function latency(xs){
    xs.sort((x,y)=>x-y)
    return {calls:xs.length,p95:xs[Math.ceil(xs.length*.95)-1],max:xs.at(-1)}
  }
  console.log(JSON.stringify({level,n,hands:n*2,wins:n*2*p,split:[0,.5,1].map(x=>pairs.filter(y=>y===x).length),
    p,ci95:[p-half,p+half],changed,early:latency(early),all:latency(all)}))
  assert.ok(changed>0)
}
