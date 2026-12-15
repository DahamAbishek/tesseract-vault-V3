import type { ReactNode } from 'react'
import type { Coordinate, Direction } from '../state/useVaultStore'
import { FLOOR_OFFSET, anchorQuaternion, coordToWorld } from './vaultLayout'

/** Shared character proportions for the player and guards. */
export const BODY_RADIUS = 0.13
export const BODY_LENGTH = 0.32
/** Total capsule height (two hemispherical caps + mid-section). */
export const BODY_HEIGHT = BODY_LENGTH + BODY_RADIUS * 2
/** Local y of the body's center when standing on the floor. */
export const BODY_CENTER_Y = -FLOOR_OFFSET + BODY_HEIGHT / 2

interface OccupantFrameProps {
  position: Coordinate
  anchorFace: Direction
  children: ReactNode
}

/**
 * Places a character in its room and orients it to stand on its anchor
 * face. Rooms rotate as rigid bodies, so "the floor" is whichever face the
 * backend says the occupant is anchored to, not always world -y.
 *
 * Children are authored in a simple local frame: +y is up and the floor is
 * at y = -FLOOR_OFFSET (use BODY_CENTER_Y to stand a body on it).
 */
export function OccupantFrame({ position, anchorFace, children }: OccupantFrameProps) {
  return (
    <group position={coordToWorld(position)} quaternion={anchorQuaternion(anchorFace)}>
      {children}
    </group>
  )
}
