import { ControlButton } from './ControlButton'
import type { Controls, StepSlot } from './useControls'

/** The four horizontal steps follow the screen diagonals of the isometric view. */
const STEPS: { slot: StepSlot; label: string; arrow: string; hotkey: string }[] = [
  { slot: 'upLeft', label: 'Step up-left', arrow: '↖', hotkey: 'A' },
  { slot: 'upRight', label: 'Step up-right', arrow: '↗', hotkey: 'W' },
  { slot: 'up', label: 'Climb up', arrow: '⤒', hotkey: 'R' },
  { slot: 'downLeft', label: 'Step down-left', arrow: '↙', hotkey: 'S' },
  { slot: 'downRight', label: 'Step down-right', arrow: '↘', hotkey: 'D' },
  { slot: 'down', label: 'Climb down', arrow: '⤓', hotkey: 'F' },
]

export function MovePanel({ controls }: { controls: Controls }) {
  return (
    <section className="panel move-panel" aria-label="Move">
      <h2>Move</h2>
      <div className="step-grid">
        {STEPS.map(({ slot, label, arrow, hotkey }) => (
          <ControlButton key={slot} label={label} hotkey={hotkey} onPress={controls.step(slot)}>
            <span className="glyph">{arrow}</span>
          </ControlButton>
        ))}
      </div>
      <div className="row">
        <ControlButton label="Wait a turn" hotkey="Space" onPress={controls.wait}>
          Wait
        </ControlButton>
        <ControlButton label="Grab what's here" hotkey="G" onPress={controls.grab}>
          Grab
        </ControlButton>
      </div>
    </section>
  )
}
