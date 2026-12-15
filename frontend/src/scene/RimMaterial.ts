/**
 * Fresnel rim-light material (GDD sec 3: "rim lighting on the player and
 * guards").
 *
 * Brightness rises toward the silhouette edge, where the surface turns away
 * from the camera. Drawn additively on a slightly enlarged shell around a
 * character, it gives a glowing outline that stays readable through the
 * semi-transparent cutaway walls in front of it.
 */
import { AdditiveBlending, Color, FrontSide, ShaderMaterial } from 'three'
import type { ColorRepresentation } from 'three'

const vertexShader = /* glsl */ `
  varying vec3 vNormal;
  varying vec3 vViewDir;

  void main() {
    vec4 mvPosition = modelViewMatrix * vec4(position, 1.0);
    vNormal = normalize(normalMatrix * normal);
    vViewDir = normalize(-mvPosition.xyz);
    gl_Position = projectionMatrix * mvPosition;
  }
`

const fragmentShader = /* glsl */ `
  uniform vec3 uColor;
  uniform float uIntensity;
  uniform float uPower;
  varying vec3 vNormal;
  varying vec3 vViewDir;

  void main() {
    // 0 facing the camera, 1 at grazing angles (the silhouette).
    float fresnel = pow(1.0 - abs(dot(normalize(vNormal), normalize(vViewDir))), uPower);
    gl_FragColor = vec4(uColor * uIntensity * fresnel, fresnel);
  }
`

export interface RimUniforms {
  color: ColorRepresentation
  intensity: number
  power: number
}

/** Create a rim material. The caller owns it and must dispose() it. */
export function createRimMaterial({ color, intensity, power }: RimUniforms): ShaderMaterial {
  return new ShaderMaterial({
    uniforms: {
      uColor: { value: new Color(color) },
      uIntensity: { value: intensity },
      uPower: { value: power },
    },
    vertexShader,
    fragmentShader,
    transparent: true,
    blending: AdditiveBlending,
    depthWrite: false,
    side: FrontSide,
  })
}

/** Update an existing rim material in place (avoids recompiling the shader). */
export function updateRimMaterial(material: ShaderMaterial, { color, intensity, power }: RimUniforms) {
  ;(material.uniforms.uColor.value as Color).set(color)
  material.uniforms.uIntensity.value = intensity
  material.uniforms.uPower.value = power
}
