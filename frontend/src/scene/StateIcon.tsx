import type { DetectionState } from '../engine/types'

/**
 * Symbols above people's heads. Unlit, not tone-mapped, and drawn on top of
 * everything, so they keep their exact color and stay visible everywhere.
 */
function IconMaterial({ color }: { color: string }) {
  return <meshBasicMaterial color={color} toneMapped={false} depthTest={false} transparent />
}

/**
 * One distinct shape per detection state, so the state never depends on
 * color alone (GDD sec 3):
 *   unaware -> ring, suspicious -> triangle, alerted -> exclamation mark.
 */
export function StateIcon({ state, color }: { state: DetectionState; color: string }) {
  switch (state) {
    case 'unaware':
      return (
        <mesh renderOrder={10}>
          <ringGeometry args={[0.045, 0.072, 32]} />
          <IconMaterial color={color} />
        </mesh>
      )
    case 'suspicious':
      // A 3-segment circle is a triangle. Rotating it by 90° puts one point up.
      return (
        <mesh renderOrder={10} rotation={[0, 0, Math.PI / 2]}>
          <circleGeometry args={[0.11, 3]} />
          <IconMaterial color={color} />
        </mesh>
      )
    case 'alerted':
      return (
        <group>
          <mesh renderOrder={10} position={[0, 0.035, 0]}>
            <planeGeometry args={[0.05, 0.14]} />
            <IconMaterial color={color} />
          </mesh>
          <mesh renderOrder={10} position={[0, -0.075, 0]}>
            <circleGeometry args={[0.03, 16]} />
            <IconMaterial color={color} />
          </mesh>
        </group>
      )
  }
}

/** Marks a room the player can't enter. */
export function PadlockIcon({ color }: { color: string }) {
  return (
    <group>
      <mesh renderOrder={2} position={[0, -0.05, 0]}>
        <planeGeometry args={[0.24, 0.18]} />
        <IconMaterial color={color} />
      </mesh>
      <mesh renderOrder={2} position={[0, 0.04, 0]}>
        <ringGeometry args={[0.055, 0.085, 24, 1, 0, Math.PI]} />
        <IconMaterial color={color} />
      </mesh>
      <mesh renderOrder={2} position={[0, -0.05, 0.001]}>
        <circleGeometry args={[0.03, 16]} />
        <IconMaterial color="#23262d" />
      </mesh>
    </group>
  )
}

/** Points down at the player. Takes the color of a guard who can see them. */
export function PlayerIcon({ color }: { color: string }) {
  return (
    <mesh renderOrder={10} rotation={[0, 0, -Math.PI / 2]}>
      <circleGeometry args={[0.1, 3]} />
      <IconMaterial color={color} />
    </mesh>
  )
}
