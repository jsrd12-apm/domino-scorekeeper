// Decimal encoding: 16 is the one-six. Only the public chain is oriented.
export type Rules = { scoring?: 'hands-v1'; bestOf?: 3|5|7; target: number; cap: number; run: number; first: number; all: boolean }
export type OnlineFormat = "pairs" | "duel"
export type Move = { tile: number; left: boolean }
export type Board = {
  line: number[]
  handsWon?: number[]
  opener?: number
  turn: number
  lastLeft: boolean
  passes: number
  bonus: number[]
  scores: number[]
  history: string[]
  // Public actions only. A room upgraded mid-hand can have a legacy prefix.
  actions?: (null | {seat:number; tile:number; left:boolean} |
    {seat:number; pass:true; bonus?:'first'|'run'; team?:number; points?:number})[]
  finishKind?: 'cap'|'out'|'blocked'

  winner: number | null
  result: string
}
// Per-seat bit sets inferred solely from public actions. Never parse display text.
type Reads = { missing: number[]; opened: number[]; owners: number[] }
const emptyReads = (): Reads => ({
  missing: [0, 0, 0, 0],
  opened: [0, 0, 0, 0],
  owners: [-1, -1],
})
export type Game = Board & { opening: boolean; racks: number[][]; reads: Reads }
export const deck = Array.from({ length: 7 }, (_, b) =>
  Array.from({ length: b + 1 }, (_, a) => 10 * a + b),
).flat()
export const a = (t: number) => Math.floor(t / 10),
  b = (t: number) => t % 10
const fits = (t: number, n: number) => a(t) === n || b(t) === n
const flip = (t: number) => 10 * b(t) + a(t)
export const pips = (rack: number[]) => rack.reduce((n, t) => n + a(t) + b(t), 0)
export function shuffle<T>(cards: T[]) {
  const bytes = crypto.getRandomValues(new Uint32Array(cards.length))
  for (let i = cards.length - 1; i > 0; i--) {
    const j = Math.floor((bytes[i] / 2 ** 32) * (i + 1))
    ;[cards[i], cards[j]] = [cards[j], cards[i]]
  }
  return cards
}
export function deal(previous?: Game, mode: OnlineFormat = previous?.racks.length === 2 ? "duel" : "pairs", rules?: Rules): Game {
  const forceSix = mode === 'duel' && rules?.scoring === 'hands-v1'
  const tiles = shuffle([...deck])
  const seats = mode === "duel" ? 2 : 4
  const handSize = tiles.length / seats
  const racks = Array.from({ length: seats }, (_, i) => tiles.slice(i * handSize, (i + 1) * handSize))
  const opener = (forceSix ? undefined : previous?.winner) ?? racks.findIndex((r) => r.includes(66))
  return {
    reads: emptyReads(),
    opening: forceSix || !previous,
    racks,
    // No reconstruction from a legacy score: bonuses are not hands.
    ...(previous ? previous.handsWon ? {handsWon:[...previous.handsWon]} : {} : {handsWon:[0,0]}),
    opener, turn: opener,
    scores: previous?.scores.slice() ?? [0, 0],
    line: [],
    lastLeft: false,
    passes: 0,
    bonus: [0, 0],
    history: [],
    winner: null,
    result: '',
  }
}
export function moves(line: number[], rack: number[], lastLeft: boolean, opening: boolean): Move[] {
  const out: Move[] = []
  for (const tile of rack) {
    if (!line.length) {
      if (!opening || tile === 66) out.push({ tile, left: false })
      continue
    }
    const l = a(line[0]),
      r = b(line.at(-1)!)
    if (l === r) {
      if (fits(tile, l)) out.push({ tile, left: line.length > 1 && lastLeft })
    } else {
      if (fits(tile, l)) out.push({ tile, left: true })
      if (fits(tile, r)) out.push({ tile, left: false })
    }
  }
  return out
}
export function legal(g: Game) {
  return g.winner === null ? moves(g.line, g.racks[g.turn], g.lastLeft, g.opening) : []
}
// Search collapses equivalent ends. A seated human can still choose either
// physical placement. Keep scoring based on the original distinct choices.
export function humanMoves(g: Game) {
  const options = legal(g)
  if (!g.line.length || a(g.line[0]) !== b(g.line.at(-1)!)) return options
  return options.concat(options.map(m => ({tile:m.tile,left:!m.left})))
}
export function place(line: number[], m: Move) {
  if (!line.length) line.push(m.tile)
  else if (m.left) line.unshift(b(m.tile) === a(line[0]) ? m.tile : flip(m.tile))
  else line.push(a(m.tile) === b(line.at(-1)!) ? m.tile : flip(m.tile))
}
export function advance(g: Game, rules: Rules, move?: Move) {
  const choices = legal(g)
  if (
    g.winner !== null ||
    (move ? !humanMoves(g).some((m) => m.tile === move.tile && m.left === move.left) : choices.length)
  )
    throw Error('Jugada no válida')
  apply(g, rules, choices, move, true)
}

