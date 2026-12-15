/**
 * Thin HTTP client for the backend (backend/app/main.py). It sends intents
 * and returns whatever the server answers; no game rules live here.
 */
import type { GameResponse, LevelSummary, Move } from '../state/types'

const BASE_URL: string = import.meta.env.VITE_API_URL ?? 'http://127.0.0.1:8000'
const TIMEOUT_MS = 8000

/** The server answered, but refused the request (400, 404, 409...). */
export class ApiError extends Error {
  readonly status: number

  constructor(status: number, message: string) {
    super(message)
    this.status = status
  }
}

/** Throws ApiError if the server refuses, or a network error if it can't be reached. */
async function request<T>(path: string, body?: unknown): Promise<T> {
  const response = await fetch(`${BASE_URL}${path}`, {
    method: body === undefined ? 'GET' : 'POST',
    headers: body === undefined ? undefined : { 'Content-Type': 'application/json' },
    body: body === undefined ? undefined : JSON.stringify(body),
    signal: AbortSignal.timeout(TIMEOUT_MS),
  })
  if (!response.ok) {
    const detail = await response.json().then((d) => d.detail, () => null)
    throw new ApiError(response.status, typeof detail === 'string' ? detail : response.statusText)
  }
  return response.json() as Promise<T>
}

export const listLevels = () => request<LevelSummary[]>('/levels')
export const createGame = (levelId: string) => request<GameResponse>('/games', { level_id: levelId })
export const fetchGame = (gameId: string) => request<GameResponse>(`/games/${gameId}`)
export const sendMove = (gameId: string, move: Move) =>
  request<GameResponse>(`/games/${gameId}/moves`, move)
