import { BufferGeometry, Color, Euler, Float32BufferAttribute, Matrix4, Quaternion, Vector3 } from 'three'
import type { Vector3Tuple } from 'three'
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js'

/** One solid-colored piece of a model. */
export interface Shape {
  geometry: BufferGeometry
  color: string
  /** 0 = matte (the default), 1 = polished metal. */
  shine?: number
  position?: Vector3Tuple
  rotation?: Vector3Tuple
  scale?: Vector3Tuple
}

/**
 * Merges shapes into one geometry with the color and shine stored per
 * vertex. A character has about 30 pieces and a level has several, so
 * drawing each piece separately would cost hundreds of draw calls a frame.
 *
 * Call it once, at module level: the result is shared by everyone who looks
 * the same and is never disposed.
 */
export function buildModel(shapes: Shape[]): BufferGeometry {
  const pieces = shapes.map(({ geometry, color, shine = 0, position = [0, 0, 0], rotation = [0, 0, 0], scale = [1, 1, 1] }) => {
    const source = geometry.index ? geometry.toNonIndexed() : geometry
    const piece = new BufferGeometry()
    piece.setAttribute('position', source.getAttribute('position').clone())
    piece.setAttribute('normal', source.getAttribute('normal').clone())

    const { r, g, b } = new Color(color)
    const count = piece.getAttribute('position').count
    piece.setAttribute('color', new Float32BufferAttribute(Array.from({ length: count }, () => [r, g, b]).flat(), 3))
    piece.setAttribute('shine', new Float32BufferAttribute(new Array<number>(count).fill(shine), 1))

    const turn = new Quaternion().setFromEuler(new Euler(...rotation))
    return piece.applyMatrix4(new Matrix4().compose(new Vector3(...position), turn, new Vector3(...scale)))
  })
  return mergeGeometries(pieces)
}