// Both the authority and hypothetical deals settle through this same path.
function apply(g: Game, rules: Rules, choices: Move[], move: Move | undefined, record: boolean) {
  const seat = g.turn,
    next = (seat + 1) % g.racks.length,
    team = seat % 2,
    rack = g.racks[seat]
  const series = rules.scoring === 'hands-v1' && g.racks.length === 2
  const reads = (g.reads ??= emptyReads())
  let passAward: {bonus:'first'|'run'; team:number; points:number} | undefined
  let event = record ? seat + 1 + ' · ' : ''
  if (!move) {
    reads.missing[seat] |= (1 << a(g.line[0])) | (1 << b(g.line.at(-1)!))
    g.passes++
    if (record) event += 'Paso'
    if (!series && g.line.length === 1 && g.passes === 1) {
      g.bonus[1 - team] += rules.first
      if (record) passAward = {bonus:'first',team:1-team,points:rules.first}
      if (record) event += ' de salida +' + rules.first + ' para equipo ' + (2 - team)
    }
    if (!series && g.passes === 3) {
      g.bonus[next % 2] += rules.run
      if (record) passAward = {bonus:'run',team:next%2,points:rules.run}
      if (record) event += ' corrido +' + rules.run + ' para equipo ' + (1 + (next % 2))
    }
  } else {
    const cap =
      rack.length === 1 &&
      choices.length === 2 &&
      [g.line[0], g.line.at(-1)!].every((t) => a(t) !== b(t))
    const lead = !g.line.length
    place(g.line, move)
    if (lead || move.left) {
      reads.owners[0] = seat
      reads.opened[seat] |= 1 << a(g.line[0])
    }
    if (lead || !move.left) {
      reads.owners[1] = seat
      reads.opened[seat] |= 1 << b(g.line.at(-1)!)
    }
    rack.splice(rack.indexOf(move.tile), 1)
    g.lastLeft = move.left
    g.passes = 0
    if (record) event += a(move.tile) + '–' + b(move.tile) + (move.left ? ' ←' : ' →')
    if (cap && !series) g.bonus[team] += rules.cap
    if (!rack.length) {
      g.winner = seat
      if (record) g.finishKind = cap ? 'cap' : 'out'
      if (record) g.result = cap ? 'Capicúa' : 'Dominó'
    } else if (
      !g.racks.some((r) => r.some((t) => fits(t, a(g.line[0])) || fits(t, b(g.line.at(-1)!))))
    ) {
      const x = pips(rack),
        y = pips(g.racks[next])
      g.winner = x <= y ? seat : next
      if (record) g.finishKind = 'blocked'
      if (record)
        g.result = 'Tranque · ' + x + ' vs ' + y + (x === y ? ' · empate, gana quien trancó' : '')
    }
  }
  if (record) {
    const actions = g.actions ??= Array(g.history.length).fill(null)
    actions.push(move ? {seat,tile:move.tile,left:move.left} : {seat,pass:true,...passAward})
    g.history.push(event)
  }
  g.turn = next
  if (g.winner !== null) {
    const side = g.winner % 2
    if (record && g.handsWon) g.handsWon[side]++
    if (series) {
      g.scores = g.scores.map((score,i)=>score + Number(i===side))
      return
    }
    const points = handPoints(g.racks, side, rules.all)
    g.scores = g.scores.map((s, i) => s + g.bonus[i] + (i === side ? points : 0))
    if (record) g.result += ' · ' + points + (points === 1 ? ' punto' : ' puntos') + ' · bonos ' + g.bonus.join(' / ')
  }
}

