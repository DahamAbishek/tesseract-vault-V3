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
import { TurnMotion } from './TurnMotion'
import { useTweenClock } from './useTweenClock'
import { STATE_COLOR, coordToWorld, layerCells } from './vaultLayout'

/**
 * Top-level Vault scene: renders whatever VaultState the store holds.
 *
 * Pure presentation. It lays out all 27 room-cells by coordinate (cell
 * [1,1,1] at the world origin), draws everything else where the state puts
 * it, and outlines the layer picked in the HUD. Game logic (rotation,
 * connectivity, guard AI) lives in the backend.
 *
 * While a turn plays back, TurnMotion moves things from the current state
 * toward the next one the backend sent.
 */
export function Vault() {
  const vault = useVaultStore((s) => s.vault)
  const tween = useVaultStore((s) => s.tween)
  const selectedLayer = useVaultStore((s) => s.selectedLayer)
  const progress = useTweenClock(tween)
  const highlightedCells = useMemo(
    () => (selectedLayer ? layerCells(selectedLayer.axis, selectedLayer.index) : []),
    [selectedLayer],
  )

  if (!vault) return null

  const rooms = Object.entries(vault.rooms)
  const objective = rooms.find(([, room]) => room.room_type === 'objective')
  const motion = { tween, progress }
  const highlightTurns =
    tween?.kind === 'rotate' &&
    selectedLayer?.axis === tween.move.axis &&
    selectedLayer.index === tween.move.layer_index

  return (
    <group>
      {/* Very dim sky/ground fill so the outer shell isn't pitch black from
          outside. The per-room practical lights stay the dominant source. */}
      <hemisphereLight args={['#8a93a3', '#1a1c20', 0.25]} />

      {rooms.map(([key, room]) => {
        const cell = keyToCoord(key)
        return (
          <TurnMotion key={key} {...motion} cell={cell}>
            <RoomCell room={room} position={coordToWorld(cell)} />
          </TurnMotion>
        )
      })}

      <ExitMarker position={vault.exit_position} face={vault.exit_face} />
      {objective && !vault.has_objective && (
        <TurnMotion {...motion} cell={keyToCoord(objective[0])}>
          <ObjectiveMarker position={keyToCoord(objective[0])} />
        </TurnMotion>
      )}

      <TurnMotion
        {...motion}
        cell={vault.player_position}
        destination={tween?.kind === 'step' ? tween.target.player_position : undefined}
      >
        <PlayerMarker position={vault.player_position} anchorFace={vault.player_anchor_face} />
      </TurnMotion>

      {vault.guards.map((guard, i) => {
        // Guards turn first and then walk, so the arrow shows where they're headed.
        const next = tween?.kind === 'guards' ? tween.target.guards[i] : undefined
        return (
          <TurnMotion key={guard.guard_id} {...motion} cell={guard.position} destination={next?.position}>
            <GuardMarker guard={guard} state={guard.detection} />
            <FacingArrow
              position={guard.position}
              facing={next?.facing ?? guard.facing}
              color={STATE_COLOR[guard.detection]}
            />
          </TurnMotion>
        )
      })}

      {/* Any cell of the layer stands in for the whole outline. */}
      {highlightedCells.length > 0 && (
        <TurnMotion {...motion} tween={highlightTurns ? tween : null} cell={highlightedCells[0]}>
          <RotationHighlight cells={highlightedCells} />
        </TurnMotion>
      )}
    </group>
  )
}
