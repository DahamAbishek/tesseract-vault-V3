import { useRef } from 'react'
import type { ReactNode, RefObject } from 'react'
import { useFrame } from '@react-three/fiber'
import { Quaternion, Vector3 } from 'three'
import type { Group } from 'three'
import type { Coordinate } from '../engine/types'
import { coordToWorld } from './vaultLayout'

/** Where the item floats in its room: the middle, or beside the player. */
const CENTER = new Vector3(0, -0.08, 0)
const BESIDE_PLAYER = new Vector3(0.25, -0.2, -0.25)
/** Where the boy's raised hands are. */
const HANDS = new Vector3(0, 0.2, 0)

interface FloatingItemProps {
  position: Coordinate
  /** The player is in this room. */
  playerHere: boolean
  /** It is flying into the player's hands. */
  grabbed: boolean
  progress: RefObject<number>
  /** The item, with its base at the origin. */
  children: ReactNode
}

/** Something to collect, floating in its room until the player grabs it. */
export function FloatingItem({ position, playerHere, grabbed, progress, children }: FloatingItemProps) {
  const upright = useRef<Group>(null)
  const item = useRef<Group>(null)

  useFrame((_, delta) => {
    if (!upright.current?.parent || !item.current) return
    // Stay level while the room turns. The state has no orientation for the
    // items, so a tilted one would snap upright when the turn ended.
    upright.current.parent.getWorldQuaternion(upright.current.quaternion).invert()

    if (grabbed) {
      const t = progress.current
      item.current.position.lerpVectors(BESIDE_PLAYER, HANDS, t)
      item.current.position.y += Math.sin(t * Math.PI) * 0.15
      item.current.scale.setScalar(1 - 0.5 * t)
    } else {
      item.current.position.lerp(playerHere ? BESIDE_PLAYER : CENTER, 1 - Math.exp(-delta * 10))
      item.current.scale.setScalar(1)
    }
  })

  return (
    <group position={coordToWorld(position)}>
      <group ref={upright} quaternion={new Quaternion()}>
        <group ref={item} position={CENTER}>
          {children}
        </group>
      </group>
    </group>
  )
}