function handPoints(racks: number[][], side: number, all: boolean) {
  return racks.reduce((n, r, i) => n + (all || i % 2 !== side ? pips(r) : 0), 0)
}

// Settlement is a projection of authoritative state, including rooms saved before
// this field existed. The engine advances turn immediately after the last play.
export function settlement(g: Game, rules: Rules) {
  const { winner, racks, turn: following } = g
  if (winner == null) return
  const award = rules.scoring === 'hands-v1' && racks.length===2
    ? { winner, handWins: 1 }
    : { winner, points: handPoints(racks, winner % 2, rules.all), all: rules.all }
  if (racks.some(r => !r.length)) return award
  const blocker = (following + racks.length - 1) % racks.length
  return { ...award, blocker, following, blockerPips: pips(racks[blocker]), followingPips: pips(racks[following]) }
}

function copyReads({ missing, opened, owners }: Reads): Reads {
  return { missing: [...missing], opened: [...opened], owners: [...owners] }
}

// Explicit allowlist, including for simulated players. No room or other racks.
export function observation(g: Game, rules: Rules) {
  return {
    line: [...g.line],
    rack: [...g.racks[g.turn]],
    sizes: g.racks.map((r) => r.length),
    turn: g.turn,
    lastLeft: g.lastLeft,
    opening: g.opening,
    passes: g.passes,
    bonus: [...g.bonus],
    scores: [...g.scores],
    rules: { ...rules },
    reads: copyReads(g.reads ?? emptyReads()),
  }
}
type View = ReturnType<typeof observation>
const mask = (t: number) => (1 << a(t)) | (1 << b(t))

// Count valid suffix allocations by remaining seat capacities. Each branch is
// weighted by its completions, so even tight pass constraints need no retries.
export function hypothetical(v: View, census?: {count:number}) {
  const known = new Set([...v.rack, ...v.line.map((t) => Math.min(t, flip(t)))])
  const pool = deck.filter((t) => !known.has(t))
  if (v.sizes.length === 2) {
    const other = 1 - v.turn
    if (known.size !== v.rack.length + v.line.length || pool.length !== v.sizes[other] ||
      pool.some((t) => v.reads.missing[other] & mask(t))) throw Error('Reparto incompatible con la mesa')
    return (_random: () => number) => v.turn === 0 ? [[...v.rack], [...pool]] : [[...pool], [...v.rack]]
  }
  const seats = [0, 1, 2, 3].filter((s) => s !== v.turn)
  const capacity = seats.map((s) => v.sizes[s])
  const allowed = pool.map((t) => seats.map((s) => !(v.reads.missing[s] & mask(t))))
  const memo = new Map<number, number>()
  function count(i: number): number {
    if (i === pool.length) return 1
    const key = i * 64 + capacity[0] * 8 + capacity[1]
    const cached = memo.get(key)
    if (cached !== undefined) return cached
    let total = 0
    for (let j = 0; j < 3; j++) {
      if (!capacity[j] || !allowed[i][j]) continue
      capacity[j]--
      total += count(i + 1)
      capacity[j]++
    }
    memo.set(key, total)
    return total
  }
  if (
    known.size !== v.rack.length + v.line.length ||
    capacity.some((n) => n < 0 || n > 7) ||
    capacity.reduce((x, y) => x + y, 0) !== pool.length ||
    !count(0)
  )
    throw Error('Reparto incompatible con la mesa')
  if (census) census.count=count(0)
  return (random: () => number, rank?:number) => {
    const hands: number[][] = [[], [], [], []]
    hands[v.turn] = [...v.rack]
    for (let i = 0; i < pool.length; i++) {
      let ticket = rank ?? Math.floor(random() * count(i))
      for (let j = 0; j < 3; j++) {
        if (!capacity[j] || !allowed[i][j]) continue
        capacity[j]--
        ticket -= count(i + 1)
        if (ticket < 0) {
          if (rank!==undefined) rank=ticket+count(i+1)
          hands[seats[j]].push(pool[i])
          break
        }
        capacity[j]++
      }
    }
    seats.forEach((s, j) => {
      capacity[j] = v.sizes[s]
    })
    return hands
  }
}

