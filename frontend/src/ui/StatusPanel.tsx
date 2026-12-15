import type { VaultState } from '../state/types'
import { useVaultStore } from '../state/useVaultStore'
import { ControlButton } from './ControlButton'

function goal(vault: VaultState): string {
  if (vault.has_objective) return 'You have the gold. Get back to the exit.'
  if (vault.has_key) return 'You have the key. Now get the gold from the locked room.'
  if (Object.values(vault.rooms).some((room) => room.has_key)) return 'The gold is locked away. Find the key first.'
  return 'Find the gold, then get back to the exit.'
}

export function StatusPanel() {
  const { vault, level, restart, setPickerOpen, floorOnly, toggleFloorOnly } = useVaultStore()
  if (!vault) return null
  const spotted = vault.guards.some((guard) => guard.detection === 'suspicious')

  return (
    <section className="panel status-panel" aria-label="Game status">
      <h1>{level?.name}</h1>
      {vault.status === 'in_progress' && (
        <p className="goal">
          {goal(vault)}
        </p>
      )}
      {vault.status === 'in_progress' && (
        <p className="cover" data-spotted={spotted} role="status">
          {spotted ? '▲ A guard sees you! Get out of sight now.' : '● Hidden: no guard sees you.'}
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
      <div className="status-row">
        <span>Floor {vault.player_position[1] + 1} of 3</span>
        <ControlButton label="Show only my floor" hotkey="V" pressed={floorOnly} onPress={toggleFloorOnly}>
          My floor only
        </ControlButton>
      </div>
    </section>
  )
}
