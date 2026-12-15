import type { Camera, Object3D } from 'three'

/** The parts of Three's render list entries that the sort needs. */
interface RenderItem {
  id: number
  groupOrder: number
  renderOrder: number
  object: Object3D
}

/** Room geometry sits on a 0.001 grid, so this strips rotation rounding errors without moving anything. */
const snap = (value: number) => Math.round(value * 1000) / 1000

/**
 * Back-to-front sort for transparent objects whose result depends only on
 * where things are.
 *
 * Seen along the diagonal, many of the see-through panels are exactly as
 * deep as each other. Three's default sort breaks those ties by object id,
 * so when a turned layer is replaced by the next state's rooms, overlapping
 * panels blend in a different order and the door frames flicker. Sorting on
 * position alone gives the same order on both sides of that swap.
 */
export function createTransparentSort(camera: Camera) {
  const position = (item: RenderItem) => {
    const m = item.object.matrixWorld.elements
    return [snap(m[12]), snap(m[13]), snap(m[14])] as const
  }

  return (a: RenderItem, b: RenderItem): number => {
    if (a.groupOrder !== b.groupOrder) return a.groupOrder - b.groupOrder
    if (a.renderOrder !== b.renderOrder) return a.renderOrder - b.renderOrder

    const [ax, ay, az] = position(a)
    const [bx, by, bz] = position(b)
    // View-space depth: more negative is farther away, and farther goes first.
    const v = camera.matrixWorldInverse.elements
    const depth = v[2] * ax + v[6] * ay + v[10] * az - (v[2] * bx + v[6] * by + v[10] * bz)
    if (Math.abs(depth) > 1e-6) return depth

    return ax - bx || ay - by || az - bz || a.id - b.id
  }
}