// Table.rank for four seats. Count a double once when measuring suit length.
function preferred(
  line: number[],
  rack: number[],
  sizes: number[],
  turn: number,
  reads: Reads,
  choices: Move[],
) {
  if (choices.length < 2) return choices[0]
  const mine = Array(7).fill(0),
    played = Array(7).fill(0)
  for (const t of rack) {
    mine[a(t)]++
    if (a(t) !== b(t)) mine[b(t)]++
  }
  for (const t of line) {
    played[a(t)]++
    if (a(t) !== b(t)) played[b(t)]++
  }
  const outside = (n: number) => 7 - played[n] - mine[n]
  const ends = [a(line[0]), b(line.at(-1)!)]
  // A double cannot change an end. If nobody else can go out this
  // rotation, keep a guaranteed exit and prefer a protected capicúa.
  if (line.length && rack.length === 2 && sizes.every((n) => n >= 2)) {
    const locked = (n: number) =>
      outside(n) === Number(!line.includes(n * 11) && !rack.includes(n * 11))
    let best: Move | undefined
    let value = -1
    for (const m of choices) {
      const last = rack[0] === m.tile ? rack[1] : rack[0]
      const chain = [...line]
      place(chain, m)
      const l = a(chain[0]),
        r = b(chain.at(-1)!)
      if (!(fits(last, l) && locked(l)) && !(fits(last, r) && locked(r))) continue
      const cap =
        l !== r && fits(last, l) && fits(last, r) && chain[0] !== l * 11 && chain.at(-1) !== r * 11
      const score = cap ? (locked(l) && locked(r) ? 2 : 1) : 0
      if (score > value) {
        value = score
        best = m
      }
    }
    if (best) return best
  }
  const danger = ends.some((n) => played[n] >= 5 && outside(n) === 1)
  const next = (turn + 1) % 4,
    partner = (turn + 2) % 4,
    previous = (turn + 3) % 4
  const late = sizes[next] <= 2 || sizes[previous] <= 2
  const { missing, opened, owners } = reads
  function rank(m: Move) {
    const x = a(m.tile),
      y = b(m.tile),
      sum = x + y
    if (!line.length)
      return (
        100 * Math.max(mine[x], mine[y]) + (x === y ? 90 : 10 * Math.min(mine[x], mine[y])) + sum
      )
    const side = m.left ? 0 : 1,
      covered = ends[side],
      other = ends[1 - side]
    const n = sum - covered,
      bit = 1 << n,
      support = mine[n] - 1,
      out = outside(n)
    let score = (danger ? 2 * sum : late ? sum : Math.floor(sum / 2)) + (x === y ? 6 : 0)
    const holdsDouble = x !== y && rack.includes(n * 11)
    score += 3 * (support - Number(holdsDouble)) + 3 * Math.max(-2, Math.min(3, support - out))
    if (n === other && n !== covered) score += support ? 2 * (support - out) : -3
    if (holdsDouble) score += 4
    if (opened[turn] & bit && support) score += 3
    if (owners[side] >= 0 && owners[side] % 2 !== turn % 2 && covered !== n) score += 3
    if (owners[side] === partner && covered !== other && covered !== n) score -= 5
    if (opened[partner] & bit && !(missing[partner] & bit)) score += 5
    if (missing[partner] & bit) score -= missing[partner] & (1 << other) ? 12 : 6
    if (missing[previous] & bit) score += 4
    if (owners[side] === partner && played[covered] >= 5 && out > 1) score -= 4
    if (missing[next] & bit) score += 8
    // Keep the seventh tile on an exposed end, or create a new cabeza.
    for (const end of m.left ? [n, other] : [other, n]) {
      if (!outside(end) && mine[end] - Number(fits(m.tile, end)) === 1) {
        score += ends.includes(end) ? 12 : 16
        break
      }
    }
    if (holdsDouble && n !== other && support === 1 && played[n] === 4) score -= 16
    return score
  }
  const scores = choices.map(rank)
  return choices[scores.indexOf(Math.max(...scores))]
}

