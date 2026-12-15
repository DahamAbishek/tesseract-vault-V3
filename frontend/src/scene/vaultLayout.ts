/**
 * Shared layout constants, palette, and pure presentation helpers for the
 * Vault scene.
 *
 * Everything here converts backend data into WHERE and HOW to draw it.
 * Nothing decides game outcomes: no connectivity, no rotation, no AI.
 */
import { Euler } from 'three'
import type { Vector3Tuple } from 'three'
import type { Axis, Coordinate, DetectionState, Direction } from '../state/types'

// ---------------------------------------------------------------------------
// Grid layout
// ---------------------------------------------------------------------------

/** Edge length of one room-cell, in world units. */
export const ROOM_SIZE = 1
/** Empty space between neighboring cells, wide enough to see into the rooms and at the passages between them. */
export const ROOM_GAP = 0.34
/** Center-to-center distance between neighboring cells. */
export const ROOM_PITCH = ROOM_SIZE + ROOM_GAP
/** Thickness of a wall or door panel. */
export const PANEL_THICKNESS = 0.04
/** Side length of the square doorway in a door. */
export const DOORWAY = 0.44

/**
 * Grid coordinate -> world-space center of that cell. Centered so that cell
 * [1,1,1] sits at the world origin (which is also the camera's orbit target).
 */
export function coordToWorld([x, y, z]: Coordinate): Vector3Tuple {
  return [(x - 1) * ROOM_PITCH, (y - 1) * ROOM_PITCH, (z - 1) * ROOM_PITCH]
}

// ---------------------------------------------------------------------------
// Directions
// ---------------------------------------------------------------------------

/**
 * Unit vector for each face direction. The same table as
 * backend/app/core/matrix.py `_DIRECTION_VECTOR`, so "+x" here and "+x"
 * there are the same world direction.
 */
export const DIRECTION_VECTOR: Record<Direction, Vector3Tuple> = {
  '+x': [1, 0, 0],
  '-x': [-1, 0, 0],
  '+y': [0, 1, 0],
  '-y': [0, -1, 0],
  '+z': [0, 0, 1],
  '-z': [0, 0, -1],
}

/**
 * Euler rotation that turns a panel lying in the XY plane (normal +z) so its
 * normal points along `dir`.
 */
const FACE_ROTATION: Record<Direction, Vector3Tuple> = {
  '+z': [0, 0, 0],
  '-z': [0, Math.PI, 0],
  '+x': [0, Math.PI / 2, 0],
  '-x': [0, -Math.PI / 2, 0],
  '+y': [-Math.PI / 2, 0, 0],
  '-y': [Math.PI / 2, 0, 0],
}

/**
 * Local position and rotation for the panel on face `dir` of a room
 * centered at the origin. The panel sits flush inside the cell's bounds.
 */
export function faceTransform(dir: Direction): { position: Vector3Tuple; rotation: Euler } {
  const offset = ROOM_SIZE / 2 - PANEL_THICKNESS / 2
  const [dx, dy, dz] = DIRECTION_VECTOR[dir]
  return {
    position: [dx * offset, dy * offset, dz * offset],
    rotation: new Euler(...FACE_ROTATION[dir]),
  }
}

/** Distance from a room's center to the inner surface of its floor panel. */
export const FLOOR_OFFSET = ROOM_SIZE / 2 - PANEL_THICKNESS

// ---------------------------------------------------------------------------
// Palette (GDD sec 3: the vault itself stays desaturated, so people, gold and
// guard state stand out against it)
// ---------------------------------------------------------------------------

export const PALETTE = {
  /** Wall panels: cool slate, so the warm floors stand out from them. */
  wall: '#4a5263',
  /** Floor tiles, from the bottom of the vault to the top. */
  floorLow: '#8a6f52',
  floorHigh: '#d8c6a3',
  /** Door frames: pale, so doors read against walls. */
  doorFrame: '#f2e4c4',
  /** The key, and the padlocks it opens. */
  key: '#c58bff',
  /** Padlocks in a level that has no key. */
  padlock: '#c9cdd6',
  /** Closes a doorway that leads nowhere. */
  shutter: '#2a2422',
  /** An open passage between two rooms. */
  passage: '#e8cf9a',
  /** A passage the player can step through right now. */
  usable: '#4fdc86',
  /** Dashed rotation-preview outline, exit frame and the ring around the player. */
  highlight: '#eef1f5',
} as const

/**
 * Reserved state accents (GDD sec 3 / sec 7). Suspicious is orange rather
 * than amber to stay clear of the gold's yellow.
 */
export const STATE_COLOR: Record<DetectionState, string> = {
  unaware: '#7f9cc4',
  suspicious: '#ff8a1f',
  alerted: '#ff3b30',
}

const AXIS_INDEX: Record<Axis, number> = { x: 0, y: 1, z: 2 }

/** Whether a cell belongs to a layer, for drawing it. Where it ends up after a turn is the backend's job. */
export function isInLayer(cell: Coordinate, axis: Axis, index: number): boolean {
  return cell[AXIS_INDEX[axis]] === index
}

/** The 9 cells making up one layer. */
export function layerCells(axis: Axis, index: number): Coordinate[] {
  const cells: Coordinate[] = []
  for (let x = 0; x < 3; x++)
    for (let y = 0; y < 3; y++)
      for (let z = 0; z < 3; z++) {
        const cell: Coordinate = [x, y, z]
        if (isInLayer(cell, axis, index)) cells.push(cell)
      }
  return cells
}

/** Turn around the vertical axis (radians) that points a figure, which faces +z by default, toward `facing`. */
export function yawOf(facing: Direction): number {
  const [x, , z] = DIRECTION_VECTOR[facing]
  return Math.atan2(x, z)
}

/** The direction from a cell to the one next to it. */
export function directionBetween(from: Coordinate, to: Coordinate): Direction {
  const step = to.map((n, i) => n - from[i])
  const match = Object.entries(DIRECTION_VECTOR).find(([, vector]) => vector.every((n, i) => n === step[i]))
  return match![0] as Direction
}
