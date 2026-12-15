import { Canvas } from '@react-three/fiber'
import { OrbitControls } from '@react-three/drei'
import { Vault } from './scene/Vault'
import './App.css'

/**
 * Root scene: renders the Vault from the store's current VaultState.
 *
 * Camera: fixed isometric-style view along the (1,1,1) diagonal (GDD sec 3).
 * The original [3,3,3] cut off the top and bottom of the full 3x3x3 vault,
 * so the camera sits further back along the same diagonal with the same fov.
 *
 * `powerPreference: 'high-performance'` explicitly requests the discrete
 * GPU on this machine's hybrid-graphics setup (see frontend/README.md).
 */
function App() {
  return (
    <Canvas
      camera={{ position: [5, 5, 5], fov: 45 }}
      gl={{ powerPreference: 'high-performance' }}
    >
      <Vault />
      {/* target is already (0,0,0) by default -- explicit here so there's
          no ambiguity about what the camera orbits around. */}
      <OrbitControls target={[0, 0, 0]} />
    </Canvas>
  )
}

export default App
