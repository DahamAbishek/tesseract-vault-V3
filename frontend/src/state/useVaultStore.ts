/**
 * Zustand store mirroring backend VaultState (GDD section 10).
 *
 * The types below are a 1:1 TypeScript mirror of backend/app/core/models.py.
 * The backend is the single authority on game state: this store only HOLDS
 * whatever state it is given (currently a hardcoded sample, later the
 * server's responses). Nothing here decides whether a door is open, where a
 * room moves, or what a guard does next.
 */
import { create } from 'zustand'

// ---------------------------------------------------------------------------
// Backend contract (mirror of models.py -- if they ever disagree, models.py wins)
// ---------------------------------------------------------------------------

/** Grid position [x, y, z], each axis 0 | 1 | 2. Python: tuple[int, int, int]. */
export type Coordinate = [number, number, number]

/** One of a room-cell's 6 axis-aligned faces. Python: Direction enum values. */
export type Direction = '+x' | '-x' | '+y' | '-y' | '+z' | '-z'

/**
 * Python: FaceType. There is deliberately no "boundary" member: the vault's
 * outer shell is sealed positionally by the backend (GDD sec 5), not stored.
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
  /** All 6 keys are required (enforced by the backend validator). */
  faces: Record<Direction, FaceType>
  locked: boolean
}

export interface Guard {
  guard_id: string
  position: Coordinate
  anchor_face: Direction
}

export interface VaultState {
  /** Keyed "x,y,z" (e.g. "1,1,1"); all 27 keys present. */
  rooms: Record<string, Room>
  player_position: Coordinate
  player_anchor_face: Direction
  guards: Guard[]
  turn_count: number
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

// ---------------------------------------------------------------------------
// Frontend-only preview data
// ---------------------------------------------------------------------------

/**
 * Guard detection state (GDD sec 7). PREVIEW ONLY: the backend Guard model
 * has no state machine yet (it lands alongside pathfinding.py). Kept in a
 * separate map keyed by guard_id rather than bolted onto Guard, so the Guard
 * type stays an exact mirror of the backend. Replace once the server owns it.
 */
export type DetectionState = 'unaware' | 'suspicious' | 'alerted'

// ---------------------------------------------------------------------------
// Sample state for local preview (no live backend connection yet)
// ---------------------------------------------------------------------------

const ALL_DIRECTIONS: Direction[] = ['+x', '-x', '+y', '-y', '+z', '-z']

/** Authoring helper: every face is a wall unless listed in `doors`. */
function room(roomType: RoomType, doors: Direction[] = [], locked = false): Room {
  const faces = Object.fromEntries(
    ALL_DIRECTIONS.map((d) => [d, doors.includes(d) ? 'door' : 'wall']),
  ) as Record<Direction, FaceType>
  return { room_type: roomType, faces, locked }
}

/**
 * Hand-authored sample Vault. Outward-facing sides are walls throughout
 * (the backend would seal them regardless). Door layout is illustrative,
 * not a solvable level.
 */
export const SAMPLE_VAULT_STATE: VaultState = {
  rooms: {
    // --- y = 0 (bottom layer) ---
    '0,0,0': room('player_start', ['+x', '+z']),
    '1,0,0': room('empty', ['-x', '+x', '+y']),
    '2,0,0': room('empty', ['-x', '+z']),
    '0,0,1': room('empty', ['-z', '+x']),
    '1,0,1': room('guard_post', ['-x', '+x', '+z']),
    '2,0,1': room('empty', ['-x', '-z', '+y']),
    '0,0,2': room('empty', ['+x']),
    '1,0,2': room('empty', ['-x', '-z', '+x']),
    '2,0,2': room('locked', ['-x'], true),
    // --- y = 1 (middle layer) ---
    '0,1,0': room('empty', ['+y', '+z']),
    '1,1,0': room('empty', ['-y', '+z', '+x']),
    '2,1,0': room('empty', ['-x', '+y']),
    '0,1,1': room('empty', ['-z', '+x']),
    '1,1,1': room('empty', ['-x', '+x', '-z', '+z', '+y']),
    '2,1,1': room('guard_post', ['-x', '-y', '+z']),
    '0,1,2': room('empty', ['+x', '+y']),
    '1,1,2': room('empty', ['-x', '-z']),
    '2,1,2': room('empty', ['-z', '+y']),
    // --- y = 2 (top layer) ---
    '0,2,0': room('empty', ['-y', '+x']),
    '1,2,0': room('empty', ['-x', '+z']),
    '2,2,0': room('empty', ['-y', '+z']),
    '0,2,1': room('empty', ['+z', '+x']),
    '1,2,1': room('guard_post', ['-x', '-y', '-z', '+x']),
    '2,2,1': room('empty', ['-x', '-z', '+z']),
    '0,2,2': room('objective', ['-z', '-y']),
    '1,2,2': room('empty', ['+x']),
    '2,2,2': room('empty', ['-x', '-z', '-y']),
  },
  player_position: [0, 0, 0],
  player_anchor_face: '-y',
  guards: [
    { guard_id: 'guard-a', position: [1, 0, 1], anchor_face: '-y' },
    { guard_id: 'guard-b', position: [2, 1, 1], anchor_face: '-y' },
    { guard_id: 'guard-c', position: [1, 2, 1], anchor_face: '-y' },
  ],
  turn_count: 0,
}

/** One guard per detection state, so all three visual treatments are on screen. */
export const SAMPLE_GUARD_STATES: Record<string, DetectionState> = {
  'guard-a': 'unaware',
  'guard-b': 'suspicious',
  'guard-c': 'alerted',
}

/**
 * Sample "about to rotate" highlight: the 9 cells of the x = 2 layer,
 * written out as plain data. Which cells a real rotation affects will come
 * from the UI's rotation-preview state, not from a computation here.
 */
export const SAMPLE_HIGHLIGHTED_CELLS: Coordinate[] = [
  [2, 0, 0], [2, 0, 1], [2, 0, 2],
  [2, 1, 0], [2, 1, 1], [2, 1, 2],
  [2, 2, 0], [2, 2, 1], [2, 2, 2],
]

// ---------------------------------------------------------------------------
// Store
// ---------------------------------------------------------------------------

interface VaultStore {
  vault: VaultState
  guardStates: Record<string, DetectionState>
  highlightedCells: Coordinate[]
  /** Replace the whole state wholesale -- e.g. with a server response. */
  setVault: (vault: VaultState) => void
  setGuardStates: (states: Record<string, DetectionState>) => void
  setHighlightedCells: (cells: Coordinate[]) => void
}

export const useVaultStore = create<VaultStore>()((set) => ({
  vault: SAMPLE_VAULT_STATE,
  guardStates: SAMPLE_GUARD_STATES,
  highlightedCells: SAMPLE_HIGHLIGHTED_CELLS,
  setVault: (vault) => set({ vault }),
  setGuardStates: (guardStates) => set({ guardStates }),
  setHighlightedCells: (highlightedCells) => set({ highlightedCells }),
}))
