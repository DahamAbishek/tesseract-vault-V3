import { ExtrudeGeometry, Path, Shape, Vector2 } from 'three'
import type { Direction, FaceType } from '../state/types'
import { PALETTE, PANEL_THICKNESS, ROOM_SIZE, faceTransform } from './vaultLayout'

/** Side length of the square doorway cut into a door panel. */
const DOORWAY = 0.46

const squareCorners = (size: number): Vector2[] => {
  const h = size / 2
  return [new Vector2(-h, -h), new Vector2(h, -h), new Vector2(h, h), new Vector2(-h, h)]
}

/**
 * The door frame: a flat square ring around a centered square doorway.
 *
 * One seamless piece on purpose. It looks identical after any quarter turn,
 * so a frame carried by a turning layer matches the one the next state draws
 * in its place. Separate bars would show their see-through seams jumping.
 * Shared by every door; it lives as long as the app, so it's never disposed.
 */
const DOOR_FRAME = (() => {
  const depth = PANEL_THICKNESS * 1.5
  const shape = new Shape().setFromPoints(squareCorners(ROOM_SIZE))
  shape.holes.push(new Path().setFromPoints(squareCorners(DOORWAY)))
  return new ExtrudeGeometry(shape, { depth, bevelEnabled: false }).translate(0, 0, -depth / 2)
})()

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
 * - Door: a square frame around a real opening. Doors differ from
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

/** Frame around a centered doorway: rooms rotate, so no face has a fixed "down". */
function DoorFrame() {
  return (
    <mesh geometry={DOOR_FRAME} dispose={null}>
      <meshStandardMaterial
        color={PALETTE.doorFrame}
        roughness={0.45}
        metalness={0.6}
        transparent
        opacity={0.85}
        depthWrite={false}
      />
    </mesh>
  )
}
