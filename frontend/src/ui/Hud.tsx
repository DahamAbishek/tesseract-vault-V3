import { useVaultStore } from '../state/useVaultStore'
import { LevelPicker } from './LevelPicker'
import { LogPanel } from './LogPanel'
import { MovePanel } from './MovePanel'
import { Overlay } from './Overlay'
import { RotatePanel } from './RotatePanel'
import { StatusPanel } from './StatusPanel'
import { useControls } from './useControls'
import { useKeyboard } from './useKeyboard'
import './hud.css'

/** Everything drawn over the 3D canvas. Gaps let clicks through to the scene. */
export function Hud() {
  const controls = useControls()
  const inGame = useVaultStore((s) => s.vault !== null)
  useKeyboard(controls)

  return (
    <div className="hud">
      {inGame && (
        <>
          <StatusPanel />
          <LogPanel />
          <MovePanel controls={controls} />
          <RotatePanel controls={controls} />
        </>
      )}
      <Overlay />
      <LevelPicker />
    </div>
  )
}
