import { useMemo } from 'react'
import { coordToKey, keyToCoord } from '../state/types'
import type { Coordinate, VaultState } from '../state/types'
import { useVaultStore } from '../state/useVaultStore'
import { Boy } from './characters/Boy'
import type { Pose } from './characters/Person'
import { PoliceOfficer } from './characters/PoliceOfficer'
import { ExitMarker } from './ExitMarker'
import { FloatingGold } from './FloatingGold'
import { RoomCell } from './RoomCell'
import { RotationHighlight } from './RotationHighlight'
import { Standing } from './Standing'
import { PlayerIcon, StateIcon } from './StateIcon'
import { TurnMotion } from './TurnMotion'
import { useTweenClock } from './useTweenClock'
import { PALETTE, STATE_COLOR, coordToWorld, isInLayer, layerCells, lookAngle } from './vaultLayout'

const sameCell = (a: Coordinate, b: Coordinate) => coordToKey(a) === coordToKey(b)

/** Which side to stand on so a guard and the player don't overlap when they meet. */
const guardSide = (state: VaultState, i: number) =>
  sameCell(state.guards[i].position, state.player_position) ? -1 : 0
const playerSide = (state: VaultState) =>
  state.guards.some((guard) => sameCell(guard.position, state.player_position)) ? 1 : 0

/**
 * Top-level Vault scene: renders whatever VaultState the store holds.
 *
 * Pure presentation. It lays out all 27 room-cells by coordinate (cell
 * [1,1,1] at the world origin), draws everything else where the state puts
 * it, and outlines the layer picked in the HUD. Game logic (rotation,
 * connectivity, guard AI) lives in the backend.
 *
 * While a turn plays back, TurnMotion and Standing move things from the
 * current state toward the next one the backend sent.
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

  const next = tween?.target ?? vault
  const rooms = Object.entries(vault.rooms)
  const objective = rooms.find(([, room]) => room.room_type === 'objective')
  const objectiveCell = objective && keyToCoord(objective[0])
  const motion = { tween, progress }

  const isRiding = (cell: Coordinate) =>
    tween?.kind === 'rotate' && isInLayer(cell, tween.move.axis, tween.move.layer_index)
  const highlightTurns =
    tween?.kind === 'rotate' &&
    selectedLayer?.axis === tween.move.axis &&
    selectedLayer.index === tween.move.layer_index

  let playerPose: Pose = 'idle'
  if (vault.status === 'lost') playerPose = 'caught'
  else if (vault.status === 'won' || tween?.kind === 'grab') playerPose = 'cheer'
  else if (tween?.kind === 'step') playerPose = 'walk'
  else if (isRiding(vault.player_position)) playerPose = 'ride'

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

      {objectiveCell && !vault.has_objective && (
        <TurnMotion {...motion} cell={objectiveCell}>
          <FloatingGold
            position={objectiveCell}
            playerHere={sameCell(objectiveCell, vault.player_position)}
            grabbedFrom={tween?.kind === 'grab' ? vault.player_anchor_face : undefined}
            progress={progress}
          />
        </TurnMotion>
      )}

      <TurnMotion
        {...motion}
        cell={vault.player_position}
        destination={tween?.kind === 'step' ? next.player_position : undefined}
      >
        <Standing
          position={vault.player_position}
          anchorFace={vault.player_anchor_face}
          facing={vault.player_facing}
          nextFacing={tween?.kind === 'step' ? next.player_facing : undefined}
          side={playerSide(vault)}
          nextSide={tween && tween.kind !== 'rotate' ? playerSide(next) : undefined}
          progress={progress}
          ring={PALETTE.highlight}
          icon={<PlayerIcon />}
          carrying={vault.has_objective}
        >
          <Boy pose={playerPose} progress={progress} hasGold={vault.has_objective} />
        </Standing>
      </TurnMotion>

      {vault.guards.map((guard, i) => {
        const accent = STATE_COLOR[guard.detection]
        const target = tween?.kind === 'guards' ? next.guards[i] : guard
        let pose: Pose = 'idle'
        if (!sameCell(target.position, guard.position)) pose = 'walk'
        else if (isRiding(guard.position)) pose = 'ride'
        return (
          <TurnMotion key={guard.guard_id} {...motion} cell={guard.position} destination={target.position}>
            <Standing
              position={guard.position}
              anchorFace={guard.anchor_face}
              facing={guard.facing}
              nextFacing={target.facing}
              side={guardSide(vault, i)}
              nextSide={tween && tween.kind !== 'rotate' ? guardSide(next, i) : undefined}
              progress={progress}
              ring={accent}
              icon={<StateIcon state={guard.detection} color={accent} />}
            >
              <PoliceOfficer
                pose={pose}
                progress={progress}
                accent={accent}
                aim={lookAngle(guard.anchor_face, target.facing)}
              />
            </Standing>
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
