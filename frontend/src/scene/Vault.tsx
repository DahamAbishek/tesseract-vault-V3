import { useMemo } from 'react'
import type { ReactNode } from 'react'
import { coordToKey, keyToCoord } from '../state/types'
import type { Coordinate, DetectionState, Direction, VaultState } from '../state/types'
import { useVaultStore } from '../state/useVaultStore'
import { Boy } from './characters/Boy'
import { GoldStack, Sparkling } from './characters/Gold'
import { Key } from './characters/Key'
import type { Pose } from './characters/Person'
import { PoliceOfficer } from './characters/PoliceOfficer'
import { ExitMarker } from './ExitMarker'
import { FloatingItem } from './FloatingItem'
import { FloorLabels } from './FloorLabels'
import { FloorMark } from './FloorMark'
import { Passage } from './Passage'
import { RoomCell } from './RoomCell'
import { RotationHighlight } from './RotationHighlight'
import { SightLine } from './SightLine'
import { Standing } from './Standing'
import { PlayerIcon, StateIcon } from './StateIcon'
import { TurnMotion } from './TurnMotion'
import { useTweenClock } from './useTweenClock'
import { PALETTE, STATE_COLOR, coordToWorld, directionBetween, isInLayer, layerCells, lookAngle } from './vaultLayout'

const sameCell = (a: Coordinate, b: Coordinate) => coordToKey(a) === coordToKey(b)

