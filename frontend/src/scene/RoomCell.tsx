import type { Vector3Tuple } from 'three'
import type { Direction, Room } from '../state/useVaultStore'
import { RoomFace } from './RoomFace'
import { ROOM_LIGHT } from './vaultLayout'

interface RoomCellProps {
  room: Room
  /** World-space center of this cell (from vaultLayout.coordToWorld). */
  position: Vector3Tuple
}

/**
 * One room-cell: its 6 faces plus a single warm practical light.
 *
 * Lighting follows GDD sec 3: one point light per room with real
 * (inverse-square) falloff, kept short-range so each room reads as its own
 * pool of light. That reinforces the cell structure the mechanic is built
 * on. Shadows stay off: 27 shadow-casting point lights would cost far more
 * than they add here.
 */
export function RoomCell({ room, position }: RoomCellProps) {
  const light = ROOM_LIGHT[room.room_type]

  return (
    <group position={position}>
      {(Object.entries(room.faces) as [Direction, Room['faces'][Direction]][]).map(
        ([direction, type]) => (
          <RoomFace key={direction} direction={direction} type={type} />
        ),
      )}
      <pointLight
        color={light.color}
        intensity={light.intensity}
        distance={1.4}
        decay={2}
      />
    </group>
  )
}