export function champion(scores: number[], target: number, winner: number) {
  const [x, y] = scores
  if (Math.max(x, y) < target) return null
  return x === y ? winner % 2 : x > y ? 0 : 1
}
export function utility(v: View, scores: number[], winner: number) {
  const team = v.turn % 2
  const won = champion(scores, v.rules.target, winner)
  if (won !== null) return won === team ? 1000 : -1000
  return scores[team] - v.scores[team] - (scores[1 - team] - v.scores[1 - team])
}

// Perfect-information value within ONE fixed deal. The remaining-tile mask
// identifies all racks because no tile can change hands and there is no draw.
// Keep double flags for capicúa and both accrued bonuses for match settlement.
export function solveDeal(v: View, hands: number[][], budget: {left:number; until:number}) {
  const cache = new Map<string,number>()
  const bits = (t:number) => 1 << (b(t)*(b(t)+1)/2+a(t))
  const root:Game = {...v, line:[...v.line], racks:hands, winner:null, result:'', history:[]}
  const mask = hands.flat().reduce((n,t)=>n | bits(t),0)
  function after(g:Game, choices:Move[], m?:Move): Game {
    const next = {...g, line:[...g.line], racks:g.racks.slice(), bonus:[...g.bonus], reads:copyReads(g.reads)}
    next.racks[g.turn]=[...g.racks[g.turn]]
    apply(next,v.rules,choices,m,false)
    return next
  }
  function visit(g:Game, remaining:number): number | undefined {
    if (--budget.left < 0 || (!(budget.left & 63) && performance.now() >= budget.until)) return
    if (g.winner !== null) {
      if (v.rules.scoring === 'hands-v1' && hands.length===2) return g.winner===v.turn ? 1 : -1
      const us=v.turn%2, other=1-us
      const delta=g.scores[us]-v.scores[us]-g.scores[other]+v.scores[other]
      // Preserve the point margin even when every continuation loses the match.
      const won=champion(g.scores,v.rules.target,g.winner)
      return delta + (won===null ? 0 : won===us ? 10000 : -10000)
    }
    const key=[remaining,g.turn,g.passes,+g.lastLeft,g.line[0],g.line.at(-1),...g.bonus].join('/')
    const cached=cache.get(key)
    if (cached!==undefined) return cached
    const choices=legal(g)
    const maximize=g.turn%2===v.turn%2
    let best=maximize ? -Infinity : Infinity
    for (const m of choices.length ? choices : [undefined]) {
      const value=visit(after(g,choices,m), m ? remaining ^ bits(m.tile) : remaining)
      if (value===undefined) return
      best=maximize ? Math.max(best,value) : Math.min(best,value)
    }
    cache.set(key,best)
    return best
  }
  const choices=legal(root), result:number[]=[]
  for (const m of choices) {
    const value=visit(after(root,choices,m),mask ^ bits(m.tile))
    if (value===undefined) return
    result.push(value)
  }
  return result
}

export const duelLimit=12

