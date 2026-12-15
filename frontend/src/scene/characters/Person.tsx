import { useRef } from 'react'
import type { ReactNode, RefObject } from 'react'
import { useFrame } from '@react-three/fiber'
import { MathUtils } from 'three'
import type { Group } from 'three'
import { prefersReducedMotion } from '../../motion'
import { Model } from './Model'
import type { PersonModel } from './personModel'

/**
 * Anyone: idle (breathing), walk (strides across one beat), ride (balancing
 * on a turning layer). The boy: cheer (jumping for joy), startled (a jump,
 * hands up), caught (lifted off his feet). Guards: patrol (pacing and
 * looking around on the spot), chase (running with both arms out), hold (both
 * hands on the boy).
 */
export type Pose = 'idle' | 'walk' | 'ride' | 'cheer' | 'startled' | 'caught' | 'patrol' | 'chase' | 'hold'

const HIP_Y = 0.2
const SHOULDER_Y = 0.345
const HEAD_Y = 0.47

interface PersonProps {
  model: PersonModel
  /** Rim light color. */
  rim?: string
  pose: Pose
  /** 0..1 through the current tween; drives the walk so feet match the distance. */
  progress: RefObject<number>
  /** Both hands overhead, holding something. */
  carrying?: boolean
  /** Right arm straight out in front, pointing something. */
  aiming?: boolean
  /** Any number. People with different ones don't move in step. */
  phase?: number
  /** Held in the right hand; origin at the hand, with the arm pointing along -y. */
  inHand?: ReactNode
  /** Moves with the body; origin at the feet. */
  children?: ReactNode
}

/**
 * Poses a person model, about 0.6 tall. Local frame: feet at the origin, +y
 * up, facing +z. Shared by the boy and the police officers, which differ
 * only in their model.
 */
export function Person({ model, rim, pose, progress, carrying = false, aiming = false, phase = 0, inHand, children }: PersonProps) {
  const body = useRef<Group>(null)
  const head = useRef<Group>(null)
  const leftArm = useRef<Group>(null)
  const rightArm = useRef<Group>(null)
  const leftLeg = useRef<Group>(null)
  const rightLeg = useRef<Group>(null)

  useFrame(({ clock }, delta) => {
    if (!body.current || !head.current || !leftArm.current || !rightArm.current || !leftLeg.current || !rightLeg.current) return
    const time = prefersReducedMotion() ? 0 : clock.elapsedTime

    // Where this pose wants each joint. Arms swing forward when positive and
    // lift sideways with `spread`.
    let height = Math.sin(time * 2.4) * 0.004
    let forward = 0
    let tilt = 0
    let lean = 0
    let stride = 0
    let leftSwing = 0.05
    let rightSwing = 0.05
    let spread = 0.18
    let look = 0
    let sweep = 0
    if (pose === 'walk' || pose === 'chase') {
      stride = Math.sin(progress.current * Math.PI * 4) * 0.85
      height = Math.abs(stride) * 0.025
      leftSwing = -stride
      rightSwing = stride
      if (pose === 'chase') {
        lean = 0.16
        leftSwing = rightSwing = 1.35
      }
    } else if (pose === 'patrol') {
      // A few steps forward, a pause to look around, and a few steps back.
      const pace = Math.cos(time * 1.4 + phase)
      forward = Math.sin(time * 1.4 + phase) * 0.13
      stride = Math.sin(time * 9 + phase) * 0.6 * Math.abs(pace)
      height = Math.abs(stride) * 0.03
      leftSwing = -stride
      look = Math.sin(time * 1.1 + phase * 2) * 0.6 * (1 - 0.5 * Math.abs(pace))
      sweep = Math.sin(time * 0.9 + phase) * 0.16
    } else if (pose === 'ride') {
      tilt = Math.sin(time * 16) * 0.09
      spread = 1.35 + Math.sin(time * 16) * 0.25
    } else if (pose === 'cheer') {
      height = Math.abs(Math.sin(time * 7)) * 0.07
      leftSwing = rightSwing = Math.PI
      spread = 0.4
    } else if (pose === 'startled') {
      height = Math.sin(Math.min(1, progress.current * 2.5) * Math.PI) * 0.1
      lean = -0.1
      tilt = Math.sin(time * 30) * 0.025
      leftSwing = rightSwing = Math.PI
      spread = 0.6
    } else if (pose === 'caught') {
      // Lifted off his feet: legs kick and arms wave.
      height = 0.085 + Math.sin(time * 5) * 0.008
      tilt = Math.sin(time * 3.2) * 0.07
      stride = Math.sin(time * 12) * 0.6
      leftSwing = Math.PI * 0.85 + Math.sin(time * 10) * 0.3
      rightSwing = Math.PI * 0.85 - Math.sin(time * 10) * 0.3
      spread = 0.75
      look = Math.sin(time * 2.1) * 0.22
    } else if (pose === 'hold') {
      lean = 0.06
      tilt = Math.sin(time * 3.2) * 0.02
      leftSwing = rightSwing = 1.45
      spread = -0.12
    }
    if (carrying) {
      leftSwing = rightSwing = Math.PI
      spread = 0.12
    }
    const outstretched = aiming && pose !== 'chase' && pose !== 'hold'

    // Ease toward the targets, so changing pose never snaps.
    const ease = (from: number, to: number) => MathUtils.damp(from, to, 22, Math.min(delta, 0.05))
    body.current.position.y = ease(body.current.position.y, height)
    body.current.position.z = ease(body.current.position.z, forward)
    body.current.rotation.x = ease(body.current.rotation.x, lean)
    body.current.rotation.z = ease(body.current.rotation.z, tilt)
    head.current.rotation.y = ease(head.current.rotation.y, look)
    leftLeg.current.rotation.x = ease(leftLeg.current.rotation.x, -stride)
    rightLeg.current.rotation.x = ease(rightLeg.current.rotation.x, stride)
    leftArm.current.rotation.x = ease(leftArm.current.rotation.x, -leftSwing)
    leftArm.current.rotation.z = ease(leftArm.current.rotation.z, spread)
    rightArm.current.rotation.x = ease(rightArm.current.rotation.x, outstretched ? -Math.PI / 2 : -rightSwing)
    rightArm.current.rotation.z = ease(rightArm.current.rotation.z, outstretched ? sweep : -spread)
  })

  return (
    <group ref={body}>
      <group ref={leftLeg} position={[0.05, HIP_Y, 0]}>
        <Model geometry={model.leg} rim={rim} />
      </group>
      <group ref={rightLeg} position={[-0.05, HIP_Y, 0]}>
        <Model geometry={model.leg} rim={rim} />
      </group>
      <Model geometry={model.torso} rim={rim} />
      <group ref={leftArm} position={[0.1, SHOULDER_Y, 0]}>
        <Model geometry={model.arm} rim={rim} />
      </group>
      <group ref={rightArm} position={[-0.1, SHOULDER_Y, 0]}>
        <Model geometry={model.arm} rim={rim} />
        <group position={[0, -0.135, 0]}>{inHand}</group>
      </group>
      <group ref={head} position={[0, HEAD_Y, 0]}>
        <Model geometry={model.head} rim={rim} />
      </group>
      {children}
    </group>
  )
}
