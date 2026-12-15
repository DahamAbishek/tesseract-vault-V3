import { useEffect, useState } from 'react'
import type { ColorRepresentation } from 'three'
import { createRimMaterial, updateRimMaterial } from './RimMaterial'

interface RimShellProps {
  /** Capsule radius of the character this shell wraps. */
  radius: number
  /** Capsule mid-section length of the character this shell wraps. */
  length: number
  color: ColorRepresentation
  intensity?: number
  /** Higher = thinner, sharper rim. */
  power?: number
  /** How much larger than the body the shell is (1 = same size). */
  scale?: number
}

/**
 * A slightly enlarged capsule drawn with the fresnel rim material. Place it
 * as a sibling of a character's body mesh, sharing its transform.
 */
export function RimShell({
  radius,
  length,
  color,
  intensity = 1.6,
  power = 2.2,
  scale = 1.12,
}: RimShellProps) {
  // Create the material once (lazy initializer). Later prop changes update
  // its uniforms in place instead of recompiling the shader.
  const [material] = useState(() => createRimMaterial({ color, intensity, power }))

  useEffect(() => {
    updateRimMaterial(material, { color, intensity, power })
  }, [material, color, intensity, power])

  useEffect(() => () => material.dispose(), [material])

  return (
    <mesh scale={scale} material={material} renderOrder={2}>
      <capsuleGeometry args={[radius, length, 8, 16]} />
    </mesh>
  )
}