// In a full duel the public chain and our rack determine the unseen tiles.
// A split is a resource count, not a promise that play won't block first.
const norm=(t:number)=>Math.min(t,flip(t))
const ends=(line:number[])=>[a(line[0]),b(line.at(-1)!)]
const touches=(t:number,e:number[])=>fits(t,e[0])||fits(t,e[1])
const count=(xs:number[],n:number)=>xs.filter(t=>fits(t,n)).length
export function countTable(v:View){
  const known=new Set([...v.rack,...v.line.map(norm)])
  const other=deck.filter(t=>!known.has(t))
  if(v.sizes.length!==2||v.sizes[v.turn]!==v.rack.length||other.length!==v.sizes[1-v.turn]||
      known.size!==v.line.length+v.rack.length||!v.line.includes(66)) return
  const rows=[]
  for(let n=0;n<6;n++){
    const double=11*n, ours=v.rack.includes(double)
    if(!ours&&!other.includes(double))continue
    const open=ends(v.line).filter(x=>x===n).length
    const h=count(ours?v.rack:other,n)-1,c=count(ours?other:v.rack,n)
    // One exposed opening still needs one closer. A second exposed end
    // cannot be shut in the same reply.
    const balance=h+open-c
    rows.push({n,double,ours,h,c,open,kind:!open&&!h&&!c?'dead':
      open===2||balance>0?'safe':balance===0?'danger':'block'})
  }
  return {other,rows}
}
export function bot(v: View, level: number, random = Math.random, hiddenLimit = 0, diagnostic?: {complete?:boolean}): Move | undefined {
  const base=baselineBot(v,level,random,hiddenLimit,diagnostic)
  if(!base||![3,4].includes(level)||v.rules.scoring!=='hands-v1'||
     v.sizes.length!==2||v.sizes[0]+v.sizes[1]<=duelLimit)return base
  const split=countTable(v)
  if(!split)return base
  const {other,rows}=split
  const choices=moves(v.line,v.rack,v.lastLeft,v.opening)
  if(choices.length<2)return base
  // Keep the incumbent on ties. Take a winning finish over a tactic,
  // then release, close, conserve openers, squeeze and preserve mobility.
  const lead=pips(other)-pips(v.rack)
  const rank=(m:Move)=>{
    const line=v.line.slice()
    place(line,m)
    const e=ends(line), mine=v.rack.filter(t=>t!==m.tile)
    if(!mine.length)return 1e7
    const ours=mine.filter(t=>touches(t,e)), theirs=other.filter(t=>touches(t,e))
    if(!ours.length&&!theirs.length)return pips(mine)<=pips(other)?1e7:-1e7
    let score=base.tile===m.tile&&base.left===m.left?12:0
    for(const r of rows){
      const {n,double,open,kind}=r
      if(kind==='dead'){
        // No route out for the holder. Shed pips for a block or keep
        // mobility to go out against a trapped opponent.
        score+=r.ours||lead<0?a(m.tile)+b(m.tile):2*ours.length-theirs.length
        continue
      }
      if(kind==='block'){
        if(fits(m.tile,n))score+=lead<0?a(m.tile)+b(m.tile):-2
        continue
      }
      if(kind==='safe'&&!(r.ours&&open&&r.h===r.c+1))continue
      if(r.ours&&m.tile===double)score+=100000
      else if(!r.ours&&open&&!e.includes(n))score+=10000
      else if(!open&&e.includes(n))score-=1000
      if(!open&&!e.includes(n)){
        const forced=theirs.length>0&&theirs.every(t=>fits(t,n))
        if(r.ours&&forced)score+=100
        score+=ours.filter(t=>!fits(t,n)).length-theirs.filter(t=>!fits(t,n)).length
      }
    }
    return score
  }
  let best=base,value=rank(best)
  for(const m of choices){
    const score=rank(m)
    if(score>value){best=m;value=score}
  }
  return best
}

