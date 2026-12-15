import { useRef } from 'react'
import type { ReactNode, RefObject } from 'react'
import { useFrame } from '@react-three/fiber'
import { MathUtils } from 'three'
import type { Group } from 'three'
import { prefersReducedMotion } from '../../motion'
import { Model } from './Model'
import type { PersonModel } from './personModel'

/**
 * idle: breathing. walk: strides across one beat. ride: balancing on a
 * turning layer. cheer: jumping for joy. caught: hands up.
 */
export type Pose = 'idle' | 'walk' | 'ride' | 'cheer' | 'caught'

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
  /** Angle (radians, up is positive) of an outstretched right arm. Omit for a free arm. */
  aim?: number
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
export function Person({ model, rim, pose, progress, carrying = false, aim, inHand, children }: PersonProps) {
  const body = useRef<Group>(null)
  const leftArm = useRef<Group>(null)
  const rightArm = useRef<Group>(null)
  const leftLeg = useRef<Group>(null)
  const rightLeg = useRef<Group>(null)

  useFrame(({ clock }, delta) => {
    if (!body.current || !leftArm.current || !rightArm.current || !leftLeg.current || !rightLeg.current) return
    const time = prefersReducedMotion() ? 0 : clock.elapsedTime

    // Where this pose wants each joint. Arms swing forward when positive and
    // lift sideways with `spread`.
    let height = Math.sin(time * 2.4) * 0.004
    let tilt = 0
    let stride = 0
    let leftSwing = 0.05
    let rightSwing = 0.05
    let spread = 0.18
    if (pose === 'walk') {
      stride = Math.sin(progress.current * Math.PI * 3) * 0.85
      height = Math.abs(stride) * 0.025
      leftSwing = -stride
      rightSwing = stride
    } else if (pose === 'ride') {
      tilt = Math.sin(time * 16) * 0.09
      spread = 1.35 + Math.sin(time * 16) * 0.25
    } else if (pose === 'cheer') {
      height = Math.abs(Math.sin(time * 7)) * 0.07
      leftSwing = rightSwing = Math.PI
      spread = -0.35
    } else if (pose === 'caught') {
      tilt = Math.sin(time * 30) * 0.025
      leftSwing = rightSwing = Math.PI
      spread = -0.45
    }
    if (carrying) {
      leftSwing = rightSwing = Math.PI
      spread = 0.12
    }
    const aiming = aim !== undefined && pose !== 'cheer'

    // Ease toward the targets, so changing pose never snaps.
    const ease = (from: number, to: number) => MathUtils.damp(from, to, 22, Math.min(delta, 0.05))
    body.current.position.y = ease(body.current.position.y, height)
    body.current.rotation.z = ease(body.current.rotation.z, tilt)
    leftLeg.current.rotation.x = ease(leftLeg.current.rotation.x, -stride)
    rightLeg.current.rotation.x = ease(rightLeg.current.rotation.x, stride)
    leftArm.current.rotation.x = ease(leftArm.current.rotation.x, -leftSwing)
    leftArm.current.rotation.z = ease(leftArm.current.rotation.z, spread)
    rightArm.current.rotation.x = ease(rightArm.current.rotation.x, aiming ? -Math.PI / 2 - aim : -rightSwing)
    rightArm.current.rotation.z = ease(rightArm.current.rotation.z, aiming ? 0 : -spread)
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
      <group position={[0, HEAD_Y, 0]}>
        <Model geometry={model.head} rim={rim} />
      </group>
      {children}
    </group>
  )
}
