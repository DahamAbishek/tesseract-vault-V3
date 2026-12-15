/**
 * Zustand store: the client's copy of the current game, plus UI state.
 *
 * The backend is the single authority on game state (GDD sec 6). Every
 * action here sends a move and then replaces the whole VaultState with the
 * server's answer. Nothing in this file works out an outcome itself.
 */
import { create } from 'zustand'
import { prefersReducedMotion } from '../motion'
import { coordToKey } from './types'
import { ApiError, createGame, fetchGame, listLevels, sendMove } from '../api/vaultApi'
import type { Axis, Coordinate, Direction, GameResponse, LevelSummary, Move, RotateMove, VaultState } from './types'

/** One of the 9 turnable layers (GDD sec 4). */
export interface Layer {
  axis: Axis
  index: number
}

/**
 * One beat of a turn being played back. While it runs, `vault` still holds
 * the state it starts from; `target` is the state it ends on.
 */
export type Tween =
  | { kind: 'rotate'; move: RotateMove; target: VaultState }
  | { kind: 'step'; target: VaultState }
  | { kind: 'grab'; target: VaultState }
  | { kind: 'guards'; target: VaultState }
  | { kind: 'caught'; target: VaultState }

export interface LogEntry {
  id: number
  text: string
}

/** loading: first connection. ready: in a game. offline: server unreachable. */
export type Connection = 'loading' | 'ready' | 'offline'

interface VaultStore {
  connection: Connection
  /** A request is in flight or a turn is still playing. Further moves are ignored until it settles. */
  busy: boolean

  gameId: string | null
  levels: LevelSummary[]
  level: LevelSummary | null
  /** Fewest turns each level has been won in, by level id. Kept in this browser. */
  best: Record<string, number>
  /** The state on screen. During a turn's animation it lags behind the server's. */
  vault: VaultState | null
  tween: Tween | null
  /** Called by the scene once `tween` has been drawn to the end. */
  finishTween: (tween: Tween) => void
  legalSteps: Direction[]
  canInteract: boolean
  /** Pairs of rooms joined by an open doorway. */
  openDoorways: [Coordinate, Coordinate][]
  /** Cells each guard can see, by guard_id. */
  guardSight: Record<string, Coordinate[]>
  /** Newest first. */
  log: LogEntry[]

  /** Layer outlined as "about to rotate" (GDD sec 3). */
  selectedLayer: Layer | null
  selectLayer: (layer: Layer | null) => void

  /** Fade out every floor but the player's. */
  floorOnly: boolean
  toggleFloorOnly: () => void

  /** Rejoin the current game if there is one, otherwise start the first level. */
  connect: () => Promise<void>
  restart: () => Promise<void>
  startLevel: (level: LevelSummary) => Promise<void>

  /** The level picker is open. The game ignores input behind it. */
  pickerOpen: boolean
  setPickerOpen: (open: boolean) => void

  /** Play one turn. `summary` is the log line for the player's own action. */
  play: (move: Move, summary: string) => Promise<void>
}

const LOG_LIMIT = 30
/** Finish a tween anyway if the scene doesn't, e.g. in a background tab that draws no frames. */
const TWEEN_TIMEOUT_MS = 2000
const START_NOTE = 'You slipped into the vault.'
const GONE_NOTE = 'The server restarted and lost that game, so this is a new one.'

const BEST_KEY = 'tesseract-vault:best'

/** Saved progress is a nicety: if storage is blocked or corrupt, play on without it. */
function loadBest(): Record<string, number> {
  try {
    return JSON.parse(localStorage.getItem(BEST_KEY) ?? '{}') as Record<string, number>
  } catch {
    return {}
  }
}

function saveBest(best: Record<string, number>) {
  try {
    localStorage.setItem(BEST_KEY, JSON.stringify(best))
  } catch {
    // Nothing to do: the score still shows until the page closes.
  }
}

let nextLogId = 0

function addToLog(log: LogEntry[], texts: string[]): LogEntry[] {
  const fresh = texts.map((text) => ({ id: nextLogId++, text }))
  return [...fresh.reverse(), ...log].slice(0, LOG_LIMIT)
}

/** The store fields that come straight from a server response. */
function fromResponse(game: GameResponse) {
  return {
    connection: 'ready' as const,
    gameId: game.game_id,
    vault: game.state,
    tween: null,
    legalSteps: game.legal_steps,
    canInteract: game.can_interact,
    openDoorways: game.open_doorways,
    guardSight: game.guard_sight,
  }
}

/** Whether any guard walked or turned between two states. */
function guardsMoved(before: VaultState, after: VaultState): boolean {
  return after.guards.some((guard, i) => {
    const old = before.guards[i]
    return guard.facing !== old.facing || coordToKey(guard.position) !== coordToKey(old.position)
  })
}

