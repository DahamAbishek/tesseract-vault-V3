import type { Coordinate, Direction } from '../state/useVaultStore'
import { BODY_CENTER_Y, BODY_LENGTH, BODY_RADIUS, OccupantFrame } from './OccupantFrame'
import { RimShell } from './RimShell'
import { PALETTE } from './vaultLayout'

interface PlayerMarkerProps {
  position: Coordinate
  anchorFace: Direction
}

/**
 * The infiltrator. A neutral off-white body with a neutral rim light. The
 * player deliberately gets no saturated color: saturation is reserved for
 * guard state (GDD sec 3).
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
      </group>
    </OccupantFrame>
  )
}
