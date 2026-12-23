import test from 'node:test'
import assert from 'node:assert/strict'
import { advance, bot, champion, deal, deck, hypothetical, legal, observation, pips } from '../engine.ts'

const rules = { target: 100, cap: 25, run: 25, first: 10, all: false }

test('duel deals all 28 tiles and opens double-six; legacy is four-by-seven', () => {
  const game = deal(undefined, 'duel')
  assert.deepEqual(game.racks.map((r) => r.length), [14, 14])
  assert.deepEqual(game.racks.flat().sort((a, b) => a - b), [...deck].sort((a, b) => a - b))
  assert.deepEqual(legal(game), [{ tile: 66, left: false }])
  assert.deepEqual(deal().racks.map((r) => r.length), [7, 7, 7, 7])
  const view = observation(game, rules)
  assert.ok(!Object.hasOwn(view, 'racks'))
  assert.deepEqual(hypothetical(view)(() => 0.5)[1 - game.turn].sort(),
    game.racks[1 - game.turn].slice().sort())
  const opener = game.turn
  advance(game, rules, legal(game)[0])
  assert.equal(game.turn, 1 - opener)
})

test('one turn passes to the other seat; a block compares only the two racks', () => {
  const g = deal(undefined, 'duel')
  Object.assign(g, { opening: false, line: [66], racks: [[11, 22], [16, 55]], turn: 0, history: [] })
  assert.deepEqual(legal(g), [])
  advance(g, rules)
  assert.equal(g.turn, 1)
  assert.deepEqual(g.bonus, [0, 10])
  assert.deepEqual(legal(g), [{ tile: 16, left: false }])
  g.racks = [[44], [6, 11]]
  g.line = [66]
  advance(g, rules, { tile: 6, left: false })
  assert.equal(g.winner, 1)
  assert.deepEqual(g.scores, [0, 18])
  assert.match(g.result, /^Tranque/)
  const next = deal(g)
  assert.equal(next.turn, 1)
  assert.equal(next.opening, false)
  assert.equal(next.racks.length, 2)
  assert.deepEqual(next.scores, [0, 18])
})

test('full online duel reaches target using deterministic legal opponent-only bot decisions', () => {
  let g = deal(undefined, 'duel')
  for (let h = 0; h < 40; h++) {
    for (let t = 0; g.winner === null && t < 60; t++) {
      assert.ok(g.turn === 0 || g.turn === 1)
      const v = observation(g, rules)
      const move = bot(v, 4)
      assert.deepEqual(move, bot(v, 4))
      if (move) assert.ok(legal(g).some((x) => x.tile === move.tile && x.left === move.left))
      else assert.equal(legal(g).length, 0)
      advance(g, rules, move)
    }
    assert.notEqual(g.winner, null, 'hand terminates')
    assert.equal(g.racks.flat().length + g.line.length, 28)
    if (champion(g.scores, rules.target, g.winner!) !== null) return
    const previous = g
    g = deal(previous)
    assert.equal(g.turn, previous.winner)
    assert.equal(pips(g.racks.flat()), pips(deck))
  }
  assert.fail('match did not reach target in 40 hands')
})
