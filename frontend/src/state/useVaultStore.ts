/**
 * Zustand store: the client's copy of the current game, plus UI state.
 *
 * The backend is the single authority on game state (GDD sec 6). Every
 * action here sends a move and then replaces the whole VaultState with the
 * server's answer. Nothing in this file works out an outcome itself.
 */
import { create } from 'zustand'
import { ApiError, createGame, fetchGame, listLevels, sendMove } from '../api/vaultApi'
import type { Axis, Direction, GameResponse, LevelSummary, Move, VaultState } from './types'

/** One of the 9 turnable layers (GDD sec 4). */
export interface Layer {
  axis: Axis
  index: number
}

export interface LogEntry {
  id: number
  text: string
}

/** loading: first connection. ready: in a game. offline: server unreachable. */
export type Connection = 'loading' | 'ready' | 'offline'

interface VaultStore {
  connection: Connection
  /** A request is in flight. Further input is ignored until it settles. */
  busy: boolean

  gameId: string | null
  level: LevelSummary | null
  vault: VaultState | null
  legalSteps: Direction[]
  canInteract: boolean
  /** Newest first. */
  log: LogEntry[]

  /** Layer outlined as "about to rotate" (GDD sec 3). */
  selectedLayer: Layer | null
  selectLayer: (layer: Layer | null) => void

  /** Rejoin the current game if there is one, otherwise start the first level. */
  connect: () => Promise<void>
  restart: () => Promise<void>
  /** Play one turn. `summary` is the log line for the player's own action. */
  play: (move: Move, summary: string) => Promise<void>
}

const LOG_LIMIT = 30
const START_NOTE = 'You slipped into the vault.'
const GONE_NOTE = 'The server restarted and lost that game, so this is a new one.'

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
    legalSteps: game.legal_steps,
    canInteract: game.can_interact,
  }
}

const isGone = (error: unknown) => error instanceof ApiError && error.status === 404

export const useVaultStore = create<VaultStore>()((set, get) => {
  /** Run one request at a time, and turn failures into something the HUD can show. */
  async function exclusive(work: () => Promise<void>) {
    if (get().busy) return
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

  async function startFresh(note: string) {
    const level = get().level ?? (await listLevels())[0]
    const game = await createGame(level.level_id)
    set({ ...fromResponse(game), level, selectedLayer: null, log: addToLog([], [note]) })
  }

  return {
    connection: 'loading',
    busy: false,
    gameId: null,
    level: null,
    vault: null,
    legalSteps: [],
    canInteract: false,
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

    restart: () => exclusive(() => startFresh(START_NOTE)),

    play: (move, summary) =>
      exclusive(async () => {
        const { gameId, vault } = get()
        if (gameId === null || vault?.status !== 'in_progress') return
        try {
          const game = await sendMove(gameId, move)
          // events[0] describes the player's own action in grid coordinates;
          // `summary` says the same thing in the HUD's terms.
          set({ ...fromResponse(game), log: addToLog(get().log, [summary, ...game.events.slice(1)]) })
        } catch (error) {
          if (!isGone(error)) throw error
          await startFresh(GONE_NOTE)
        }
      }),
  }
})
