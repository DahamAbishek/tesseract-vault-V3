import type { Direction, FaceType } from '../state/useVaultStore'
import { PALETTE, PANEL_THICKNESS, ROOM_SIZE, faceTransform } from './vaultLayout'

/** Side length of the square doorway cut into a door panel. */
const DOORWAY = 0.46
/** Width of the frame bars around the doorway. */
const BAR = (ROOM_SIZE - DOORWAY) / 2

interface RoomFaceProps {
  direction: Direction
  type: FaceType
}

/**
 * One of a room's 6 faces, drawn exactly as the backend data says.
 *
 * - Wall: a single thin, semi-transparent panel. Translucency is the GDD
 *   sec 12 "cutaway": with opaque walls, the player and guards in inner
 *   cells would be hidden behind the outer shell.
 * - Door: a frame of four bars around a real opening. Doors differ from
 *   walls in SHAPE, not just color, so they stay readable at a glance.
 *
 * Whether a door actually connects to its neighbor is decided by the
 * backend (matrix.get_connections), never here.
 */
export function RoomFace({ direction, type }: RoomFaceProps) {
  const { position, rotation } = faceTransform(direction)

  return (
    <group position={position} rotation={rotation}>
      {type === 'wall' ? <WallPanel /> : <DoorFrame />}
    </group>
  )
}

/** Solid panel in the XY plane (normal +z), centered on the face. */
function WallPanel() {
  return (
    <mesh>
      <boxGeometry args={[ROOM_SIZE, ROOM_SIZE, PANEL_THICKNESS]} />
      <meshStandardMaterial
        color={PALETTE.wall}
        roughness={0.9}
        metalness={0.05}
        transparent
        opacity={0.32}
        depthWrite={false}
      />
    </mesh>
  )
}

/** Four bars around a centered square doorway, in the XY plane. */
function DoorFrame() {
  // A doorway is centered rather than placed at a "bottom" edge: rooms
  // rotate as rigid bodies, so no face has a fixed "down".
  const offset = DOORWAY / 2 + BAR / 2
  const bars: { pos: [number, number]; size: [number, number] }[] = [
    { pos: [0, offset], size: [ROOM_SIZE, BAR] }, // top
    { pos: [0, -offset], size: [ROOM_SIZE, BAR] }, // bottom
    { pos: [-offset, 0], size: [BAR, DOORWAY] }, // left
    { pos: [offset, 0], size: [BAR, DOORWAY] }, // right
  ]

  return (
    <>
      {bars.map(({ pos, size }, i) => (
        <mesh key={i} position={[pos[0], pos[1], 0]}>
          <boxGeometry args={[size[0], size[1], PANEL_THICKNESS * 1.5]} />
          <meshStandardMaterial
            color={PALETTE.doorFrame}
            roughness={0.45}
            metalness={0.6}
            transparent
            opacity={0.85}
            depthWrite={false}
          />
        </mesh>
      ))}
    </>
  )
}
