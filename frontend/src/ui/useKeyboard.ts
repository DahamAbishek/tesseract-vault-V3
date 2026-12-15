import { useEffect } from 'react'
import { useVaultStore } from '../state/useVaultStore'
import { LAYERS } from './layers'
import type { Controls, StepSlot } from './useControls'

const STEP_KEYS: Record<string, StepSlot> = {
  KeyW: 'upRight',
  KeyD: 'downRight',
  KeyS: 'downLeft',
  KeyA: 'upLeft',
  KeyR: 'up',
  KeyF: 'down',
}

/** Keyboard shortcuts. Uses physical key positions, so WASD works on any layout. */
export function useKeyboard(controls: Controls) {
  const selectLayer = useVaultStore((s) => s.selectLayer)

  useEffect(() => {
    const onKeyDown = (event: KeyboardEvent) => {
      // Holding a key must not burn several turns.
      if (event.repeat || event.ctrlKey || event.metaKey || event.altKey) return
      // A button reached with Tab handles its own Space.
      if (event.target instanceof HTMLButtonElement && event.code === 'Space') return

      // The level picker is a modal dialog with its own keys.
      if (useVaultStore.getState().pickerOpen) return

      const { code } = event
      const digit = /^(?:Digit|Numpad)([1-9])$/.exec(code)
      if (code in STEP_KEYS) controls.step(STEP_KEYS[code])?.()
      else if (digit && controls.active) selectLayer(LAYERS[Number(digit[1]) - 1])
      else if (code === 'KeyQ') controls.turn(false)?.()
      else if (code === 'KeyE') controls.turn(true)?.()
      else if (code === 'Space') controls.wait?.()
      else if (code === 'KeyG') controls.grab?.()
      else if (code === 'KeyV') useVaultStore.getState().toggleFloorOnly()
      else if (code === 'Escape') selectLayer(null)
      else return
      event.preventDefault()
    }
    window.addEventListener('keydown', onKeyDown)
    return () => window.removeEventListener('keydown', onKeyDown)
  }, [controls, selectLayer])
}
