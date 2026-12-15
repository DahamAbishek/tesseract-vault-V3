import { useLayoutEffect, useMemo, useRef } from 'react'
import type { ReactNode, RefObject } from 'react'
import { useFrame } from '@react-three/fiber'
import { Vector3 } from 'three'
import type { Group } from 'three'
import type { Coordinate } from '../state/types'
import type { Tween } from '../state/useVaultStore'
import { DIRECTION_VECTOR, coordToWorld, isInLayer } from './vaultLayout'

const easeInOut = (t: number) => (t < 0.5 ? 4 * t ** 3 : 1 - (2 - 2 * t) ** 3 / 2)

interface TurnMotionProps {
  tween: Tween | null
  /** 0..1 through the current tween. Shared, so everything stays in step. */
  progress: RefObject<number>
  /** Cell the children are in right now. */
  cell: Coordinate
  /** Cell they are walking to in this tween, if any. */
  destination?: Coordinate
  children: ReactNode
}

/**
 * Carries its children through the current tween, on top of wherever the
 * state already draws them:
 * - in a turning layer, it swings them 90° around that layer's axis;
 * - with a destination, it slides them there.
 *
 * It never decides where anything ends up. Both end points are states the
 * backend sent, and the motion only fills in the frames between them.
 */
export function TurnMotion({ tween, progress, cell, destination, children }: TurnMotionProps) {
  const group = useRef<Group>(null)

  // A new tween (or none) means the state underneath has just moved on, so
  // the offset has to go in the same commit or it would be applied twice.
  useLayoutEffect(() => {
    group.current?.position.set(0, 0, 0)
    group.current?.quaternion.identity()
  }, [tween])

  const motion = useMemo(() => {
    if (tween?.kind === 'rotate') {
      const { axis, layer_index, clockwise } = tween.move
      if (!isInLayer(cell, axis, layer_index)) return null
      // Same convention as matrix.py: clockwise = +90° by the right-hand
      // rule. The vault is centered on the origin, so every axis runs
      // through it and no pivot offset is needed.
      return {
        kind: 'swing' as const,
        axis: new Vector3(...DIRECTION_VECTOR[`+${axis}`]),
        angle: clockwise ? Math.PI / 2 : -Math.PI / 2,
      }
    }
    if (tween && destination) {
      const from = new Vector3(...coordToWorld(cell))
      return { kind: 'slide' as const, offset: new Vector3(...coordToWorld(destination)).sub(from) }
    }
    return null
  }, [tween, cell, destination])

  useFrame(() => {
    if (!group.current || !motion) return
    const t = easeInOut(progress.current)
    if (motion.kind === 'swing') group.current.quaternion.setFromAxisAngle(motion.axis, motion.angle * t)
    else group.current.position.copy(motion.offset).multiplyScalar(t)
    // Runs before other frame callbacks, which may read the pose set here.
  }, -1)

  return <group ref={group}>{children}</group>
}
