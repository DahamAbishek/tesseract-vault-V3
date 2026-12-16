/**
 * The game's data: a 1:1 mirror of backend/app/core/models.py, down to the
 * field names. The Python is the reference, and tests/parity.test.ts checks
 * that both engines produce exactly the same data.
 */

/** Grid position [x, y, z], each axis 0 | 1 | 2. Python: tuple[int, int, int]. */
export type Coordinate = [number, number, number]

/** One of a room-cell's 6 axis-aligned faces. Python: Direction enum values. */
export type Direction = '+x' | '-x' | '+y' | '-y' | '+z' | '-z'

/**
 * Python: FaceType. There is deliberately no "boundary" member: the vault's
 * outer shell is sealed by position (GDD sec 5), not stored.
 */
export type FaceType = 'wall' | 'door'

/** Python: RoomType enum values. */
export type RoomType =
  | 'empty'
  | 'player_start'
  | 'objective'
  | 'guard_post'
  | 'locked'
  | 'sensor'

export interface Room {
  room_type: RoomType
  /** All 6 keys are required (enforced by the Python models). */
  faces: Record<Direction, FaceType>
  /** Needs the key to enter. */
  locked: boolean
  /** The key is lying in this room. */
  has_key: boolean
}

/** Python: DetectionState. Alerted is the loss condition (GDD sec 7). */
export type DetectionState = 'unaware' | 'suspicious' | 'alerted'

/** Python: GameStatus. */
export type GameStatus = 'in_progress' | 'won' | 'lost'

export interface Guard {
  guard_id: string
  position: Coordinate
  /** Direction the guard is looking (graph-based vision, GDD sec 7). */
  facing: Direction
  /** Waypoints in world positions; fewer than 2 = stationary sentry. */
  patrol_route: Coordinate[]
  route_index: number
  detection: DetectionState
}

export interface VaultState {
  /** Keyed "x,y,z" (e.g. "1,1,1"); all 27 keys present. */
  rooms: Record<string, Room>
  player_position: Coordinate
  /** Which way the player looks. Always horizontal. */
  player_facing: Direction
  guards: Guard[]
  turn_count: number
  /** Entrance/Exit: fixed to the outer shell, never rotates (GDD sec 5). */
  exit_position: Coordinate
  exit_face: Direction
  has_objective: boolean
  /** The player has the key, which opens every locked room. */
  has_key: boolean
  status: GameStatus
}

/** Mirror of models.coord_to_key(). */
export function coordToKey([x, y, z]: Coordinate): string {
  return `${x},${y},${z}`
}

/** Mirror of models.key_to_coord(). */
export function keyToCoord(key: string): Coordinate {
  const [x, y, z] = key.split(',').map(Number)
  return [x, y, z]
}

// --- Moves (models.py) -------------------------------------------------------

/** Python: Axis. */
export type Axis = 'x' | 'y' | 'z'

/**
 * Python: RotateMove. `clockwise` is the engine's right-hand-rule sense
 * about +axis. Seen from the +axis side that looks COUNTER-clockwise:
 * ui/viewOrientation.ts does the translation.
 */
export interface RotateMove {
  action: 'rotate'
  axis: Axis
  layer_index: number
  clockwise: boolean
}

/** Python: Move, tagged by `action`. */
export type Move =
  | { action: 'step'; direction: Direction }
  | RotateMove
  | { action: 'wait' }
  | { action: 'interact' }

// --- What the engine tells the app (game.ts) ----------------------------------

export interface LevelSummary {
  level_id: string
  name: string
}

/** Field names match GameResponse in backend/app/main.py, so the two can be compared directly. */
export interface GameView {
  state: VaultState
  /** What happened this turn, in order. The first entry is the player's own action. */
  events: string[]
  /** The vault after the player's action, before guards responded. Null unless a move was just played. */
  after_action: VaultState | null
  /** Directions with an open, unlocked door right now. */
  legal_steps: Direction[]
  /** There is something to pick up here. */
  can_interact: boolean
  /** Pairs of rooms joined by an open doorway right now, each pair once. */
  open_doorways: [Coordinate, Coordinate][]
  /** Cells each guard can see right now, by guard_id. Includes its own room. */
  guard_sight: Record<string, Coordinate[]>
}
