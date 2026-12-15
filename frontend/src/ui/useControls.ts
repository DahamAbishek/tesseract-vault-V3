import { useMemo } from 'react'
import { coordToKey } from '../state/types'
import type { Direction } from '../state/types'
import { useVaultStore } from '../state/useVaultStore'
import { layerNumber } from './layers'
import { directionFor, rotateMoveFor, useViewOrientation } from './viewOrientation'
import type { ScreenSlot } from './viewOrientation'

export type StepSlot = ScreenSlot | 'up' | 'down'

/**
 * Every player action, shared by the on-screen buttons and the keyboard so
 * the two can't drift apart. An action that isn't available is null.
 */
export function useControls() {
  const { vault, connection, pickerOpen, legalSteps, canInteract, selectedLayer, play } = useVaultStore()
  const { quarter, positiveSide } = useViewOrientation()

  return useMemo(() => {
    const active = connection === 'ready' && !pickerOpen && vault?.status === 'in_progress'

    const step = (slot: StepSlot) => {
      const direction: Direction =
        slot === 'up' ? '+y' : slot === 'down' ? '-y' : directionFor(slot, quarter)
      if (!active || !legalSteps.includes(direction)) return null
      return () => void play({ action: 'step', direction }, 'You moved to the next room.')
    }

    const turn = (looksClockwise: boolean) => {
      if (!active || !selectedLayer) return null
      const move = rotateMoveFor(selectedLayer, looksClockwise, positiveSide)
      const summary = `You turned layer ${layerNumber(selectedLayer)} ${looksClockwise ? 'clockwise' : 'counter-clockwise'}.`
      return () => void play(move, summary)
    }

    // The key and the gold are never in the same room.
    const findsKey = vault?.rooms[coordToKey(vault.player_position)].has_key
    const grabbed = findsKey ? 'You found the key.' : 'You grabbed the gold.'

    return {
      active,
      step,
      turn,
      wait: active ? () => void play({ action: 'wait' }, 'You waited.') : null,
      grab:
        active && canInteract
          ? () => void play({ action: 'interact' }, grabbed)
          : null,
    }
  }, [vault, connection, pickerOpen, legalSteps, canInteract, selectedLayer, play, quarter, positiveSide])
}

export type Controls = ReturnType<typeof useControls>
