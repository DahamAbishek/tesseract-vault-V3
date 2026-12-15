import type { BufferGeometry } from 'three'
import { Color, ShaderMaterial } from 'three'

/**
 * Characters draw after every wall and door (which don't write depth), so
 * they are never tinted or hidden by the vault. They do write depth
 * themselves, so an arm still passes correctly in front of a body.
 */
const CHARACTER_ORDER = 5

const DEFAULT_RIM = '#6d7480'

const vertexShader = /* glsl */ `
  attribute vec3 color;
  attribute float shine;
  varying vec3 vColor;
  varying float vShine;
  varying vec3 vNormal;
  varying vec3 vView;
  void main() {
    vec4 viewPosition = modelViewMatrix * vec4(position, 1.0);
    vColor = color;
    vShine = shine;
    vNormal = normalMatrix * normal;
    vView = -viewPosition.xyz;
    gl_Position = projectionMatrix * viewPosition;
  }
`

const fragmentShader = /* glsl */ `
  uniform vec3 uRim;
  varying vec3 vColor;
  varying float vShine;
  varying vec3 vNormal;
  varying vec3 vView;
  // Fixed to the camera, up and to the left.
  const vec3 KEY = vec3(-0.424, 0.707, 0.566);

  void main() {
    vec3 n = normalize(vNormal);
    vec3 v = normalize(vView);
    // Two soft-edged tones read as "cartoon" without looking flat.
    float lit = smoothstep(0.3, 0.62, dot(n, KEY) * 0.5 + 0.5);
    vec3 color = vColor * mix(0.5, 1.0, lit);
    color += vShine * vec3(1.0, 0.93, 0.75) * pow(max(dot(reflect(-KEY, n), v), 0.0), 16.0);
    color += uRim * pow(1.0 - max(dot(n, v), 0.0), 3.0);
    gl_FragColor = vec4(color, 1.0);
    #include <colorspace_fragment>
  }
`

/** One material per rim color. There are only a handful, so they are kept for good. */
const materials = new Map<string, ShaderMaterial>()

function materialFor(rim: string): ShaderMaterial {
  let material = materials.get(rim)
  if (!material) {
    material = new ShaderMaterial({
      uniforms: { uRim: { value: new Color(rim) } },
      vertexShader,
      fragmentShader,
      // Puts it in the pass that runs after the walls. It is still solid.
      transparent: true,
    })
    materials.set(rim, material)
  }
  return material
}

interface ModelProps {
  /** Built with `buildModel`. */
  geometry: BufferGeometry
  /** Rim light color (GDD sec 3). Guards use their detection state's color. */
  rim?: string
}

/**
 * Draws a character model with its own light instead of the room's. The room
 * lamp hangs in the middle of the cell, which is where a character's head
 * is, so lit by it every outward-facing surface would be dark.
 */
export function Model({ geometry, rim = DEFAULT_RIM }: ModelProps) {
  return <mesh geometry={geometry} material={materialFor(rim)} renderOrder={CHARACTER_ORDER} dispose={null} />
}
