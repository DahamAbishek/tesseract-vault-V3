import type { ReactNode } from 'react'

interface ControlButtonProps {
  label: string
  /** Keyboard shortcut shown on the button. */
  hotkey?: string
  /** null = not available right now. */
  onPress: (() => void) | null
  pressed?: boolean
  children: ReactNode
}

export function ControlButton({ label, hotkey, onPress, pressed, children }: ControlButtonProps) {
  return (
    <button
      type="button"
      className="control"
      aria-label={label}
      aria-pressed={pressed}
      title={hotkey ? `${label} (${hotkey})` : label}
      disabled={onPress === null}
      onClick={() => onPress?.()}
      // A mouse click shouldn't take keyboard focus, or the next Space would
      // press this button again instead of waiting a turn.
      onMouseDown={(event) => event.preventDefault()}
    >
      {children}
      {hotkey && <kbd>{hotkey}</kbd>}
    </button>
  )
}
