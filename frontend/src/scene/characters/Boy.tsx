import type { RefObject } from 'react'
import { BoxGeometry, ConeGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Vector3Tuple } from 'three'
import { GoldBar } from './Gold'
import { Key } from './Key'
import { Person } from './Person'
import type { Pose } from './Person'
import { buildPerson } from './personModel'

const HAIR = '#54321d'

/** Tufts of messy hair on top of the head: position, rotation. */
const TUFTS: [Vector3Tuple, Vector3Tuple][] = [
  [[-0.07, 0.1, 0.08], [1, 0, 0.5]],
  [[0, 0.12, 0.09], [1.1, 0, 0]],
  [[0.07, 0.1, 0.08], [1, 0, -0.5]],
  [[0.02, 0.15, 0], [0.2, 0, -0.4]],
  [[-0.05, 0.14, -0.04], [-0.4, 0, 0.5]],
]

const BOY = buildPerson({
  skin: '#f2bd93',
  top: '#2fa58d',
  legs: '#41618c',
  shoes: '#f1f1ee',
  torso: [
    // Hood bunched at the neck, then the backpack and its pocket.
    { geometry: new TorusGeometry(0.065, 0.026, 10, 20), color: '#278a76', position: [0, 0.355, -0.02], rotation: [Math.PI / 2 - 0.25, 0, 0] },
    { geometry: new SphereGeometry(0.085, 18, 14), color: '#9a6238', position: [0, 0.275, -0.11], scale: [1, 1.15, 0.6] },
    { geometry: new BoxGeometry(0.08, 0.05, 0.02), color: '#7a4a28', position: [0, 0.255, -0.155] },
  ],
  head: [
    // Hair covers the top half of the head, tipped back off the face.
    { geometry: new SphereGeometry(0.139, 28, 14, 0, Math.PI * 2, 0, Math.PI / 2), color: HAIR, rotation: [-0.35, 0, 0] },
    ...TUFTS.map(([position, rotation]) => ({ geometry: new ConeGeometry(0.036, 0.085, 10), color: HAIR, position, rotation })),
    // Smile: half a thin ring.
    { geometry: new TorusGeometry(0.026, 0.0055, 8, 14, Math.PI), color: '#9c4a3c', position: [0, -0.034, 0.115], rotation: [0.25, 0, Math.PI] },
  ],
})

interface BoyProps {
  pose: Pose
  progress: RefObject<number>
  hasGold: boolean
  hasKey: boolean
}

/** The player: a boy in a teal hoodie with a backpack. He carries the key in his hand and the gold overhead. */
export function Boy({ pose, progress, hasGold, hasKey }: BoyProps) {
  const key = hasKey && !hasGold && (
    <group rotation={[Math.PI / 2, 0, 0]} scale={0.55}>
      <Key />
    </group>
  )

  return (
    <Person model={BOY} pose={pose} progress={progress} carrying={hasGold} inHand={key}>
      {hasGold && (
        <group position={[0, 0.645, 0.01]} rotation={[0, Math.PI / 2, 0]}>
          <GoldBar />
        </group>
      )}
    </Person>
  )
}
