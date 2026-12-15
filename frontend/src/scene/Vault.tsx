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
import { ArrestCamera } from './ArrestCamera'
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
import { PALETTE, STATE_COLOR, coordToWorld, directionBetween, isInLayer, layerCells, yawOf } from './vaultLayout'

const sameCell = (a: Coordinate, b: Coordinate) => coordToKey(a) === coordToKey(b)

const ALARM: DetectionState[] = ['unaware', 'suspicious', 'alerted']
const NO_FACES: ReadonlySet<Direction> = new Set()

/** Which side to stand on so a guard and the player don't overlap when they meet. */
const guardSide = (state: VaultState, i: number) =>
  sameCell(state.guards[i].position, state.player_position) ? -1 : 0
const playerSide = (state: VaultState) =>
  state.guards.some((guard) => sameCell(guard.position, state.player_position)) ? 1 : 0

const TO_CAMERA = Math.PI / 4
/** The arrest, seen from the default camera: the boy faces it, with the guard holding him from the left. */
const HELD = { yaw: TO_CAMERA, side: 0.65 }
const HOLDING = { yaw: TO_CAMERA + 1, side: -0.65 }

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

  // The game is lost and the arrest is playing, or has finished.
  const arrest = vault.status === 'lost'
  const arresting = tween?.kind === 'caught'
  const arrested = arrest && !arresting
  const inArrest = (cell: Coordinate) => sameCell(cell, vault.player_position)
  // One guard makes the arrest: whoever is already in the room, otherwise whoever raised the alarm.
  const alerted = arrest ? vault.guards.filter((guard) => guard.detection === 'alerted') : []
  const catcher = alerted.find((guard) => inArrest(guard.position)) ?? alerted[0]

  const isGhost = (...cells: Coordinate[]) => {
    if (arrest) return !cells.some(inArrest)
    // A turning layer mixes floors, so everything shows until it stops.
    return floorOnly && !turning && cells.every((cell) => cell[1] !== floor)
  }

  /** The most alarmed guard who can see a cell decides its mark. */
  const watcher = (cell: Coordinate) =>
    vault.guards
      .filter((guard) => guardSight[guard.guard_id]?.some((seen) => sameCell(seen, cell)))
      .sort((a, b) => ALARM.indexOf(b.detection) - ALARM.indexOf(a.detection))[0]
  const spotter = vault.guards.find((guard) => guard.detection !== 'unaware')
  const playerAccent = spotter ? STATE_COLOR[spotter.detection] : PALETTE.highlight

  let playerPose: Pose = 'idle'
  if (arrest) playerPose = arresting ? 'startled' : 'caught'
  else if (vault.status === 'won' || tween?.kind === 'grab') playerPose = 'cheer'
  else if (tween?.kind === 'step') playerPose = 'walk'
  else if (isRiding(vault.player_position)) playerPose = 'ride'

  const playerStance = arrested ? HELD : { yaw: yawOf(vault.player_facing), side: playerSide(vault) }
  const playerNextStance = arrest ? HELD : { yaw: yawOf(next.player_facing), side: playerSide(next) }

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

      <ArrestCamera cell={arrest ? vault.player_position : null} />

      {!arrest && <FloorLabels current={floor} />}

      {!tween &&
        !arrest &&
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

      {!arrest && <ExitMarker position={vault.exit_position} face={vault.exit_face} />}

      {goldRoom &&
        (!arrest || inArrest(keyToCoord(goldRoom[0]))) &&
        item(goldRoom[0], next.has_objective, <Sparkling><GoldStack /></Sparkling>)}
      {keyRoom &&
        (!arrest || inArrest(keyToCoord(keyRoom[0]))) &&
        item(keyRoom[0], next.has_key, <Sparkling sway><Key /></Sparkling>)}

      <TurnMotion
        {...motion}
        cell={vault.player_position}
        destination={tween?.kind === 'step' ? next.player_position : undefined}
      >
        <Standing
          position={vault.player_position}
          yaw={playerStance.yaw}
          nextYaw={playerNextStance.yaw}
          riding={isRiding(vault.player_position)}
          side={playerStance.side}
          nextSide={playerNextStance.side}
          progress={progress}
          ring={playerAccent}
          icon={<PlayerIcon color={playerAccent} />}
          carrying={vault.has_objective && !arrest}
        >
          <Boy pose={playerPose} progress={progress} hasGold={vault.has_objective} hasKey={vault.has_key} />
        </Standing>
      </TurnMotion>

      {vault.guards.map((guard, i) => {
        const catching = guard === catcher
        // The others would only block the view of the arrest.
        if (arrest && !catching) return null
        const accent = STATE_COLOR[guard.detection]
        const target = next.guards[i]
        const riding = isRiding(guard.position)
        // The last state has the guard wherever they raised the alarm from.
        const cell = catching && arrested ? vault.player_position : guard.position
        const destination = catching ? vault.player_position : target.position
        const stance = catching && arrested ? HOLDING : { yaw: yawOf(guard.facing), side: guardSide(vault, i) }
        const nextStance = catching ? HOLDING : { yaw: yawOf(target.facing), side: guardSide(next, i) }
        let pose: Pose = 'patrol'
        if (riding) pose = 'ride'
        else if (catching) pose = arrested || inArrest(guard.position) ? 'hold' : 'chase'
        else if (!sameCell(destination, cell)) pose = 'walk'
        return (
          <TurnMotion key={guard.guard_id} {...motion} cell={cell} destination={destination}>
            <Standing
              position={cell}
              yaw={stance.yaw}
              nextYaw={nextStance.yaw}
              turnLast={catching}
              riding={riding}
              side={stance.side}
              nextSide={nextStance.side}
              progress={progress}
              ring={accent}
              icon={<StateIcon state={guard.detection} color={accent} />}
            >
              <PoliceOfficer
                pose={pose}
                progress={progress}
                accent={accent}
                phase={i * 1.7}
                seesFar={(guardSight[guard.guard_id]?.length ?? 0) > 1}
              />
            </Standing>
          </TurnMotion>
        )
      })}

      {/* Any cell of the layer stands in for the whole outline. */}
      {highlightedCells.length > 0 && !arrest && (
        <TurnMotion {...motion} tween={highlightTurns ? tween : null} cell={highlightedCells[0]}>
          <RotationHighlight cells={highlightedCells} />
        </TurnMotion>
      )}
    </group>
  )
}
