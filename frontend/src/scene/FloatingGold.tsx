import { useRef } from 'react'
import type { RefObject } from 'react'
import { useFrame } from '@react-three/fiber'
import { Quaternion, Vector3 } from 'three'
import type { Group } from 'three'
import type { Coordinate } from '../state/types'
import { GoldStack } from './characters/Gold'
import { coordToWorld } from './vaultLayout'

/** Where the stack floats in its room: the middle, or beside the player. */
const CENTER = new Vector3(0, -0.08, 0)
const BESIDE_PLAYER = new Vector3(0.25, -0.2, -0.25)
/** Where the boy's raised hands are. */
const HANDS = new Vector3(0, 0.2, 0)

interface FloatingGoldProps {
  position: Coordinate
  /** The player is in this room. */
  playerHere: boolean
  /** The gold is flying into the player's hands. */
  grabbed: boolean
  progress: RefObject<number>
}

/** The goal: gold bars floating in the objective room until the player grabs them. */
export function FloatingGold({ position, playerHere, grabbed, progress }: FloatingGoldProps) {
  const upright = useRef<Group>(null)
  const stack = useRef<Group>(null)

  useFrame((_, delta) => {
    if (!upright.current?.parent || !stack.current) return
    // Stay level while the room turns. The state has no orientation for the
    // gold, so a tilted stack would snap upright when the turn ended.
    upright.current.parent.getWorldQuaternion(upright.current.quaternion).invert()

    if (grabbed) {
      const t = progress.current
      stack.current.position.lerpVectors(BESIDE_PLAYER, HANDS, t)
      stack.current.position.y += Math.sin(t * Math.PI) * 0.15
      stack.current.scale.setScalar(1 - 0.5 * t)
    } else {
      stack.current.position.lerp(playerHere ? BESIDE_PLAYER : CENTER, 1 - Math.exp(-delta * 10))
      stack.current.scale.setScalar(1)
    }
  })

  return (
    <group position={coordToWorld(position)}>
      <group ref={upright} quaternion={new Quaternion()}>
        <group ref={stack} position={CENTER}>
          <GoldStack />
        </group>
      </group>
    </group>
  )
}
