/**
 * Translates between what the player sees on screen and the vault's fixed
 * axes, so "up-right" and "clockwise" stay true after orbiting the camera.
 * Display only: it picks WHICH move to request, never what the move does.
 */
import { create } from 'zustand'
import type { Axis, Direction, Move } from '../engine/types'
import type { Layer } from '../state/useVaultStore'

/** Horizontal screen diagonals, in clockwise order. */
const SLOTS = ['upRight', 'downRight', 'downLeft', 'upLeft'] as const
export type ScreenSlot = (typeof SLOTS)[number]

/** What each slot means from the default (1,1,1) camera. */
const DEFAULT_DIRECTIONS: Direction[] = ['-z', '+x', '+z', '-x']

interface ViewOrientation {
  /** Quarter turns the camera has orbited from its default spot (0..3). */
  quarter: number
  /** Whether the camera is on the positive side of each axis. */
  positiveSide: Record<Axis, boolean>
  update: (camera: { x: number; y: number; z: number }) => void
}

export const useViewOrientation = create<ViewOrientation>()((set, get) => ({
  quarter: 0,
  positiveSide: { x: true, y: true, z: true },
  update: ({ x, y, z }) => {
    // The default camera sits at 45° azimuth, measured from +z toward +x.
    const turns = Math.round((Math.atan2(x, z) - Math.PI / 4) / (Math.PI / 2))
    const quarter = ((turns % 4) + 4) % 4
    const side = { x: x >= 0, y: y >= 0, z: z >= 0 }
    const old = get()
    // Runs on every orbit frame, so only publish real changes.
    if (
      quarter !== old.quarter ||
      side.x !== old.positiveSide.x ||
      side.y !== old.positiveSide.y ||
      side.z !== old.positiveSide.z
    ) {
      set({ quarter, positiveSide: side })
    }
  },
}))

/** The vault direction that currently points toward `slot` on screen. */
export function directionFor(slot: ScreenSlot, quarter: number): Direction {
  return DEFAULT_DIRECTIONS[(SLOTS.indexOf(slot) - quarter + 4) % 4]
}

/**
 * The rotate move that LOOKS clockwise (or counter-clockwise) from here.
 *
 * The engine's `clockwise` is +90° by the right-hand rule, which appears
 * counter-clockwise from the +axis side and clockwise from the -axis side.
 */
export function rotateMoveFor(
  layer: Layer,
  looksClockwise: boolean,
  positiveSide: Record<Axis, boolean>,
): Move {
  return {
    action: 'rotate',
    axis: layer.axis,
    layer_index: layer.index,
    clockwise: looksClockwise !== positiveSide[layer.axis],
  }
}
