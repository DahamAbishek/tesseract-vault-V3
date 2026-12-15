/**
 * Shared layout constants, palette, and pure presentation helpers for the
 * Vault scene.
 *
 * Everything here converts backend data into WHERE and HOW to draw it.
 * Nothing decides game outcomes: no connectivity, no rotation, no AI.
 */
import { Euler, Quaternion, Vector3 } from 'three'
import type { Vector3Tuple } from 'three'
import type { Axis, Coordinate, DetectionState, Direction, RoomType } from '../state/types'

// ---------------------------------------------------------------------------
// Grid layout
// ---------------------------------------------------------------------------

/** Edge length of one room-cell, in world units. */
export const ROOM_SIZE = 1
/** Empty space between neighboring cells, so room boundaries read clearly. */
export const ROOM_GAP = 0.12
/** Center-to-center distance between neighboring cells. */
export const ROOM_PITCH = ROOM_SIZE + ROOM_GAP
/** Thickness of a wall or door panel. */
export const PANEL_THICKNESS = 0.04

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

const WORLD_UP = new Vector3(0, 1, 0)

/**
 * Orientation for an occupant (player or guard) standing on `anchor` face.
 * The occupant's local +y ("up") points away from that face. Inside the
 * rotated frame, the floor is always at local y = -FLOOR_OFFSET.
 */
export function anchorQuaternion(anchor: Direction): Quaternion {
  const [x, y, z] = DIRECTION_VECTOR[anchor]
  const up = new Vector3(-x, -y, -z)
  return new Quaternion().setFromUnitVectors(WORLD_UP, up)
}

/** Distance from a room's center to the inner surface of its floor panel. */
export const FLOOR_OFFSET = ROOM_SIZE / 2 - PANEL_THICKNESS

// ---------------------------------------------------------------------------
// Palette (GDD sec 3: the vault itself stays desaturated, so people, gold and
// guard state stand out against it)
// ---------------------------------------------------------------------------

export const PALETTE = {
  /** Wall panels: cool stone gray. */
  wall: '#5d6168',
  /** Door frames: lighter brushed-metal gray, so doors read against walls. */
  doorFrame: '#a3a7ad',
  /** Dashed rotation-preview outline, exit frame and the ring around the player. */
  highlight: '#eef1f5',
} as const

/** Warm per-room practical light, lightly tinted by room type (still desaturated). */
export const ROOM_LIGHT: Record<RoomType, { color: string; intensity: number }> = {
  empty: { color: '#ffcf9a', intensity: 1.6 },
  player_start: { color: '#ffd8ac', intensity: 1.8 },
  objective: { color: '#ffe0a0', intensity: 2.6 },
  guard_post: { color: '#ffc58a', intensity: 1.6 },
  locked: { color: '#c9b9a6', intensity: 0.9 },
  sensor: { color: '#ffcf9a', intensity: 1.2 },
}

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

/**
 * Angle above the horizon (radians) that someone standing on `anchor` has to
 * look to see along `facing`: 0 for level, a quarter turn for straight up.
 */
export function lookAngle(anchor: Direction, facing: Direction): number {
  const up = DIRECTION_VECTOR[anchor].map((n) => -n)
  const dot = DIRECTION_VECTOR[facing].reduce((sum, n, i) => sum + n * up[i], 0)
  return (dot * Math.PI) / 2
}
