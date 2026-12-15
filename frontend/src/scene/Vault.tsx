import { useMemo } from 'react'
import { keyToCoord } from '../state/types'
import { useVaultStore } from '../state/useVaultStore'
import { ExitMarker } from './ExitMarker'
import { FacingArrow } from './FacingArrow'
import { GuardMarker } from './GuardMarker'
import { ObjectiveMarker } from './ObjectiveMarker'
import { PlayerMarker } from './PlayerMarker'
import { RoomCell } from './RoomCell'
import { RotationHighlight } from './RotationHighlight'
import { STATE_COLOR, coordToWorld, layerCells } from './vaultLayout'

/**
 * Top-level Vault scene: renders whatever VaultState the store holds.
 *
 * Pure presentation. It lays out all 27 room-cells by coordinate (cell
 * [1,1,1] at the world origin), draws everything else where the state puts
 * it, and outlines the layer picked in the HUD. Game logic (rotation,
 * connectivity, guard AI) lives in the backend.
 */
export function Vault() {
  const vault = useVaultStore((s) => s.vault)
  const selectedLayer = useVaultStore((s) => s.selectedLayer)
  const highlightedCells = useMemo(
    () => (selectedLayer ? layerCells(selectedLayer.axis, selectedLayer.index) : []),
    [selectedLayer],
  )

  if (!vault) return null

  const rooms = Object.entries(vault.rooms)
  const objective = rooms.find(([, room]) => room.room_type === 'objective')

  return (
    <group>
      {/* Very dim sky/ground fill so the outer shell isn't pitch black from
          outside. The per-room practical lights stay the dominant source. */}
      <hemisphereLight args={['#8a93a3', '#1a1c20', 0.25]} />

      {rooms.map(([key, room]) => (
        <RoomCell key={key} room={room} position={coordToWorld(keyToCoord(key))} />
      ))}

      <ExitMarker position={vault.exit_position} face={vault.exit_face} />
      {objective && !vault.has_objective && <ObjectiveMarker position={keyToCoord(objective[0])} />}

      <PlayerMarker position={vault.player_position} anchorFace={vault.player_anchor_face} />

      {vault.guards.map((guard) => (
        <group key={guard.guard_id}>
          <GuardMarker guard={guard} state={guard.detection} />
          <FacingArrow position={guard.position} facing={guard.facing} color={STATE_COLOR[guard.detection]} />
        </group>
      ))}

      <RotationHighlight cells={highlightedCells} />
    </group>
  )
}