const isGone = (error: unknown) => error instanceof ApiError && error.status === 404

export const useVaultStore = create<VaultStore>()((set, get) => {
  let onTweenDone = () => {}
  /** The work in progress, so a restart can wait its turn. */
  let running: Promise<void> = Promise.resolve()

  /** Show `from` and play one beat on top of it. Resolves when it has finished. */
  function playTween(from: VaultState, tween: Tween): Promise<void> {
    return new Promise((resolve) => {
      onTweenDone = resolve
      set({ vault: from, tween })
      setTimeout(() => get().finishTween(tween), TWEEN_TIMEOUT_MS)
    })
  }

  /** Play a turn back in beats: the player's action, the guards' response, and the arrest if that lost the game. */
  async function animateTurn(before: VaultState, move: Move, game: GameResponse) {
    const middle = game.after_action
    if (!middle || prefersReducedMotion()) return
    if (move.action === 'rotate') await playTween(before, { kind: 'rotate', move, target: middle })
    if (move.action === 'step') await playTween(before, { kind: 'step', target: middle })
    if (move.action === 'interact') await playTween(before, { kind: 'grab', target: middle })
    // Doors and sight belong to the new state, and nothing the guards do moves a door.
    set({ openDoorways: game.open_doorways, guardSight: game.guard_sight })
    if (guardsMoved(middle, game.state)) await playTween(middle, { kind: 'guards', target: game.state })
    if (game.state.status === 'lost') await playTween(game.state, { kind: 'caught', target: game.state })
  }

  /** Run one request at a time, and turn failures into something the HUD can show. */
  function exclusive(work: () => Promise<void>): Promise<void> {
    if (get().busy) return running
    running = run(work)
    return running
  }

  async function run(work: () => Promise<void>) {
    set({ busy: true })
    try {
      await work()
    } catch (error) {
      // A refusal mid-game is just a message. Anything else means there's no
      // working server to play against.
      if (error instanceof ApiError && get().vault) set({ log: addToLog(get().log, [error.message]) })
      else set({ connection: 'offline' })
    } finally {
      set({ busy: false })
    }
  }

  async function startFresh(note: string, wanted = get().level) {
    const levels = get().levels.length > 0 ? get().levels : await listLevels()
    const level = wanted ?? levels[0]
    const game = await createGame(level.level_id)
    set({ ...fromResponse(game), levels, level, selectedLayer: null, log: addToLog([], [note]) })
  }

  /** Start over once whatever is running has finished. */
  async function startNext(level = get().level) {
    await running
    await exclusive(() => startFresh(START_NOTE, level))
  }

  function recordWin({ level_id, state }: GameResponse) {
    const { best } = get()
    if (state.status !== 'won' || best[level_id] <= state.turn_count) return
    const improved = { ...best, [level_id]: state.turn_count }
    saveBest(improved)
    set({ best: improved })
  }

  return {
    connection: 'loading',
    busy: false,
    gameId: null,
    levels: [],
    level: null,
    best: loadBest(),
    pickerOpen: false,
    setPickerOpen: (pickerOpen) => set({ pickerOpen }),
    vault: null,
    tween: null,
    finishTween: (tween) => {
      // Ignore a late call for a beat that has already been replaced.
      if (get().tween === tween) onTweenDone()
    },
    legalSteps: [],
    canInteract: false,
    openDoorways: [],
    guardSight: {},
    floorOnly: false,
    toggleFloorOnly: () => set({ floorOnly: !get().floorOnly }),
    log: [],
    selectedLayer: null,

    selectLayer: (selectedLayer) => set({ selectedLayer }),

    connect: () =>
      exclusive(async () => {
        const { gameId } = get()
        if (gameId === null) return startFresh(START_NOTE)
        // Reconnecting: the last move may or may not have reached the server,
        // so take its word for where the game stands.
        try {
          set(fromResponse(await fetchGame(gameId)))
        } catch (error) {
          if (!isGone(error)) throw error
          await startFresh(GONE_NOTE)
        }
      }),

    restart: () => startNext(),

    startLevel: (level) => {
      set({ pickerOpen: false })
      return startNext(level)
    },

    play: (move, summary) =>
      exclusive(async () => {
        const { gameId, vault } = get()
        if (gameId === null || vault?.status !== 'in_progress') return
        try {
          const game = await sendMove(gameId, move)
          await animateTurn(vault, move, game)
          // events[0] describes the player's own action in grid coordinates;
          // `summary` says the same thing in the HUD's terms.
          set({ ...fromResponse(game), log: addToLog(get().log, [summary, ...game.events.slice(1)]) })
          recordWin(game)
        } catch (error) {
          if (!isGone(error)) throw error
          await startFresh(GONE_NOTE)
        }
      }),
  }
})
