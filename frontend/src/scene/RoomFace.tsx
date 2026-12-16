import { BoxGeometry, ExtrudeGeometry, Float32BufferAttribute, Path, Shape, Vector2 } from 'three'
import type { BufferGeometry, Material } from 'three'
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js'
import type { Direction, FaceType } from '../engine/types'
import { DOORWAY, PANEL_THICKNESS, ROOM_SIZE, faceTransform } from './vaultLayout'

const squareCorners = (size: number): Vector2[] => {
  const h = size / 2
  return [new Vector2(-h, -h), new Vector2(h, -h), new Vector2(h, h), new Vector2(-h, h)]
}

/** A flat square ring, as one piece so no seams show through it. */
function ring(outer: number, inner: number, depth: number): BufferGeometry {
  const shape = new Shape().setFromPoints(squareCorners(outer))
  shape.holes.push(new Path().setFromPoints(squareCorners(inner)))
  return new ExtrudeGeometry(shape, { depth, bevelEnabled: false }).translate(0, 0, -depth / 2)
}

/** Tags geometry with what it is, for the shader in roomMaterial.ts. */
function part(kind: 'wall' | 'frame' | 'shutter', geometry: BufferGeometry): BufferGeometry {
  const plain = geometry.index ? geometry.toNonIndexed() : geometry
  const value = { wall: 0, frame: 1, shutter: 2 }[kind]
  const count = plain.getAttribute('position').count
  return plain.setAttribute('part', new Float32BufferAttribute(new Array<number>(count).fill(value), 1))
}

const FRAME_SIZE = DOORWAY + 0.11

// Shared by every room for as long as the app runs, so never disposed.
const WALL = part('wall', new BoxGeometry(ROOM_SIZE, ROOM_SIZE, PANEL_THICKNESS))
const OPEN_DOOR = mergeGeometries([
  part('wall', ring(ROOM_SIZE, FRAME_SIZE, PANEL_THICKNESS)),
  part('frame', ring(FRAME_SIZE, DOORWAY, PANEL_THICKNESS * 1.6)),
])
const SHUT_DOOR = mergeGeometries([
  OPEN_DOOR,
  part('shutter', new BoxGeometry(DOORWAY, DOORWAY, PANEL_THICKNESS * 0.6)),
])

interface RoomFaceProps {
  direction: Direction
  type: FaceType
  /** For a door: it lines up with one next door, as decided by the engine. */
  open: boolean
  material: Material
}

/**
 * One of a room's 6 faces. The three kinds differ in shape, not just color:
 * - wall: a plain panel;
 * - open door: a pale frame around a real opening;
 * - shut door (a wall or nothing on the other side): the same frame, closed
 *   by a dark shutter with a cross on it.
 */
export function RoomFace({ direction, type, open, material }: RoomFaceProps) {
  const { position, rotation } = faceTransform(direction)
  const geometry = type === 'wall' ? WALL : open ? OPEN_DOOR : SHUT_DOOR
  return <mesh geometry={geometry} material={material} position={position} rotation={rotation} dispose={null} />
}
