/**
 * Replays games recorded by the Python engine and checks that this one gives
 * exactly the same answer to every move: states, events, errors and all.
 *
 *   npm test                        the committed games
 *   REPLAYS=big.json npm test       another batch (see backend/tools/export_frontend.py)
 */
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { test } from 'node:test'
import { LEVELS, playMove, startGame } from '../src/engine/game.ts'
import { InvalidMoveError } from '../src/engine/turn.ts'
import type { Axis, Direction, GameView, Move } from '../src/engine/types.ts'

interface Replay {
  level: string
  moves: string
  checks: string
}

const file = process.env.REPLAYS ?? new URL('./replays.json', import.meta.url)
const replays = JSON.parse(readFileSync(file, 'utf8')) as Replay[]

const check = (text: string) => createHash('sha256').update(text).digest('hex').slice(0, 8)

/** "+x" is a step, "y2-" a counter-clockwise turn of layer 2 around y. */
function readMove(text: string): Move {
  if (text === 'wait' || text === 'interact') return { action: text }
  if (text.length === 2) return { action: 'step', direction: text as Direction }
  return { action: 'rotate', axis: text[0] as Axis, layer_index: Number(text[1]), clockwise: text[2] === '+' }
}

for (const { level_id } of LEVELS) {
  test(`${level_id} plays the same as in Python`, () => {
    const games = replays.filter((replay) => replay.level === level_id)
    assert.ok(games.length > 0, 'no recorded games for this level')
    const endings = new Set<string>()

    for (const { moves, checks } of games) {
      const expected = checks.split(' ')
      let game: GameView = startGame(level_id)
      assert.equal(check(JSON.stringify(game)), expected[0], 'different starting state')

      moves.split(' ').forEach((text, i) => {
        let answer: string
        try {
          game = playMove(game.state, readMove(text))
          answer = JSON.stringify(game)
        } catch (error) {
          if (!(error instanceof InvalidMoveError)) throw error
          answer = error.message
        }
        assert.equal(check(answer), expected[i + 1], `different answer to move ${i + 1} of: ${moves}`)
      })
      endings.add(game.state.status)
    }

    // Otherwise the recording has stopped covering how games end.
    assert.ok(endings.has('won') && endings.has('lost'), `only saw ${[...endings].join(', ')}`)
  })
}
