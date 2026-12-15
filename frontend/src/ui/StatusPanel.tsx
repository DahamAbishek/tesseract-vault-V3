import { useVaultStore } from '../state/useVaultStore'
import { ControlButton } from './ControlButton'

export function StatusPanel() {
  const { vault, level, restart, setPickerOpen } = useVaultStore()
  if (!vault) return null

  return (
    <section className="panel status-panel" aria-label="Game status">
      <h1>{level?.name}</h1>
      {vault.status === 'in_progress' && (
        <p className="goal">
          {vault.has_objective ? 'You have the gold. Get back to the exit.' : 'Find the gold, then get back to the exit.'}
        </p>
      )}
      <div className="status-row">
        <span>Turn {vault.turn_count}</span>
        <ControlButton label="Choose a level" onPress={() => setPickerOpen(true)}>
          Levels
        </ControlButton>
        <ControlButton label="Restart level" onPress={() => void restart()}>
          Restart
        </ControlButton>
      </div>
    </section>
  )
}
