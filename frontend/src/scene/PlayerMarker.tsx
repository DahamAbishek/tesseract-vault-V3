import { Billboard } from '@react-three/drei'
import type { Coordinate, Direction } from '../state/types'
import { BODY_CENTER_Y, BODY_HEIGHT, BODY_LENGTH, BODY_RADIUS, OccupantFrame } from './OccupantFrame'
import { RimShell } from './RimShell'
import { PALETTE } from './vaultLayout'

interface PlayerMarkerProps {
  position: Coordinate
  anchorFace: Direction
}

/**
 * The infiltrator. A neutral off-white body with a neutral rim light. The
 * player deliberately gets no saturated color: saturation is reserved for
 * guard state (GDD sec 3). A downward pointer above the head, drawn through
 * walls, keeps the player findable deep inside the vault.
 */
export function PlayerMarker({ position, anchorFace }: PlayerMarkerProps) {
  return (
    <OccupantFrame position={position} anchorFace={anchorFace}>
      <group position={[0, BODY_CENTER_Y, 0]}>
        <mesh>
          <capsuleGeometry args={[BODY_RADIUS, BODY_LENGTH, 8, 16]} />
          <meshStandardMaterial color={PALETTE.player} roughness={0.5} metalness={0.1} />
        </mesh>
        <RimShell radius={BODY_RADIUS} length={BODY_LENGTH} color="#ffffff" intensity={1.3} />
        <Billboard position={[0, BODY_HEIGHT / 2 + 0.14, 0]}>
          {/* A 3-segment circle is a triangle; -90° puts one point down. */}
          <mesh renderOrder={10} rotation={[0, 0, -Math.PI / 2]}>
            <circleGeometry args={[0.15, 3]} />
            <meshBasicMaterial color="#ffffff" toneMapped={false} depthTest={false} transparent />
          </mesh>
        </Billboard>
      </group>
    </OccupantFrame>
  )
}
