import { useRef } from 'react'
import type { RefObject } from 'react'
import { useFrame } from '@react-three/fiber'
import { BoxGeometry, CapsuleGeometry, ConeGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Group, Vector3Tuple } from 'three'
import { prefersReducedMotion } from '../../motion'
import type { Shape } from './buildModel'
import { GoldBar } from './Gold'
import { Key } from './Key'
import { Person } from './Person'
import type { Pose } from './Person'
import { buildHead, buildPerson } from './personModel'

const SKIN = '#f2bd93'
const HAIR = '#54321d'

/** Tufts of messy hair on top of the head: position, rotation. */
const TUFTS: [Vector3Tuple, Vector3Tuple][] = [
  [[-0.07, 0.1, 0.08], [1, 0, 0.5]],
  [[0, 0.12, 0.09], [1.1, 0, 0]],
  [[0.07, 0.1, 0.08], [1, 0, -0.5]],
  [[0.02, 0.15, 0], [0.2, 0, -0.4]],
  [[-0.05, 0.14, -0.04], [-0.4, 0, 0.5]],
]

const HAIRDO: Shape[] = [
  // Hair covers the top half of the head, tipped back off the face.
  { geometry: new SphereGeometry(0.139, 28, 14, 0, Math.PI * 2, 0, Math.PI / 2), color: HAIR, rotation: [-0.35, 0, 0] },
  ...TUFTS.map(([position, rotation]) => ({ geometry: new ConeGeometry(0.036, 0.085, 10), color: HAIR, position, rotation })),
]

const BOY = buildPerson({
  skin: SKIN,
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
    ...HAIRDO,
    // Smile: half a thin ring.
    { geometry: new TorusGeometry(0.026, 0.0055, 8, 14, Math.PI), color: '#9c4a3c', position: [0, -0.034, 0.115], rotation: [0.25, 0, Math.PI] },
  ],
})

/** The same boy with a shocked face: wide eyes, raised eyebrows and a round open mouth. */
const SHOCKED_BOY = {
  ...BOY,
  head: buildHead(
    SKIN,
    [
      ...HAIRDO,
      ...[-1, 1].map((side) => ({
        geometry: new CapsuleGeometry(0.007, 0.034, 6, 10),
        color: HAIR,
        position: [side * 0.052, 0.066, 0.118] as Vector3Tuple,
        rotation: [0, 0, Math.PI / 2 + side * 0.3] as Vector3Tuple,
      })),
      { geometry: new SphereGeometry(0.026, 18, 14), color: '#5e1f1c', position: [0, -0.056, 0.112], scale: [0.85, 1.2, 0.5] },
    ],
    'wide',
  ),
}

/** Height of the gold when he carries it overhead. */
const HELD_Y = 0.645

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

  const caught = pose === 'startled' || pose === 'caught'

  return (
    <>
      <Person model={caught ? SHOCKED_BOY : BOY} pose={pose} progress={progress} carrying={hasGold && !caught} inHand={key}>
        {hasGold && !caught && (
          <group position={[0, HELD_Y, 0.01]} rotation={[0, Math.PI / 2, 0]}>
            <GoldBar />
          </group>
        )}
      </Person>
      {hasGold && caught && <DroppedGold />}
    </>
  )
}

/** The gold falls out of his hands and lands in front of him. */
function DroppedGold() {
  const bar = useRef<Group>(null)
  const speed = useRef(0)

  useFrame((_, delta) => {
    if (!bar.current) return
    const step = Math.min(delta, 0.05)
    speed.current += step * 5
    bar.current.position.y = prefersReducedMotion() ? 0 : Math.max(0, bar.current.position.y - speed.current * step)
    bar.current.position.z = 0.2 * (1 - bar.current.position.y / HELD_Y)
  })

  return (
    <group ref={bar} position={[0, HELD_Y, 0]} rotation={[0, Math.PI / 2, 0]}>
      <GoldBar />
    </group>
  )
}
