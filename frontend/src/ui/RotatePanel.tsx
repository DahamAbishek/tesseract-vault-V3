import { Fragment } from 'react'
import { useVaultStore } from '../state/useVaultStore'
import { ControlButton } from './ControlButton'
import { LAYERS, layerNumber } from './layers'
import type { Controls } from './useControls'

const AXES = ['x', 'y', 'z'] as const

/**
 * Two steps on purpose: picking a layer only outlines its 9 rooms (free),
 * and turning it spends the turn. The consequences are visible before the
 * player commits (GDD sec 3).
 */
export function RotatePanel({ controls }: { controls: Controls }) {
  const selected = useVaultStore((s) => s.selectedLayer)
  const selectLayer = useVaultStore((s) => s.selectLayer)
  const selectedNumber = selected ? layerNumber(selected) : null

  return (
    <section className="panel rotate-panel" aria-label="Turn a layer">
      <h2>Turn a layer</h2>
      <div className="layer-grid">
        {AXES.map((axis) => (
          <Fragment key={axis}>
            <span className="axis-name">{axis.toUpperCase()}</span>
            {LAYERS.filter((layer) => layer.axis === axis).map((layer) => {
              const number = layerNumber(layer)
              const isSelected = number === selectedNumber
              return (
                <ControlButton
                  key={number}
                  label={`Pick layer ${number}`}
                  pressed={isSelected}
                  onPress={controls.active ? () => selectLayer(isSelected ? null : layer) : null}
                >
                  {number}
                </ControlButton>
              )
            })}
          </Fragment>
        ))}
      </div>
      <div className="row">
        <ControlButton label="Turn counter-clockwise" hotkey="Q" onPress={controls.turn(false)}>
          <span className="glyph">↺</span>
        </ControlButton>
        <ControlButton label="Turn clockwise" hotkey="E" onPress={controls.turn(true)}>
          <span className="glyph">↻</span>
        </ControlButton>
      </div>
      <p className="hint">{selected ? 'The dashed rooms will turn.' : 'Pick a layer (keys 1–9) first.'}</p>
    </section>
  )
}
