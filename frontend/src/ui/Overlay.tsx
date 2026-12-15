import { useVaultStore } from '../state/useVaultStore'

/** Centered message for the moments when there's no turn to play. */
export function Overlay() {
  const { connection, vault, busy, level, levels, connect, restart, startLevel } = useVaultStore()

  if (connection === 'offline') {
    return (
      <div className="overlay" role="alertdialog" aria-labelledby="overlay-title">
        <h2 id="overlay-title">Can’t reach the game server</h2>
        <p>Start it from the <code>backend</code> folder, then try again:</p>
        <pre>.\.venv\Scripts\python.exe -m uvicorn app.main:app</pre>
        <button type="button" className="primary" disabled={busy} onClick={() => void connect()}>
          {busy ? 'Connecting…' : 'Try again'}
        </button>
      </div>
    )
  }
  if (!vault) return <div className="overlay" role="status">Connecting…</div>
  if (vault.status === 'in_progress') return null

  const won = vault.status === 'won'
  const following = levels[levels.findIndex((l) => l.level_id === level?.level_id) + 1]
  return (
    <div className={won ? 'overlay after-scene' : 'overlay after-scene below-scene'} role="alertdialog" aria-labelledby="overlay-title">
      <h2 id="overlay-title">{won ? 'You escaped' : 'You were caught'}</h2>
      <p>{won ? `You got out with the gold in ${vault.turn_count} turns.` : 'A guard has got hold of you.'}</p>
      <div className="overlay-buttons">
        <button type="button" className="primary" disabled={busy} onClick={() => void restart()}>
          {won ? 'Play again' : 'Try again'}
        </button>
        {won && following && (
          <button type="button" className="primary" disabled={busy} onClick={() => void startLevel(following)}>
            Next level
          </button>
        )}
      </div>
    </div>
  )
}
