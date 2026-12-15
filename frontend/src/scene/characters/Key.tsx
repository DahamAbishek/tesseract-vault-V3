import { BoxGeometry, CylinderGeometry, TorusGeometry } from 'three'
import { PALETTE } from '../vaultLayout'
import { buildModel } from './buildModel'
import { Model } from './Model'

const shape = { color: PALETTE.key, shine: 0.7 }

/** An old-fashioned key standing on its tip: ring, shaft, two teeth. */
const KEY = buildModel([
  { ...shape, geometry: new TorusGeometry(0.085, 0.03, 12, 28), position: [0, 0.3, 0] },
  { ...shape, geometry: new CylinderGeometry(0.024, 0.024, 0.22, 14), position: [0, 0.11, 0] },
  { ...shape, geometry: new BoxGeometry(0.09, 0.034, 0.03), position: [0.05, 0.025, 0] },
  { ...shape, geometry: new BoxGeometry(0.07, 0.034, 0.03), position: [0.04, 0.085, 0] },
])

/** The key to every padlock in the level. Tip at the origin. */
export const Key = () => <Model geometry={KEY} rim="#f0e0ff" />
