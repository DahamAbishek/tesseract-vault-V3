import { useRef } from 'react'
import { useFrame } from '@react-three/fiber'
import { CylinderGeometry, DoubleSide, MathUtils } from 'three'
import type { MeshBasicMaterial, Vector3Tuple } from 'three'
import type { Coordinate } from '../engine/types'
import { DOORWAY, PALETTE, ROOM_GAP, coordToWorld } from './vaultLayout'

/**
 * A square tube with open ends, lying along z. (A 4-sided cylinder, turned
 * so its sides are flat; its radius reaches the corners.) Never disposed.
 */
const TUBE = new CylinderGeometry(DOORWAY / Math.SQRT2, DOORWAY / Math.SQRT2, ROOM_GAP, 4, 1, true)
  .rotateY(Math.PI / 4)
  .rotateX(Math.PI / 2)

interface PassageProps {
  from: Coordinate
  to: Coordinate
  /** The player can step through it right now, as decided by the engine. */
  usable: boolean
  /** Hidden while a layer turns, because doors only line up once it stops. */
  hidden: boolean
  /** Faded out, because the view is limited to another floor. */
  ghost: boolean
}

/** A lit passage joining two rooms, so it's plain to see which doors lead somewhere. */
export function Passage({ from, to, usable, hidden, ghost }: PassageProps) {
  const material = useRef<MeshBasicMaterial>(null)
  const a = coordToWorld(from)
  const b = coordToWorld(to)
  const middle = a.map((n, i) => (n + b[i]) / 2) as Vector3Tuple
  const turn: Vector3Tuple = from[0] !== to[0] ? [0, Math.PI / 2, 0] : from[1] !== to[1] ? [Math.PI / 2, 0, 0] : [0, 0, 0]
  const opacity = hidden ? 0 : ghost ? 0.08 : usable ? 0.85 : 0.5

  useFrame((_, delta) => {
    if (material.current) material.current.opacity = MathUtils.damp(material.current.opacity, opacity, 14, delta)
  })

  return (
    // Usable ones draw after the rooms, so nearer rooms never bury them.
    <mesh geometry={TUBE} dispose={null} position={middle} rotation={turn} renderOrder={usable ? 4 : 0}>
      <meshBasicMaterial
        ref={material}
        color={usable ? PALETTE.usable : PALETTE.passage}
        toneMapped={false}
        transparent
        opacity={0}
        depthWrite={false}
        side={DoubleSide}
      />
    </mesh>
  )
}
