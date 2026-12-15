import type { RefObject } from 'react'
import { AdditiveBlending, BoxGeometry, CapsuleGeometry, CylinderGeometry, DoubleSide, SphereGeometry } from 'three'
import { Model } from './Model'
import { buildModel } from './buildModel'
import { Person } from './Person'
import type { Pose } from './Person'
import { buildPerson } from './personModel'

const NAVY = '#2c4272'
const DARK = '#161a24'
const BRASS = '#d9b45a'
const BEAM_LENGTH = 0.42

const OFFICER = buildPerson({
  skin: '#dba57e',
  top: NAVY,
  legs: '#202e50',
  shoes: DARK,
  torso: [
    // Belt, buckle, chest badge.
    { geometry: new CylinderGeometry(0.096, 0.096, 0.026, 24), color: DARK, position: [0, 0.222, 0], scale: [1, 1, 0.84] },
    { geometry: new BoxGeometry(0.034, 0.026, 0.01), color: BRASS, shine: 0.6, position: [0, 0.222, 0.082] },
    { geometry: new CylinderGeometry(0.018, 0.018, 0.012, 5), color: BRASS, shine: 0.6, position: [0.042, 0.312, 0.07], rotation: [Math.PI / 2, 0, 0] },
  ],
  head: [
    // Peaked cap: band, crown, domed top, visor, badge.
    { geometry: new CylinderGeometry(0.134, 0.134, 0.034, 28), color: DARK, position: [0, 0.074, 0] },
    { geometry: new CylinderGeometry(0.165, 0.134, 0.056, 28), color: NAVY, position: [0, 0.118, -0.004] },
    { geometry: new SphereGeometry(0.165, 28, 12), color: NAVY, position: [0, 0.146, -0.006], scale: [1, 0.2, 1] },
    { geometry: new SphereGeometry(0.1, 20, 12), color: DARK, shine: 0.5, position: [0, 0.07, 0.115], rotation: [0.18, 0, 0], scale: [1, 0.12, 0.7] },
    { geometry: new CylinderGeometry(0.024, 0.024, 0.012, 6), color: BRASS, shine: 0.6, position: [0, 0.122, 0.148], rotation: [Math.PI / 2 - 0.4, 0, 0] },
    // Moustache.
    { geometry: new CapsuleGeometry(0.011, 0.05, 6, 10), color: '#3a2a20', position: [0, -0.036, 0.122], rotation: [0, 0, Math.PI / 2] },
  ],
})

const FLASHLIGHT = buildModel([
  { geometry: new CylinderGeometry(0.016, 0.024, 0.08, 14), color: '#4b505c', shine: 0.4, position: [0, -0.03, 0] },
])

interface PoliceOfficerProps {
  pose: Pose
  progress: RefObject<number>
  /** Detection state color, used for the rim light and flashlight beam (GDD sec 3). */
  accent: string
  /** Up/down angle of the flashlight in radians; 0 is straight ahead. */
  aim: number
}

/** A guard: navy uniform, peaked cap, and a flashlight pointing where they look. */
export function PoliceOfficer({ pose, progress, accent, aim }: PoliceOfficerProps) {
  return (
    <Person
      model={OFFICER}
      rim={accent}
      pose={pose}
      progress={progress}
      aim={aim}
      inHand={<Flashlight color={accent} />}
    />
  )
}

/**
 * Points along the arm (-y). The beam shows which way a guard is looking.
 * What they can actually see is the backend's call, so it ends at about the
 * room's edge instead of suggesting how far that is.
 */
function Flashlight({ color }: { color: string }) {
  return (
    <>
      <Model geometry={FLASHLIGHT} />
      <mesh position={[0, -0.07 - BEAM_LENGTH / 2, 0]} renderOrder={6}>
        <cylinderGeometry args={[0.022, 0.15, BEAM_LENGTH, 28, 1, true]} />
        <meshBasicMaterial
          color={color}
          toneMapped={false}
          transparent
          opacity={0.3}
          blending={AdditiveBlending}
          depthWrite={false}
          side={DoubleSide}
        />
      </mesh>
    </>
  )
}
