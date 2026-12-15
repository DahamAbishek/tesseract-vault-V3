import { useLayoutEffect, useRef } from 'react'
import type { ReactNode, RefObject } from 'react'
import { useFrame } from '@react-three/fiber'
import { Billboard } from '@react-three/drei'
import { DoubleSide, Matrix4, Quaternion, Vector3 } from 'three'
import type { Group } from 'three'
import type { Coordinate, Direction } from '../state/types'
import { DIRECTION_VECTOR, FLOOR_OFFSET, PANEL_THICKNESS, anchorQuaternion, coordToWorld } from './vaultLayout'

/** Fraction of a beat spent turning to face the new way before just walking. */
const TURN_SHARE = 0.4
/** How far two people in the same room stand from its middle. */
const SIDESTEP = 0.21
const ICON_Y = 0.79
/** Extra height for the icon when something is held overhead. */
const CARRY_LIFT = 0.09

const toVector = (direction: Direction) => new Vector3(...DIRECTION_VECTOR[direction])

/** Upright on the `anchor` face, looking toward `facing`. */
function standingQuaternion(anchor: Direction, facing: Direction): Quaternion {
  const up = toVector(anchor).negate()
  const forward = toVector(facing)
  // Looking straight up or down gives a body no heading, so fall back to a
  // default one. (Only guards can: the flashlight tilts instead.)
  if (Math.abs(up.dot(forward)) > 0.5) return anchorQuaternion(anchor)
  return new Quaternion().setFromRotationMatrix(new Matrix4().makeBasis(up.clone().cross(forward), up, forward))
}

/** Screen-right from the default camera, flattened onto the floor being stood on. */
function sidestep(anchor: Direction, side: number): Vector3 {
  const normal = toVector(anchor)
  const right = new Vector3(1, 0, -1)
  return right.addScaledVector(normal, -right.dot(normal)).setLength(SIDESTEP * side)
}

interface StandingProps {
  position: Coordinate
  anchorFace: Direction
  facing: Direction
  /** Direction to turn to during the current tween. */
  nextFacing?: Direction
  /** 1 or -1 to make room for someone else in the cell, 0 to stand in the middle. */
  side: number
  /** Where `side` is heading during the current tween. */
  nextSide?: number
  progress: RefObject<number>
  /** Color of the ring on the floor. */
  ring: string
  /** Camera-facing symbol above the head. */
  icon: ReactNode
  /** Holding something overhead, so the icon has to clear it. */
  carrying?: boolean
  /** The figure: feet at the origin, +y up, facing +z. */
  children: ReactNode
}

/**
 * Stands a figure in its room on its anchor face. Rooms turn as rigid
 * bodies, so "the floor" is whichever face the backend says the occupant is
 * anchored to, not always world -y.
 */
export function Standing({
  position,
  anchorFace,
  facing,
  nextFacing = facing,
  side,
  nextSide = side,
  progress,
  ring,
  icon,
  carrying = false,
  children,
}: StandingProps) {
  const place = useRef<Group>(null)
  const turn = useRef<Group>(null)
  const pose = {
    from: standingQuaternion(anchorFace, facing),
    to: standingQuaternion(anchorFace, nextFacing),
    offsetFrom: sidestep(anchorFace, side),
    offsetTo: sidestep(anchorFace, nextSide),
  }
  const moving = nextFacing !== facing || nextSide !== side

  // A new state takes over exactly where the last tween left off.
  useLayoutEffect(() => {
    if (moving) return
    turn.current?.quaternion.copy(pose.from)
    place.current?.position.copy(pose.offsetFrom)
  })

  useFrame(() => {
    if (!moving || !turn.current || !place.current) return
    turn.current.quaternion.slerpQuaternions(pose.from, pose.to, Math.min(1, progress.current / TURN_SHARE))
    place.current.position.lerpVectors(pose.offsetFrom, pose.offsetTo, progress.current)
  })

  return (
    <group position={coordToWorld(position)}>
      <group ref={place}>
        <group ref={turn}>
          <group position={[0, -FLOOR_OFFSET, 0]}>
            <mesh position={[0, PANEL_THICKNESS / 2, 0]} rotation={[-Math.PI / 2, 0, 0]} renderOrder={4}>
              <ringGeometry args={[0.17, 0.2, 40]} />
              <meshBasicMaterial color={ring} toneMapped={false} transparent opacity={0.8} side={DoubleSide} depthWrite={false} />
            </mesh>
            {children}
            <Billboard position={[0, carrying ? ICON_Y + CARRY_LIFT : ICON_Y, 0]}>{icon}</Billboard>
          </group>
        </group>
      </group>
    </group>
  )
}
