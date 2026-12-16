/**
 * What the rest of the app uses to play: the level list, and a view of the
 * game after each move with everything the rules make of it, so that the
 * scene and the HUD never work out a rule themselves.
 *
 * The levels come from the Python project (backend/tools/export_frontend.py).
 */
import levelData from './levels.json' with { type: 'json' }
import { openDoorways } from './matrix.ts'
import { canInteract, legalSteps, playTurn, visibleCells } from './turn.ts'
import type { Turn } from './turn.ts'
import type { GameView, LevelSummary, Move, VaultState } from './types.ts'

interface Level extends LevelSummary {
  start: VaultState
}
// TypeScript reads the JSON's strings and arrays too loosely to match. The
// Python models validated this data when it was exported.
const DATA = levelData as unknown as Level[]

export const LEVELS: LevelSummary[] = DATA.map(({ level_id, name }) => ({ level_id, name }))

function view(state: VaultState, turn?: Turn): GameView {
  return {
    state,
    events: turn?.events ?? [],
    after_action: turn?.afterAction ?? null,
    legal_steps: legalSteps(state),
    can_interact: canInteract(state),
    open_doorways: openDoorways(state),
    guard_sight: Object.fromEntries(state.guards.map((guard) => [guard.guard_id, visibleCells(state, guard)])),
  }
}

export function startGame(levelId: string): GameView {
  const level = DATA.find((entry) => entry.level_id === levelId)
  if (!level) throw new Error(`No level with id ${levelId}`)
  return view(level.start)
}

/** Plays one turn. Throws InvalidMoveError if the move isn't possible. */
export function playMove(state: VaultState, move: Move): GameView {
  const turn = playTurn(state, move)
  return view(turn.state, turn)
}
