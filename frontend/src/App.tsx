import { useEffect } from 'react'
import { Canvas } from '@react-three/fiber'
import { OrbitControls } from '@react-three/drei'
import { createTransparentSort } from './scene/transparentSort'
import { Vault } from './scene/Vault'
import { useVaultStore } from './state/useVaultStore'
import { Hud } from './ui/Hud'
import { useViewOrientation } from './ui/viewOrientation'
import './App.css'

/**
 * Root: joins a game on the backend, renders its VaultState as a 3D scene,
 * and overlays the HUD.
 *
 * Camera: fixed isometric-style view along the (1,1,1) diagonal (GDD sec 3).
 * The original [3,3,3] cut off the top and bottom of the full 3x3x3 vault,
 * so the camera sits further back along the same diagonal with the same fov.
 *
 * `powerPreference: 'high-performance'` explicitly requests the discrete
 * GPU on this machine's hybrid-graphics setup (see frontend/README.md).
 */
function App() {
  const connect = useVaultStore((s) => s.connect)
  const updateView = useViewOrientation((s) => s.update)

  useEffect(() => {
    void connect()
  }, [connect])

  return (
    <>
      <Canvas
        camera={{ position: [5, 5, 5], fov: 45 }}
        gl={{ powerPreference: 'high-performance' }}
        onCreated={({ gl, camera }) => gl.setTransparentSort(createTransparentSort(camera))}
      >
        <Vault />
        {/* target is already (0,0,0) by default -- explicit here so there's
            no ambiguity about what the camera orbits around. onChange keeps
            the HUD's arrows matched to the screen after orbiting.
            makeDefault lets ArrestCamera find the controls. */}
        <OrbitControls
          makeDefault
          target={[0, 0, 0]}
          onChange={(event) => event && updateView(event.target.object.position)}
        />
      </Canvas>
      <Hud />
    </>
  )
}

export default App
