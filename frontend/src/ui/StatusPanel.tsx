import { useVaultStore } from '../state/useVaultStore'
import { ControlButton } from './ControlButton'

export function StatusPanel() {
  const { vault, level, busy, restart } = useVaultStore()
  if (!vault) return null

  return (
    <section className="panel status-panel" aria-label="Game status">
      <h1>{level?.name}</h1>
      {vault.status === 'in_progress' && (
        <p className="goal">
          {vault.has_objective ? 'You have the item. Get back to the exit.' : 'Find the item, then get back to the exit.'}
        </p>
      )}
      <div className="status-row">
        <span>Turn {vault.turn_count}</span>
        <ControlButton label="Restart level" onPress={busy ? null : () => void restart()}>
          Restart
        </ControlButton>
      </div>
    </section>
  )
}
