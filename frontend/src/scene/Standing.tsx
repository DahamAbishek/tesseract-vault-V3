import { useLayoutEffect, useRef } from 'react'
import type { ReactNode, RefObject } from 'react'
import { useFrame } from '@react-three/fiber'
import { Billboard } from '@react-three/drei'
import { DoubleSide, Quaternion, Vector3 } from 'three'
import type { Group } from 'three'
import { easeInOut } from '../motion'
import type { Coordinate } from '../engine/types'
import { FLOOR_OFFSET, PANEL_THICKNESS, coordToWorld } from './vaultLayout'

/** Fraction of a beat spent turning to face the new way before just walking, or after. */
const TURN_SHARE = 0.4
/** How far two people in the same room stand from its middle. */
const SIDESTEP = 0.21
const ICON_Y = 0.79
/** Extra height for the icon when something is held overhead. */
const CARRY_LIFT = 0.09

const UP = new Vector3(0, 1, 0)
/** Screen-right from the default camera, along the floor. */
const ASIDE = new Vector3(1, 0, -1).setLength(SIDESTEP)

const heading = (yaw: number) => new Quaternion().setFromAxisAngle(UP, yaw)

interface StandingProps {
  position: Coordinate
  /** Way the figure faces, as a turn around the vertical axis (see `yawOf`). */
  yaw: number
  /** Angle to turn to during the current tween. Same as `yaw` if none. */
  nextYaw: number
  /** Turn at the end of the tween instead of the start, to finish a walk first. */
  turnLast?: boolean
  /** The room is turning, with this figure in it. */
  riding: boolean
  /** 1 (screen right) or -1 to make room for someone else in the cell, 0 to stand in the middle. */
  side: number
  /** Where `side` is heading during the current tween. */
  nextSide: number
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
 * Stands a figure on the floor of its room, always upright: when the room
 * turns it rides along, but stays on its feet and lands on the new floor.
 */
export function Standing({
  position,
  yaw,
  nextYaw,
  turnLast = false,
  riding,
  side,
  nextSide,
  progress,
  ring,
  icon,
  carrying = false,
  children,
}: StandingProps) {
  const place = useRef<Group>(null)
  const turn = useRef<Group>(null)
  const from = heading(yaw)
  const to = heading(nextYaw)
  const moving = riding || nextYaw !== yaw || nextSide !== side

  // A new state takes over exactly where the last tween left off.
  useLayoutEffect(() => {
    if (moving) return
    turn.current?.quaternion.copy(from)
    place.current?.position.copy(ASIDE).multiplyScalar(side)
  })

  useFrame(() => {
    if (!moving || !turn.current || !place.current) return
    const t = progress.current
    place.current.position.copy(ASIDE).multiplyScalar(side + (nextSide - side) * t)
    if (riding) {
      // Undo the room's tilt, then turn at the same pace as the room does.
      place.current.getWorldQuaternion(turn.current.quaternion).invert()
      turn.current.quaternion.multiply(from.clone().slerp(to, easeInOut(t)))
    } else {
      const turned = turnLast ? Math.max(0, 1 - (1 - t) / TURN_SHARE) : Math.min(1, t / TURN_SHARE)
      turn.current.quaternion.slerpQuaternions(from, to, turned)
    }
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
