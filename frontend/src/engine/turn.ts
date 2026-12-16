/**
 * Resolves one full turn (GDD sec 6, 7, 8). Port of backend/app/core/engine.py:
 *
 *   1. The player's action. An illegal one throws and uses no turn.
 *   2. Walking into a guard's room is an instant loss.
 *   3. Standing on the exit with the gold wins, before the guards act.
 *   4. Each guard takes one patrol step, then looks.
 *   5. Any guard Alerted is a loss.
 *
 * Pure: a state goes in and new ones come out, which keeps undo and replay easy.
 */
import { DIRECTIONS, compareCells, directionBetween, isConnected, levelFacing, neighbor, rotateLayer, sameCell } from './matrix.ts'
import { nextStepToward } from './pathfinding.ts'
import { coordToKey } from './types.ts'
import type { Coordinate, DetectionState, Direction, Guard, Move, VaultState } from './types.ts'

/** The action isn't possible right now. No turn is used. */
export class InvalidMoveError extends Error {}

export interface Turn {
  state: VaultState
  /** The vault after the player's action, before any guard responded. */
  afterAction: VaultState
  /** What happened, in order. The first entry is the player's own action. */
  events: string[]
}

const show = (cell: Coordinate) => `(${cell.join(', ')})`

// --- vision (GDD sec 7) ----------------------------------------------------------

/** A guard sees its own room, and the next one if it faces an open doorway. */
export function visibleCells(state: VaultState, guard: Guard): Coordinate[] {
  const ahead = neighbor(guard.position, guard.facing)
  return isConnected(state, guard.position, ahead) ? [guard.position, ahead].sort(compareCells) : [guard.position]
}

/** One level up for each turn in view; being in the guard's own room skips straight to the top. */
function nextDetection(state: VaultState, guard: Guard): DetectionState {
  if (sameCell(state.player_position, guard.position)) return 'alerted'
  if (visibleCells(state, guard).some((cell) => sameCell(cell, state.player_position)))
    return guard.detection === 'unaware' ? 'suspicious' : 'alerted'
  return guard.detection === 'suspicious' ? 'unaware' : guard.detection
}

// --- guard movement --------------------------------------------------------------

/**
 * One step along the patrol route. The path is worked out from the doors as
 * they are now, so a guard carried off its beat by a turn walks back to it,
 * and waits if there's no way through.
 */
function patrolStep(state: VaultState, guard: Guard): Guard {
  const route = guard.patrol_route
  if (route.length < 2) return guard

  let index = guard.route_index % route.length
  if (sameCell(guard.position, route[index])) index = (index + 1) % route.length

  const next = nextStepToward(state, guard.position, route[index])
  if (!next) return { ...guard, route_index: index }
  const facing = levelFacing(directionBetween(guard.position, next), guard.facing)
  return { ...guard, position: next, facing, route_index: index }
}

// --- player actions --------------------------------------------------------------

function blockedReason(state: VaultState, direction: Direction): string | null {
  const here = state.player_position
  const target = neighbor(here, direction)
  if (!isConnected(state, here, target)) return `No open door toward ${direction} from ${show(here)}`
  if (state.rooms[coordToKey(target)].locked && !state.has_key) return `Room ${show(target)} is locked`
  return null
}

/** Directions the player may step in. Says nothing about safety: walking into a guard's room is allowed, and loses. */
export function legalSteps(state: VaultState): Direction[] {
  if (state.status !== 'in_progress') return []
  return DIRECTIONS.filter((direction) => blockedReason(state, direction) === null)
}

/** Whether there is something to pick up in the player's room. */
export function canInteract(state: VaultState): boolean {
  if (state.status !== 'in_progress') return false
  const room = state.rooms[coordToKey(state.player_position)]
  return room.has_key || (room.room_type === 'objective' && !state.has_objective)
}

function act(state: VaultState, move: Move): [VaultState, string] {
  switch (move.action) {
    case 'rotate': {
      const { axis, layer_index, clockwise } = move
      const way = clockwise ? 'clockwise' : 'counter-clockwise'
      return [rotateLayer(state, axis, layer_index, clockwise), `Rotated ${axis}-layer ${layer_index} ${way}`]
    }
    case 'step': {
      const blocked = blockedReason(state, move.direction)
      if (blocked) throw new InvalidMoveError(blocked)
      const target = neighbor(state.player_position, move.direction)
      const facing = levelFacing(move.direction, state.player_facing)
      return [{ ...state, player_position: target, player_facing: facing }, `Player moved to ${show(target)}`]
    }
    case 'wait':
      return [state, 'Player waited']
    case 'interact': {
      if (!canInteract(state)) throw new InvalidMoveError('Nothing to interact with here')
      const here = coordToKey(state.player_position)
      const room = state.rooms[here]
      if (!room.has_key) return [{ ...state, has_objective: true }, 'Picked up the gold']
      return [{ ...state, rooms: { ...state.rooms, [here]: { ...room, has_key: false } }, has_key: true }, 'Picked up the key']
    }
  }
}

// --- the turn --------------------------------------------------------------------

export function playTurn(before: VaultState, move: Move): Turn {
  if (before.status !== 'in_progress') throw new InvalidMoveError(`The game is over (${before.status})`)

  const [afterAction, summary] = act(before, move)
  const events = [summary]
  const finish = (state: VaultState): Turn => ({
    state: { ...state, turn_count: state.turn_count + 1 },
    afterAction,
    events,
  })

  const met = afterAction.guards.find((guard) => sameCell(guard.position, afterAction.player_position))
  if (met) {
    events.push(`${met.guard_id} is alerted: you walked into its room`)
    const guards = afterAction.guards.map((guard) => (guard === met ? { ...guard, detection: 'alerted' as const } : guard))
    return finish({ ...afterAction, guards, status: 'lost' })
  }

  if (afterAction.has_objective && sameCell(afterAction.player_position, afterAction.exit_position)) {
    events.push('Escaped with the gold: you win')
    return finish({ ...afterAction, status: 'won' })
  }

  // Guards move first, then look at the world as it is after the move.
  const moved = { ...afterAction, guards: afterAction.guards.map((guard) => patrolStep(afterAction, guard)) }
  const guards = moved.guards.map((guard) => {
    const detection = nextDetection(moved, guard)
    if (detection !== guard.detection) events.push(`${guard.guard_id} is now ${detection}`)
    return { ...guard, detection }
  })

  const lost = guards.some((guard) => guard.detection === 'alerted')
  if (lost) events.push('A guard raised the alarm: you lose')
  return finish({ ...moved, guards, status: lost ? 'lost' : moved.status })
}
