import { useEffect, useRef } from 'react'
import { LEVELS } from '../engine/game'
import { useVaultStore } from '../state/useVaultStore'
import { ControlButton } from './ControlButton'

/** Modal list of levels. Picking one starts it fresh. */
export function LevelPicker() {
  const { level, best, pickerOpen, setPickerOpen, startLevel } = useVaultStore()
  const dialog = useRef<HTMLDialogElement>(null)

  useEffect(() => {
    if (pickerOpen) dialog.current?.showModal()
    else dialog.current?.close()
  }, [pickerOpen])

  return (
    // onClose also covers the browser closing it with Escape.
    <dialog ref={dialog} className="picker" aria-labelledby="picker-title" onClose={() => setPickerOpen(false)}>
      <header>
        <h2 id="picker-title">Choose a level</h2>
        <ControlButton label="Close" onPress={() => setPickerOpen(false)}>
          Close
        </ControlButton>
      </header>
      <ol>
        {LEVELS.map((entry, i) => (
          <li key={entry.level_id}>
            <button
              type="button"
              className="level"
              aria-current={entry.level_id === level.level_id}
              onClick={() => void startLevel(entry)}
            >
              <span>{i + 1}</span>
              <span>{entry.name}</span>
              <small>{best[entry.level_id] ? `Best: ${best[entry.level_id]} turns` : 'Not cleared yet'}</small>
            </button>
          </li>
        ))}
      </ol>
    </dialog>
  )
}
