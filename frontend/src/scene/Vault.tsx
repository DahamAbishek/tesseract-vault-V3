import { useVaultStore, keyToCoord } from '../state/useVaultStore'
import { GuardMarker } from './GuardMarker'
import { PlayerMarker } from './PlayerMarker'
import { RoomCell } from './RoomCell'
import { RotationHighlight } from './RotationHighlight'
import { coordToWorld } from './vaultLayout'

/**
 * Top-level Vault scene: renders whatever VaultState the store holds.
 *
 * Pure presentation. It lays out all 27 room-cells by coordinate (cell
 * [1,1,1] at the world origin), draws the player and guards where the state
 * puts them, and outlines any cells flagged for a pending rotation. Game
 * logic (rotation, connectivity, guard AI) lives in the backend.
 */
export function Vault() {
  const vault = useVaultStore((s) => s.vault)
  const guardStates = useVaultStore((s) => s.guardStates)
  const highlightedCells = useVaultStore((s) => s.highlightedCells)

  return (
    <group>
      {/* Very dim sky/ground fill so the outer shell isn't pitch black from
          outside. The per-room practical lights stay the dominant source. */}
      <hemisphereLight args={['#8a93a3', '#1a1c20', 0.25]} />

      {Object.entries(vault.rooms).map(([key, room]) => (
        <RoomCell key={key} room={room} position={coordToWorld(keyToCoord(key))} />
      ))}

      <PlayerMarker position={vault.player_position} anchorFace={vault.player_anchor_face} />

      {vault.guards.map((guard) => (
        <GuardMarker key={guard.guard_id} guard={guard} state={guardStates[guard.guard_id]} />
      ))}

      <RotationHighlight cells={highlightedCells} />
    </group>
  )
}
