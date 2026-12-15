import type { Coordinate } from '../state/types'
import { PALETTE, coordToWorld } from './vaultLayout'

/** The goal item: a pale diamond, drawn through walls so it can be found. */
export function ObjectiveMarker({ position }: { position: Coordinate }) {
  return (
    <mesh position={coordToWorld(position)} renderOrder={9}>
      <octahedronGeometry args={[0.14]} />
      <meshBasicMaterial color={PALETTE.highlight} toneMapped={false} depthTest={false} transparent />
    </mesh>
  )
}
