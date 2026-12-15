import type { Layer } from '../state/useVaultStore'

/** The 9 layers in key order: 1-3 = X, 4-6 = Y (bottom to top), 7-9 = Z. */
export const LAYERS: Layer[] = (['x', 'y', 'z'] as const).flatMap((axis) =>
  [0, 1, 2].map((index) => ({ axis, index })),
)

/** 1..9, as shown on the buttons and used as the keyboard shortcut. */
export const layerNumber = (layer: Layer) =>
  LAYERS.findIndex((l) => l.axis === layer.axis && l.index === layer.index) + 1
