import { useRef } from 'react'
import { useFrame } from '@react-three/fiber'
import { Vector3 } from 'three'
import type { OrbitControls } from 'three-stdlib'
import { easeInOut, prefersReducedMotion } from '../motion'
import type { Coordinate } from '../engine/types'
import { coordToWorld } from './vaultLayout'

/** Seconds to move in, and to move back out. */
const DURATION = 0.9
/** From the player to the close-up camera: the default view's direction, but lower, to see faces under the caps. */
const OFFSET = new Vector3(1, 0.5, 1).setLength(3)
/** Looking a little below them leaves room for the message at the bottom. */
const LOOK_AT = new Vector3(0, -0.4, 0)

interface ArrestCameraProps {
  /** Cell to move in on, or null for the player's own view. */
  cell: Coordinate | null
}

/** Moves the camera in for the arrest, then puts it back exactly where the player had it. */
export function ArrestCamera({ cell }: ArrestCameraProps) {
  /** 0 is the player's own view, 1 the close-up. */
  const closeness = useRef(0)
  const home = useRef({ position: new Vector3(), target: new Vector3() })
  const close = useRef({ position: new Vector3(), target: new Vector3() })

  useFrame((state, delta) => {
    const controls = state.controls as OrbitControls | null
    if (!controls || (!cell && closeness.current === 0)) return

    if (cell) {
      if (closeness.current === 0) {
        home.current.position.copy(state.camera.position)
        home.current.target.copy(controls.target)
      }
      close.current.target.set(...coordToWorld(cell)).add(LOOK_AT)
      close.current.position.copy(close.current.target).add(OFFSET)
    }

    const step = prefersReducedMotion() ? 1 : Math.min(delta, 0.05) / DURATION
    closeness.current = Math.min(1, Math.max(0, closeness.current + (cell ? step : -step)))
    const t = easeInOut(closeness.current)
    state.camera.position.lerpVectors(home.current.position, close.current.position, t)
    controls.target.lerpVectors(home.current.target, close.current.target, t)
    // Dragging would fight the move, so it waits until the view is the player's again.
    controls.enabled = closeness.current === 0
    controls.update()
  })

  return null
}
