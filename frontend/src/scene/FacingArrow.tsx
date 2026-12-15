import { Quaternion, Vector3 } from 'three'
import type { Coordinate, Direction } from '../state/types'
import { DIRECTION_VECTOR, coordToWorld } from './vaultLayout'

interface FacingArrowProps {
  position: Coordinate
  facing: Direction
  color: string
}

const CONE_AXIS = new Vector3(0, 1, 0)
const REACH = 0.3

/**
 * Small cone showing which way a guard is looking. It draws the `facing` the
 * backend reports; what the guard can actually see is decided there too.
 */
export function FacingArrow({ position, facing, color }: FacingArrowProps) {
  const [x, y, z] = coordToWorld(position)
  const dir = new Vector3(...DIRECTION_VECTOR[facing])
  const quaternion = new Quaternion().setFromUnitVectors(CONE_AXIS, dir)

  return (
    <mesh
      position={[x + dir.x * REACH, y + dir.y * REACH, z + dir.z * REACH]}
      quaternion={quaternion}
      renderOrder={9}
    >
      <coneGeometry args={[0.07, 0.16, 12]} />
      <meshBasicMaterial color={color} toneMapped={false} depthTest={false} transparent />
    </mesh>
  )
}
