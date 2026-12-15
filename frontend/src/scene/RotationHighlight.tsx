import { useMemo, useRef } from 'react'
import { useFrame } from '@react-three/fiber'
import { Line } from '@react-three/drei'
import type { Line2, LineSegments2 } from 'three-stdlib'
import type { Vector3Tuple } from 'three'
import type { Coordinate } from '../state/useVaultStore'
import { PALETTE, ROOM_SIZE, coordToWorld } from './vaultLayout'

interface RotationHighlightProps {
  /** Cells to outline. Supplied from outside; nothing here works out which cells a turn affects. */
  cells: Coordinate[]
}

/** The outline sits just outside the room so it doesn't fight the wall panels. */
const OUTLINE_HALF = ROOM_SIZE / 2 + 0.03
/** Speed of the "marching ants" dash animation, in world units per second. */
const MARCH_SPEED = 0.12

/** The 12 edges of a cube centered at `c`, as 24 points (pairs = segments). */
function cubeEdgePoints([cx, cy, cz]: Vector3Tuple, h: number): Vector3Tuple[] {
  const corners: Vector3Tuple[] = []
  for (const x of [-h, h]) for (const y of [-h, h]) for (const z of [-h, h]) corners.push([cx + x, cy + y, cz + z])
  // Corner index bits: x = 4, y = 2, z = 1. An edge joins two corners that differ in one bit.
  const points: Vector3Tuple[] = []
  for (let a = 0; a < 8; a++) {
    for (const bit of [4, 2, 1]) {
      const b = a | bit
      if (b !== a) points.push(corners[a], corners[b])
    }
  }
  return points
}

/**
 * Dashed "this layer is about to rotate" outline (GDD sec 3). It is told
 * apart from solid world geometry by line STYLE, not just color. The dashes
 * march slowly so the preview reads as pending rather than settled.
 *
 * All highlighted cells share one batched line object (a single draw call).
 * The lines are fat Line2 lines, because native WebGL lines are stuck at
 * 1px on Windows/ANGLE.
 */
export function RotationHighlight({ cells }: RotationHighlightProps) {
  const lineRef = useRef<Line2 | LineSegments2>(null)

  const points = useMemo(
    () => cells.flatMap((cell) => cubeEdgePoints(coordToWorld(cell), OUTLINE_HALF)),
    [cells],
  )

  useFrame((_, delta) => {
    if (lineRef.current) lineRef.current.material.dashOffset -= delta * MARCH_SPEED
  })

  if (points.length === 0) return null

  return (
    <Line
      ref={lineRef}
      points={points}
      segments
      dashed
      dashSize={0.07}
      gapSize={0.05}
      lineWidth={2}
      color={PALETTE.highlight}
      toneMapped={false}
      transparent
      depthWrite={false}
    />
  )
}
