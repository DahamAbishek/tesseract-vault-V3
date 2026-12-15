import { useRef } from 'react'
import type { ReactNode } from 'react'
import { useFrame } from '@react-three/fiber'
import { Billboard } from '@react-three/drei'
import { ExtrudeGeometry, Shape, ShapeGeometry, Vector2 } from 'three'
import type { Group, Vector3Tuple } from 'three'
import { prefersReducedMotion } from '../../motion'
import { buildModel } from './buildModel'
import { Model } from './Model'

const BAR_LENGTH = 0.2

/** Ingot: a trapezoid, wider at the base, with softened edges. Lies along z. */
const INGOT = new ExtrudeGeometry(
  new Shape([new Vector2(-0.07, 0), new Vector2(0.07, 0), new Vector2(0.048, 0.05), new Vector2(-0.048, 0.05)]),
  { depth: BAR_LENGTH, bevelSize: 0.007, bevelThickness: 0.007, bevelSegments: 2 },
).translate(0, 0, -BAR_LENGTH / 2)

const bar = (position: Vector3Tuple) => ({ geometry: INGOT, color: '#ffc22e', shine: 0.9, position })
const ONE_BAR = buildModel([bar([0, 0, 0])])
const STACK = buildModel([bar([-0.085, 0, 0]), bar([0.085, 0, 0]), bar([0, 0.06, 0])])
const RIM = '#ffe9a0'

/** Four-pointed twinkle, one unit across from center to tip. */
const STAR = new ShapeGeometry(
  new Shape(
    Array.from({ length: 8 }, (_, i) => {
      const radius = i % 2 === 0 ? 1 : 0.2
      const angle = (i * Math.PI) / 4
      return new Vector2(Math.cos(angle) * radius, Math.sin(angle) * radius)
    }),
  ),
)

const TWINKLES: Vector3Tuple[] = [[0.14, 0.12, 0.08], [-0.15, 0.06, 0.06], [0.03, 0.17, -0.1]]

/** One gold bar, lying along z with its base at the origin. */
export function GoldBar() {
  return <Model geometry={ONE_BAR} rim={RIM} />
}

/** A small stack of gold bars. Base at the origin. */
export const GoldStack = () => <Model geometry={STACK} rim={RIM} />

interface SparklingProps {
  /** Rock from side to side, always facing the default camera, instead of turning all the way round. For flat things. */
  sway?: boolean
  children: ReactNode
}

/** Turns its children slowly and adds twinkles, so things to collect stand out. */
export function Sparkling({ sway = false, children }: SparklingProps) {
  const spinner = useRef<Group>(null)
  const twinkles = useRef<(Group | null)[]>([])

  useFrame(({ clock }) => {
    if (prefersReducedMotion()) return
    const time = clock.elapsedTime
    if (spinner.current) {
      spinner.current.rotation.y = sway ? Math.PI / 4 + Math.sin(time * 1.5) * 0.6 : time * 0.9
      spinner.current.position.y = Math.sin(time * 2) * 0.015
    }
    twinkles.current.forEach((twinkle, i) => {
      // Each star swells, fades, and rests for half its cycle.
      twinkle?.scale.setScalar(Math.max(0.001, Math.sin(time * 2.6 + i * 2.1) * 0.055))
    })
  })

  return (
    <group ref={spinner} rotation-y={sway ? Math.PI / 4 : 0}>
      {children}
      {TWINKLES.map((position, i) => (
        <Billboard key={i} position={position}>
          <group ref={(node) => { twinkles.current[i] = node }} scale={0.04}>
            <mesh geometry={STAR} dispose={null} renderOrder={7}>
              <meshBasicMaterial color="#fffbe6" toneMapped={false} depthTest={false} transparent />
            </mesh>
          </group>
        </Billboard>
      ))}
    </group>
  )
}