const ALARM: DetectionState[] = ['unaware', 'suspicious', 'alerted']
const NO_FACES: ReadonlySet<Direction> = new Set()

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
  const openDoorways = useVaultStore((s) => s.openDoorways)
  const guardSight = useVaultStore((s) => s.guardSight)
  const legalSteps = useVaultStore((s) => s.legalSteps)
  const floorOnly = useVaultStore((s) => s.floorOnly)
  const progress = useTweenClock(tween)
  const highlightedCells = useMemo(
    () => (selectedLayer ? layerCells(selectedLayer.axis, selectedLayer.index) : []),
    [selectedLayer],
  )

  const openFaces = useMemo(() => {
    const faces = new Map<string, Set<Direction>>()
    const add = (from: Coordinate, to: Coordinate) => {
      const key = coordToKey(from)
      faces.set(key, (faces.get(key) ?? new Set()).add(directionBetween(from, to)))
    }
    for (const [a, b] of openDoorways) {
      add(a, b)
      add(b, a)
    }
    return faces
  }, [openDoorways])

  if (!vault) return null

  const next = tween?.target ?? vault
  const rooms = Object.entries(vault.rooms)
  const goldRoom = vault.has_objective ? undefined : rooms.find(([, room]) => room.room_type === 'objective')
  const keyRoom = rooms.find(([, room]) => room.has_key)
  const padlockColor = keyRoom ? PALETTE.key : PALETTE.padlock
  const motion = { tween, progress }

  const isRiding = (cell: Coordinate) =>
    tween?.kind === 'rotate' && isInLayer(cell, tween.move.axis, tween.move.layer_index)
  const highlightTurns =
    tween?.kind === 'rotate' &&
    selectedLayer?.axis === tween.move.axis &&
    selectedLayer.index === tween.move.layer_index

  const turning = tween?.kind === 'rotate'
  const floor = vault.player_position[1]
  // A turning layer mixes floors, so everything shows until it stops.
  const isGhost = (...cells: Coordinate[]) => floorOnly && !turning && cells.every((cell) => cell[1] !== floor)

  /** The most alarmed guard who can see a cell decides its mark. */
  const watcher = (cell: Coordinate) =>
    vault.guards
      .filter((guard) => guardSight[guard.guard_id]?.some((seen) => sameCell(seen, cell)))
      .sort((a, b) => ALARM.indexOf(b.detection) - ALARM.indexOf(a.detection))[0]
  const spotter = vault.guards.find((guard) => guard.detection !== 'unaware')
  const playerAccent = spotter ? STATE_COLOR[spotter.detection] : PALETTE.highlight

  let playerPose: Pose = 'idle'
  if (vault.status === 'lost') playerPose = 'caught'
  else if (vault.status === 'won' || tween?.kind === 'grab') playerPose = 'cheer'
  else if (tween?.kind === 'step') playerPose = 'walk'
  else if (isRiding(vault.player_position)) playerPose = 'ride'

  const item = (key: string, taken: boolean, model: ReactNode) => {
    const cell = keyToCoord(key)
    return (
      <TurnMotion {...motion} cell={cell}>
        <FloatingItem
          position={cell}
          playerHere={sameCell(cell, vault.player_position)}
          grabbed={tween?.kind === 'grab' && taken}
          progress={progress}
        >
          {model}
        </FloatingItem>
      </TurnMotion>
    )
  }

  return (
    <group>
      {rooms.map(([key, room]) => {
        const cell = keyToCoord(key)
        return (
          <TurnMotion key={key} {...motion} cell={cell}>
            <RoomCell
              room={room}
              position={coordToWorld(cell)}
              openFaces={openFaces.get(key) ?? NO_FACES}
              padlock={room.locked && !vault.has_key ? padlockColor : null}
              ghost={isGhost(cell)}
            />
          </TurnMotion>
        )
      })}

      {openDoorways.map(([a, b]) => {
        const exit = sameCell(a, vault.player_position) ? b : sameCell(b, vault.player_position) ? a : null
        return (
          <Passage
            key={`${coordToKey(a)} ${coordToKey(b)}`}
            from={a}
            to={b}
            usable={!tween && exit !== null && legalSteps.includes(directionBetween(vault.player_position, exit))}
            hidden={turning}
            ghost={isGhost(a, b)}
          />
        )
      })}

      {rooms.map(([key]) => {
        const cell = keyToCoord(key)
        const seenBy = turning || isGhost(cell) ? undefined : watcher(cell)
        return <FloorMark key={key} cell={cell} color={seenBy ? STATE_COLOR[seenBy.detection] : null} />
      })}

      <FloorLabels current={floor} />

      {!tween &&
        vault.guards
          .filter((guard) => guard.detection !== 'unaware')
          .map((guard) => (
            <SightLine
              key={guard.guard_id}
              from={guard.position}
              to={vault.player_position}
              color={STATE_COLOR[guard.detection]}
            />
          ))}

      <ExitMarker position={vault.exit_position} face={vault.exit_face} />

      {goldRoom && item(goldRoom[0], next.has_objective, <Sparkling><GoldStack /></Sparkling>)}
      {keyRoom && item(keyRoom[0], next.has_key, <Sparkling sway><Key /></Sparkling>)}

      <TurnMotion
        {...motion}
        cell={vault.player_position}
        destination={tween?.kind === 'step' ? next.player_position : undefined}
      >
        <Standing
          position={vault.player_position}
          facing={vault.player_facing}
          nextFacing={next.player_facing}
          riding={isRiding(vault.player_position)}
          side={playerSide(vault)}
          nextSide={playerSide(next)}
          progress={progress}
          ring={playerAccent}
          icon={<PlayerIcon color={playerAccent} />}
          carrying={vault.has_objective}
        >
          <Boy pose={playerPose} progress={progress} hasGold={vault.has_objective} hasKey={vault.has_key} />
        </Standing>
      </TurnMotion>

      {vault.guards.map((guard, i) => {
        const accent = STATE_COLOR[guard.detection]
        const target = next.guards[i]
        const riding = isRiding(guard.position)
        let pose: Pose = 'idle'
        if (riding) pose = 'ride'
        else if (!sameCell(target.position, guard.position)) pose = 'walk'
        return (
          <TurnMotion key={guard.guard_id} {...motion} cell={guard.position} destination={target.position}>
            <Standing
              position={guard.position}
              facing={guard.facing}
              nextFacing={target.facing}
              riding={riding}
              side={guardSide(vault, i)}
              nextSide={guardSide(next, i)}
              progress={progress}
              ring={accent}
              icon={<StateIcon state={guard.detection} color={accent} />}
            >
              <PoliceOfficer
                pose={pose}
                progress={progress}
                accent={accent}
                aim={lookAngle(target.facing)}
                seesFar={(guardSight[guard.guard_id]?.length ?? 0) > 1}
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
