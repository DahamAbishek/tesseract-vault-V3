import { Html, Line } from '@react-three/drei'
import type { Vector3Tuple } from 'three'
import type { Coordinate, Direction } from '../engine/types'
import { DIRECTION_VECTOR } from '../engine/matrix'
import { PALETTE, ROOM_SIZE, coordToWorld, faceTransform } from './vaultLayout'

interface ExitMarkerProps {
  position: Coordinate
  face: Direction
}

const H = ROOM_SIZE / 2
const FRAME: Vector3Tuple[] = [[-H, -H, 0], [H, -H, 0], [H, H, 0], [-H, H, 0], [-H, -H, 0]]
/** Distance from the room's center to the frame, just outside the wall. */
const FRAME_OFFSET = H + 0.08
const LABEL_OFFSET = 0.3

/**
 * The Entrance/Exit: a solid outline and label just outside the shell.
 * It belongs to the outer shell, so it stays put when rooms turn (GDD sec 5).
 */
export function ExitMarker({ position, face }: ExitMarkerProps) {
  const [cx, cy, cz] = coordToWorld(position)
  const [dx, dy, dz] = DIRECTION_VECTOR[face]

  return (
    <group position={[cx + dx * FRAME_OFFSET, cy + dy * FRAME_OFFSET, cz + dz * FRAME_OFFSET]}>
      <group rotation={faceTransform(face).rotation}>
        <Line points={FRAME} color={PALETTE.highlight} lineWidth={3} toneMapped={false} />
      </group>
      <Html center position={[dx * LABEL_OFFSET, dy * LABEL_OFFSET, dz * LABEL_OFFSET]} zIndexRange={[0, 0]}>
        <div className="exit-label">Exit</div>
      </Html>
    </group>
  )
}
