import { useRef } from 'react'
import { useFrame } from '@react-three/fiber'
import { Line } from '@react-three/drei'
import type { Line2, LineSegments2 } from 'three-stdlib'
import type { Vector3Tuple } from 'three'
import type { Coordinate } from '../engine/types'
import { coordToWorld } from './vaultLayout'

const atEyes = (cell: Coordinate): Vector3Tuple => {
  const [x, y, z] = coordToWorld(cell)
  return [x, y + 0.02, z]
}

/** A dashed line running from a guard's eyes to the player they have spotted. */
export function SightLine({ from, to, color }: { from: Coordinate; to: Coordinate; color: string }) {
  const line = useRef<Line2 | LineSegments2>(null)

  useFrame((_, delta) => {
    if (line.current) line.current.material.dashOffset -= delta * 0.6
  })

  return (
    <Line
      ref={line}
      points={[atEyes(from), atEyes(to)]}
      color={color}
      lineWidth={4}
      dashed
      dashSize={0.1}
      gapSize={0.06}
      toneMapped={false}
      transparent
      depthTest={false}
      renderOrder={9}
    />
  )
}
