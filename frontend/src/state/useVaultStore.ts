/**
 * Zustand store: the current game, plus UI state.
 *
 * The engine (src/engine) is the single authority on the rules. Every action
 * here hands it a move and then replaces the whole VaultState with its
 * answer. Nothing in this file works out an outcome itself.
 */
import { create } from 'zustand'
import { prefersReducedMotion } from '../motion'
import { coordToKey } from '../engine/types'
import { LEVELS, playMove, startGame } from '../engine/game'
import { InvalidMoveError } from '../engine/turn'
import type { Axis, Coordinate, Direction, GameView, LevelSummary, Move, RotateMove, VaultState } from '../engine/types'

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

interface VaultStore {
  /** A turn is still playing. Further moves are ignored until it finishes. */
  busy: boolean

  level: LevelSummary
  /** Fewest turns each level has been won in, by level id. Kept in this browser. */
  best: Record<string, number>
  /** The state on screen. During a turn's animation it lags behind the engine's. */
  vault: VaultState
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

/** The store fields that come straight from the engine. */
function fromView(game: GameView) {
  return {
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

/** The store fields for the start of a level. */
function freshGame(level: LevelSummary) {
  return { ...fromView(startGame(level.level_id)), level, selectedLayer: null, log: addToLog([], [START_NOTE]) }
}

export const useVaultStore = create<VaultStore>()((set, get) => {
  let onTweenDone = () => {}
  /** The turn being played, so a restart can wait for it. */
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
  async function animateTurn(before: VaultState, move: Move, game: GameView) {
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

  /** Start a level once whatever is running has finished. */
  async function startNext(level: LevelSummary) {
    await running
    set(freshGame(level))
  }

  async function playOut(move: Move, summary: string) {
    const { vault } = get()
    if (vault.status !== 'in_progress') return
    set({ busy: true })
    try {
      const game = playMove(vault, move)
      await animateTurn(vault, move, game)
      // events[0] describes the player's own action in grid coordinates;
      // `summary` says the same thing in the HUD's terms.
      set({ ...fromView(game), log: addToLog(get().log, [summary, ...game.events.slice(1)]) })
      recordWin(game)
    } catch (error) {
      // The HUD only offers possible moves, so this is just a safety net.
      if (!(error instanceof InvalidMoveError)) throw error
      set({ log: addToLog(get().log, [error.message]) })
    } finally {
      set({ busy: false })
    }
  }

  function recordWin({ state }: GameView) {
    const { best, level } = get()
    const { level_id } = level
    if (state.status !== 'won' || best[level_id] <= state.turn_count) return
    const improved = { ...best, [level_id]: state.turn_count }
    saveBest(improved)
    set({ best: improved })
  }

  return {
    ...freshGame(LEVELS[0]),
    busy: false,
    best: loadBest(),
    pickerOpen: false,
    setPickerOpen: (pickerOpen) => set({ pickerOpen }),
    finishTween: (tween) => {
      // Ignore a late call for a beat that has already been replaced.
      if (get().tween === tween) onTweenDone()
    },
    floorOnly: false,
    toggleFloorOnly: () => set({ floorOnly: !get().floorOnly }),

    selectLayer: (selectedLayer) => set({ selectedLayer }),

    restart: () => startNext(get().level),

    startLevel: (level) => {
      set({ pickerOpen: false })
      return startNext(level)
    },

    play: (move, summary) => {
      if (!get().busy) running = playOut(move, summary)
      return running
    },
  }
})
