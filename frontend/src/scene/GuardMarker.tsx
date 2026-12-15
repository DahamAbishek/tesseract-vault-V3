import { Billboard } from '@react-three/drei'
import type { DetectionState, Guard } from '../state/useVaultStore'
import { BODY_CENTER_Y, BODY_HEIGHT, BODY_LENGTH, BODY_RADIUS, OccupantFrame } from './OccupantFrame'
import { RimShell } from './RimShell'
import { PALETTE, STATE_COLOR } from './vaultLayout'

interface GuardMarkerProps {
  guard: Guard
  /**
   * Detection state to display. Purely presentational: no detection logic
   * exists on the client. The value is supplied from outside (preview data
   * for now, the backend later).
   */
  state?: DetectionState
}

/** Gap between the top of the guard's head and its state icon. */
const ICON_GAP = 0.13
/** Uniform scale for the state icon; shapes below are authored at scale 1. */
const ICON_SCALE = 1.7

/**
 * A guard, color-coded by detection state (GDD sec 3 / sec 7):
 * - the state's reserved accent drives the body's emissive glow and its rim light,
 * - a camera-facing icon above the head repeats the state as a SHAPE, so
 *   the state never depends on color alone (color-blind accessibility).
 */
export function GuardMarker({ guard, state = 'unaware' }: GuardMarkerProps) {
  const accent = STATE_COLOR[state]

  return (
    <OccupantFrame position={guard.position} anchorFace={guard.anchor_face}>
      <group position={[0, BODY_CENTER_Y, 0]}>
        <mesh>
          <capsuleGeometry args={[BODY_RADIUS, BODY_LENGTH, 8, 16]} />
          <meshStandardMaterial
            color={PALETTE.guardBody}
            emissive={accent}
            emissiveIntensity={0.9}
            roughness={0.6}
            metalness={0.2}
          />
        </mesh>
        <RimShell radius={BODY_RADIUS} length={BODY_LENGTH} color={accent} intensity={2.2} />

        <Billboard position={[0, BODY_HEIGHT / 2 + ICON_GAP, 0]} scale={ICON_SCALE}>
          <StateIcon state={state} color={accent} />
        </Billboard>
      </group>
    </OccupantFrame>
  )
}

interface StateIconProps {
  state: DetectionState
  color: string
}

/**
 * One distinct shape per state, built from plain geometry (no font loading):
 *   unaware    -> ring
 *   suspicious -> triangle (warning)
 *   alerted    -> exclamation mark
 *
 * Unlit, not tone-mapped, and drawn on top of everything, so the icon keeps
 * its exact accent color and stays visible through walls.
 */
function StateIcon({ state, color }: StateIconProps) {
  const material = (
    <meshBasicMaterial color={color} toneMapped={false} depthTest={false} transparent />
  )

  switch (state) {
    case 'unaware':
      return (
        <mesh renderOrder={10}>
          <ringGeometry args={[0.045, 0.07, 32]} />
          {material}
        </mesh>
      )
    case 'suspicious':
      // A 3-segment circle is a triangle. Rotating it by 90° puts one point up.
      return (
        <mesh renderOrder={10} rotation={[0, 0, Math.PI / 2]}>
          <circleGeometry args={[0.08, 3]} />
          {material}
        </mesh>
      )
    case 'alerted':
      return (
        <group>
          <mesh renderOrder={10} position={[0, 0.025, 0]}>
            <planeGeometry args={[0.035, 0.1]} />
            {material}
          </mesh>
          <mesh renderOrder={10} position={[0, -0.06, 0]}>
            <circleGeometry args={[0.022, 16]} />
            {material}
          </mesh>
        </group>
      )
  }
}
