/**
 * The 3x3x3 grid: layer rotation and door connectivity (GDD sec 4, 5).
 * Port of backend/app/core/matrix.py, which explains the maths in full.
 *
 * Everything here is pure: states go in, new states come out.
 */
import { coordToKey, keyToCoord } from './types.ts'
import type { Axis, Coordinate, Direction, FaceType, Room, VaultState } from './types.ts'

const AXIS_INDEX: Record<Axis, number> = { x: 0, y: 1, z: 2 }

/** Unit vector of each direction, which are also world directions in the scene. */
export const DIRECTION_VECTOR: Record<Direction, Coordinate> = {
  '+x': [1, 0, 0],
  '-x': [-1, 0, 0],
  '+y': [0, 1, 0],
  '-y': [0, -1, 0],
  '+z': [0, 0, 1],
  '-z': [0, 0, -1],
}
export const DIRECTIONS = Object.keys(DIRECTION_VECTOR) as Direction[]

const OPPOSITE: Record<Direction, Direction> = { '+x': '-x', '-x': '+x', '+y': '-y', '-y': '+y', '+z': '-z', '-z': '+z' }

export const sameCell = (a: Coordinate, b: Coordinate) => a[0] === b[0] && a[1] === b[1] && a[2] === b[2]

/** The direction from a cell to the one next to it. */
export function directionBetween(from: Coordinate, to: Coordinate): Direction {
  const match = DIRECTIONS.find((direction) => sameCell(neighbor(from, direction), to))
  if (!match) throw new Error(`${from} and ${to} are not face-adjacent`)
  return match
}

/** The cell one step away. May be off the grid. */
export function neighbor([x, y, z]: Coordinate, direction: Direction): Coordinate {
  const [dx, dy, dz] = DIRECTION_VECTOR[direction]
  return [x + dx, y + dy, z + dz]
}

// --- rotation ------------------------------------------------------------------

/** Rotates a centered vector by +90° around `axis`, right-hand rule. The one rotation formula there is. */
function quarterTurn([x, y, z]: Coordinate, axis: Axis): Coordinate {
  if (axis === 'x') return [x, -z, y]
  if (axis === 'y') return [z, y, -x]
  return [-y, x, z]
}

/** Counter-clockwise is three clockwise turns, so there is no second formula to get wrong. */
function rotateVector(vector: Coordinate, axis: Axis, clockwise: boolean): Coordinate {
  let turned = vector
  for (let i = 0; i < (clockwise ? 1 : 3); i++) turned = quarterTurn(turned, axis)
  return turned
}

/** Grid positions run 0..2, so they are centered on 0 for the turn. */
export function rotateCoordinate([x, y, z]: Coordinate, axis: Axis, clockwise: boolean): Coordinate {
  const [tx, ty, tz] = rotateVector([x - 1, y - 1, z - 1], axis, clockwise)
  return [tx + 1, ty + 1, tz + 1]
}

export function rotateDirection(direction: Direction, axis: Axis, clockwise: boolean): Direction {
  const turned = rotateVector(DIRECTION_VECTOR[direction], axis, clockwise)
  return DIRECTIONS.find((other) => sameCell(DIRECTION_VECTOR[other], turned))!
}

/**
 * Which way someone faces after being turned toward `wanted`. People look
 * straight ahead, never at the floor or ceiling, so a vertical direction
 * leaves them looking the way they already were.
 */
export function levelFacing(wanted: Direction, current: Direction): Direction {
  return wanted === '+y' || wanted === '-y' ? current : wanted
}

/** Turns one layer by 90°, carrying its rooms and everyone in them. */
export function rotateLayer(state: VaultState, axis: Axis, layer: number, clockwise: boolean): VaultState {
  const inLayer = (cell: Coordinate) => cell[AXIS_INDEX[axis]] === layer
  const carry = (cell: Coordinate) => (inLayer(cell) ? rotateCoordinate(cell, axis, clockwise) : cell)
  const turnTo = (cell: Coordinate, facing: Direction) =>
    inLayer(cell) ? levelFacing(rotateDirection(facing, axis, clockwise), facing) : facing

  const rooms: Record<string, Room> = {}
  for (const [key, room] of Object.entries(state.rooms)) {
    const cell = keyToCoord(key)
    if (!inLayer(cell)) {
      rooms[key] = room
      continue
    }
    const faces = Object.fromEntries(
      Object.entries(room.faces).map(([face, type]) => [rotateDirection(face as Direction, axis, clockwise), type]),
    ) as Record<Direction, FaceType>
    rooms[coordToKey(carry(cell))] = { ...room, faces }
  }

  return {
    ...state,
    rooms,
    player_position: carry(state.player_position),
    player_facing: turnTo(state.player_position, state.player_facing),
    guards: state.guards.map((guard) => ({
      ...guard,
      position: carry(guard.position),
      facing: turnTo(guard.position, guard.facing),
    })),
  }
}

// --- connectivity --------------------------------------------------------------

/**
 * Cells directly reachable from `cell` right now. Both sides have to be
 * doors, and the vault's outer shell is always sealed (GDD sec 5). Always
 * worked out fresh, because any turn can change it.
 *
 * The order follows the room's faces, which decides ties in pathfinding, so
 * it has to match the Python engine for guards to walk the same way.
 */
export function connections(state: VaultState, cell: Coordinate): Coordinate[] {
  const reachable: Coordinate[] = []
  for (const [face, type] of Object.entries(state.rooms[coordToKey(cell)].faces) as [Direction, FaceType][]) {
    if (type !== 'door') continue
    const next = neighbor(cell, face)
    // Off the grid there is no room, so the shell seals itself.
    if (state.rooms[coordToKey(next)]?.faces[OPPOSITE[face]] === 'door') reachable.push(next)
  }
  return reachable
}

export const isConnected = (state: VaultState, from: Coordinate, to: Coordinate) =>
  connections(state, from).some((cell) => sameCell(cell, to))

/** Sorts cells by x, then y, then z. */
export const compareCells = (a: Coordinate, b: Coordinate) => a[0] - b[0] || a[1] - b[1] || a[2] - b[2]

/** Every pair of rooms joined by an open doorway, each pair once. */
export function openDoorways(state: VaultState): [Coordinate, Coordinate][] {
  return Object.keys(state.rooms).flatMap((key) => {
    const cell = keyToCoord(key)
    return connections(state, cell)
      .filter((next) => compareCells(cell, next) < 0)
      .map((next): [Coordinate, Coordinate] => [cell, next])
  })
}
