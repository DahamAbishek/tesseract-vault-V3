import { useRef } from 'react'
import { useFrame } from '@react-three/fiber'
import { Html } from '@react-three/drei'
import type { Group } from 'three'
import { ROOM_PITCH } from './vaultLayout'

const NAMES = ['Floor 1', 'Floor 2', 'Floor 3']
/** Distance from the vault's center to the labels, just outside its left corner. */
const REACH = ROOM_PITCH * Math.SQRT2 + 1.05

/** Names the three storeys, beside the vault's left corner from wherever the camera is. */
export function FloorLabels({ current }: { current: number }) {
  const labels = useRef<Group>(null)

  useFrame(({ camera }) => {
    const { x, z } = camera.position
    const distance = Math.hypot(x, z) || 1
    labels.current?.position.set((-z / distance) * REACH, 0, (x / distance) * REACH)
  })

  return (
    <group ref={labels}>
      {NAMES.map((name, y) => (
        <Html key={name} center position={[0, (y - 1) * ROOM_PITCH, 0]} zIndexRange={[0, 0]}>
          <div className="floor-label" data-current={y === current}>
            {name}
          </div>
        </Html>
      ))}
    </group>
  )
}