// The paired-deal lab retains the unchanged search as its control.
export function baselineBot(v: View, level: number, random = Math.random, hiddenLimit = 0, diagnostic?: {complete?:boolean}): Move | undefined {
  const { line, rack, sizes, turn, reads, rules } = v
  const choices = moves(line, rack, v.lastLeft, v.opening)
  if (choices.length < 2) return choices[0]
  if (sizes.length === 2) {
    // No partner in a duel. The complement of the rack and public line is
    // inferable in a full deal; never read the authoritative opponent rack.
    const known = new Set([...rack, ...line.map((t) => Math.min(t, flip(t)))])
    const opponent = deck.filter((t) => !known.has(t))
    const rank = (m: Move) => {
      const remaining = rack.filter((t) => t !== m.tile)
      const chain = [...line]
      place(chain, m)
      const left = a(chain[0]), right = b(chain.at(-1)!)
      const playable = (r: number[]) => r.filter((t) => fits(t, left) || fits(t, right)).length
      const mine = playable(remaining), theirs = playable(opponent)
      const block = mine === 0 && theirs === 0
      const weight = a(m.tile) + b(m.tile)
      if (!remaining.length) return 1000 + weight
      if (level < 2) return weight
      if (block) return pips(remaining) <= pips(opponent) ? 500 + weight : -500 + weight
      return weight + 3 * mine - 4 * theirs + (theirs === 0 ? 30 : 0)
    }
    const pick=choices.reduce((best, action) => rank(action) > rank(best) ? action : best)
    if (level >= 3 && line.length && rack.length + opponent.length <= duelLimit &&
        opponent.length === sizes[1-turn] && known.size === rack.length + line.length &&
        !opponent.some(t=>v.reads.missing[1-turn] & mask(t))) {
      const values=solveDeal(v,turn===0 ? [rack,opponent] : [opponent,rack],
        {left:12000,until:performance.now()+40})
      if (values) {
        let best=0
        for (let i=1;i<choices.length;i++)
          if (values[i]>values[best] || (values[i]===values[best] && rank(choices[i])>rank(choices[best]))) best=i
        return choices[best]
      }
    }
    return pick
  }
  if (level === 0) return shuffle(choices)[0]
  if (level === 1) {
    const weight = (m: Move) => a(m.tile) + b(m.tile) + (a(m.tile) === b(m.tile) ? 3 : 0)
    return choices.sort((x, y) => weight(y) - weight(x))[0]
  }
  const pick = preferred(line, rack, sizes, turn, reads, choices)
  if (level === 2) return pick
  const samples = level === 3 ? 60 : 200
  const census={count:0}
  const sample = hypothetical(v,census)
  // Explicit lab opt-in only. Full enumeration uses a stable rank per deal.
  // If the node/time bound fires, reuse the original RNG stream for rollouts.
  let reuse: number[][][] | undefined
  if (hiddenLimit && line.length && sizes.every(n=>n<=hiddenLimit)) {
    const exact = census.count<=samples
    const worlds=Array.from({length:Math.min(samples,census.count)},(_,i)=>sample(random,exact?i:undefined))
    if (!exact) reuse=worlds
    const budget={left:12000,until:performance.now()+40}
    const values=choices.map(()=>0)
    let complete=true
    for (const hands of worlds) {
      const one=solveDeal(v,hands,budget)
      if (!one) { complete=false; break }
      one.forEach((value,k)=>values[k]+=value)
    }
    if (diagnostic) diagnostic.complete=complete
    if (complete) {
      let best=choices.indexOf(pick)
      for (let i=0;i<choices.length;i++) if(values[i]>values[best]) best=i
      return choices[best]
    }
  }
  const totals = choices.map(() => 0)
  for (let i = 0; i < samples; i++) {
    const hands = reuse?.[i] ?? sample(random)
    choices.forEach((move, k) => {
      const g: Game = {
        line: [...line],
        racks: hands.map((h) => [...h]),
        turn,
        reads: copyReads(reads),
        bonus: [...v.bonus],
        scores: [...v.scores],
        passes: v.passes,
        opening: v.opening,
        lastLeft: v.lastLeft,
        winner: null,
        history: [],
        result: '',
      }
      apply(g, rules, choices, move, false)
      while (g.winner === null) {
        const options = legal(g)
        const action =
          options.length < 2
            ? options[0]
            : preferred(
                g.line,
                g.racks[g.turn],
                g.racks.map((r) => r.length),
                g.turn,
                g.reads,
                options,
              )
        apply(g, rules, options, action, false)
      }
      totals[k] += utility(v, g.scores, g.winner)
    })
  }
  const best = Math.max(...totals)
  const gap = best - totals[choices.indexOf(pick)]
  return gap <= (line.length ? 0 : samples) ? pick : choices[totals.indexOf(best)]
}
