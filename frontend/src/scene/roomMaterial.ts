import { Color, ShaderMaterial } from 'three'
import { PALETTE } from './vaultLayout'

const vertexShader = /* glsl */ `
  // 0 = wall panel, 1 = door frame, 2 = shutter closing a doorway.
  attribute float part;
  varying float vPart;
  varying vec2 vPanel;
  varying vec3 vOutward;
  varying float vHeight;

  void main() {
    vPart = part;
    vPanel = position.xy;
    // Panels lie in the XY plane with +z pointing out of the room. Reading
    // that direction in world space every frame, rather than from the game
    // state, is what lets a wall turn into the floor as its layer turns.
    vOutward = normalize(mat3(modelMatrix) * vec3(0.0, 0.0, 1.0));
    vec4 world = modelMatrix * vec4(position, 1.0);
    vHeight = world.y;
    gl_Position = projectionMatrix * viewMatrix * world;
  }
`

const fragmentShader = /* glsl */ `
  uniform vec3 uWall;
  uniform vec3 uFloorLow;
  uniform vec3 uFloorHigh;
  uniform vec3 uDoor;
  uniform vec3 uShutter;
  uniform float uTop;
  uniform float uPresence;
  varying float vPart;
  varying vec2 vPanel;
  varying vec3 vOutward;
  varying float vHeight;

  void main() {
    // How much this panel is the floor, and how much it stands between the
    // camera and the room. The vault is centered on the origin, so the
    // camera's position is also the direction to it.
    float isFloor = smoothstep(0.3, 0.95, -vOutward.y);
    float isFront = smoothstep(-0.1, 0.3, dot(vOutward, normalize(cameraPosition)));

    // Every pattern below looks the same after a quarter turn, so nothing
    // jumps when a turned room is replaced by the next state's.
    vec2 fromCenter = abs(vPanel);
    float reach = max(fromCenter.x, fromCenter.y);
    float border = smoothstep(0.455, 0.47, reach);
    vec2 tile = abs(fract(vPanel * 5.0 + 0.5) - 0.5);
    float grout = smoothstep(0.44, 0.47, max(tile.x, tile.y));
    vec2 cell = floor(vPanel * 5.0 + 0.5);
    float checker = mod(cell.x + cell.y, 2.0);

    vec3 floorColor = mix(uFloorLow, uFloorHigh, clamp(vHeight / uTop * 0.5 + 0.5, 0.0, 1.0));
    floorColor *= mix(1.0, 0.84, checker) * mix(1.0, 0.7, grout);
    vec3 wallColor = uWall * mix(1.0, 0.8, smoothstep(0.36, 0.375, reach));

    vec3 color = mix(wallColor, floorColor, isFloor);
    color = mix(color, uWall * 1.9, border);
    // Dollhouse view: solid floors and back walls, barely-there front walls.
    float alpha = mix(mix(0.62, 0.8, isFloor), 0.03, isFront);
    alpha = max(alpha, border * mix(0.9, 0.22, isFront));

    if (vPart > 1.5) {
      float cross = 1.0 - smoothstep(0.02, 0.035, abs(fromCenter.x - fromCenter.y));
      color = mix(uShutter, uShutter * 2.6, cross);
      alpha = mix(0.92, 0.2, isFront);
    } else if (vPart > 0.5) {
      color = uDoor;
      alpha = mix(0.95, 0.5, isFront);
    }

    // Warm lamp in the middle of the room (GDD sec 3).
    color *= mix(vec3(1.18, 1.1, 0.98), vec3(0.72, 0.74, 0.8), smoothstep(0.0, 0.6, length(vPanel)));
    gl_FragColor = vec4(color, alpha * uPresence);
    #include <colorspace_fragment>
  }
`

/**
 * The look of a room's walls, floor, ceiling and doors.
 *
 * Lit by the shader itself rather than by 27 real point lights: the rooms
 * stay evenly readable, and it is much cheaper to draw. One per room, so
 * each room can fade (`uPresence`) on its own.
 */
export function createRoomMaterial(top: number): ShaderMaterial {
  return new ShaderMaterial({
    uniforms: {
      uWall: { value: new Color(PALETTE.wall) },
      uFloorLow: { value: new Color(PALETTE.floorLow) },
      uFloorHigh: { value: new Color(PALETTE.floorHigh) },
      uDoor: { value: new Color(PALETTE.doorFrame) },
      uShutter: { value: new Color(PALETTE.shutter) },
      uTop: { value: top },
      uPresence: { value: 1 },
    },
    vertexShader,
    fragmentShader,
    transparent: true,
    depthWrite: false,
  })
}
