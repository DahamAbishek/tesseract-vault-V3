import { useEffect, useMemo, useRef } from 'react'
import { useFrame } from '@react-three/fiber'
import { Color, DoubleSide, MathUtils, ShaderMaterial } from 'three'
import type { Mesh, PlaneGeometry } from 'three'
import type { Coordinate } from '../engine/types'
import { FLOOR_OFFSET, coordToWorld } from './vaultLayout'

const vertexShader = /* glsl */ `
  varying vec2 vUv;
  void main() {
    vUv = uv;
    gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
  }
`

// Diagonal hazard stripes, so a watched room doesn't depend on color alone.
const fragmentShader = /* glsl */ `
  uniform vec3 uColor;
  uniform float uOpacity;
  varying vec2 vUv;
  void main() {
    vec2 fromCenter = abs(vUv - 0.5);
    float edge = smoothstep(0.455, 0.47, max(fromCenter.x, fromCenter.y));
    float stripe = smoothstep(0.42, 0.5, abs(fract((vUv.x + vUv.y) * 4.0) - 0.5) * 2.0);
    gl_FragColor = vec4(uColor, uOpacity * max(mix(0.18, 0.62, stripe), edge));
    #include <colorspace_fragment>
  }
`

const createMaterial = () =>
  new ShaderMaterial({
    uniforms: { uColor: { value: new Color() }, uOpacity: { value: 0 } },
    vertexShader,
    fragmentShader,
    transparent: true,
    depthWrite: false,
    side: DoubleSide,
  })

interface FloorMarkProps {
  cell: Coordinate
  /** Guard state color to mark the room with, or null for no mark. */
  color: string | null
}

/**
 * Stripes on the floor of a room that a guard can see. It stays with the
 * grid cell instead of riding a turning layer, and fades in and out.
 */
export function FloorMark({ cell, color }: FloorMarkProps) {
  const mesh = useRef<Mesh<PlaneGeometry, ShaderMaterial>>(null)
  const material = useMemo(() => createMaterial(), [])
  useEffect(() => () => material.dispose(), [material])
  const [x, y, z] = coordToWorld(cell)

  useFrame((_, delta) => {
    if (!mesh.current) return
    const { uColor, uOpacity } = mesh.current.material.uniforms
    // Keep the old color while fading out.
    if (color) uColor.value.set(color)
    uOpacity.value = MathUtils.damp(uOpacity.value, color ? 1 : 0, 12, delta)
    mesh.current.visible = uOpacity.value > 0.01
  })

  return (
    <mesh
      ref={mesh}
      material={material}
      position={[x, y - FLOOR_OFFSET + 0.012, z]}
      rotation={[-Math.PI / 2, 0, 0]}
      renderOrder={3}
    >
      <planeGeometry args={[0.92, 0.92]} />
    </mesh>
  )
}
