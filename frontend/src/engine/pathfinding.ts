/** Shortest paths through the doors as they are right now. Port of backend/app/core/pathfinding.py. */
import { connections, sameCell } from './matrix.ts'
import { coordToKey } from './types.ts'
import type { Coordinate, VaultState } from './types.ts'

/**
 * The first cell to move into on a shortest path from `start` to `goal`, or
 * null if already there or there is no way through. Ties always resolve the
 * same way, so guards are predictable.
 */
export function nextStepToward(state: VaultState, start: Coordinate, goal: Coordinate): Coordinate | null {
  const cameFrom = new Map<string, Coordinate>()
  const seen = new Set([coordToKey(start)])
  const queue = [start]

  for (const current of queue) {
    for (const next of connections(state, current)) {
      if (seen.has(coordToKey(next))) continue
      seen.add(coordToKey(next))
      cameFrom.set(coordToKey(next), current)
      if (!sameCell(next, goal)) {
        queue.push(next)
        continue
      }
      let step = next
      for (let back = current; !sameCell(back, start); back = cameFrom.get(coordToKey(back))!) step = back
      return step
    }
  }
  return null
}
