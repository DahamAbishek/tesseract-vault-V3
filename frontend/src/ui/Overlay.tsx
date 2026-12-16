import { LEVELS } from '../engine/game'
import { useVaultStore } from '../state/useVaultStore'

/** The message once a game is won or lost. */
export function Overlay() {
  const { vault, busy, level, restart, startLevel } = useVaultStore()

  if (vault.status === 'in_progress') return null

  const won = vault.status === 'won'
  const following = LEVELS[LEVELS.findIndex((l) => l.level_id === level.level_id) + 1]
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
