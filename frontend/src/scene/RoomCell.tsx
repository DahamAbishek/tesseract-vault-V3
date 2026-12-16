import { useEffect, useMemo, useRef } from 'react'
import { useFrame } from '@react-three/fiber'
import { Billboard } from '@react-three/drei'
import { MathUtils } from 'three'
import type { Group, Mesh, ShaderMaterial, Vector3Tuple } from 'three'
import type { Direction, FaceType, Room } from '../engine/types'
import { RoomFace } from './RoomFace'
import { createRoomMaterial } from './roomMaterial'
import { PadlockIcon } from './StateIcon'
import { ROOM_PITCH } from './vaultLayout'

/** How visible a room is while the view is limited to another floor. */
const GHOST = 0.1
/** High in the room, to clear whatever is locked inside. */
const PADLOCK_Y = 0.3

interface RoomCellProps {
  room: Room
  /** World-space center of this cell (from vaultLayout.coordToWorld). */
  position: Vector3Tuple
  /** Faces whose door leads into the next room right now. */
  openFaces: ReadonlySet<Direction>
  /** Color of the padlock on it, or null if the player can go in. */
  padlock: string | null
  /** Faded out, because the view is limited to another floor. */
  ghost: boolean
}

/** One room-cell: its 6 faces, plus a padlock if it can't be entered. */
export function RoomCell({ room, position, openFaces, padlock, ghost }: RoomCellProps) {
  const faces = useRef<Group>(null)
  const material = useMemo(() => createRoomMaterial(ROOM_PITCH), [])
  useEffect(() => () => material.dispose(), [material])

  useFrame((_, delta) => {
    // All the faces share one material.
    const face = faces.current?.children[0] as Mesh<never, ShaderMaterial> | undefined
    if (!face) return
    const presence = face.material.uniforms.uPresence
    presence.value = MathUtils.damp(presence.value, ghost ? GHOST : 1, 10, delta)
  })

  return (
    <group position={position}>
      <group ref={faces}>
        {(Object.entries(room.faces) as [Direction, FaceType][]).map(([direction, type]) => (
          <RoomFace
            key={direction}
            direction={direction}
            type={type}
            open={openFaces.has(direction)}
            material={material}
          />
        ))}
      </group>
      {padlock && !ghost && (
        <Billboard position={[0, PADLOCK_Y, 0]}>
          <PadlockIcon color={padlock} />
        </Billboard>
      )}
    </group>
  )
}
