import { CapsuleGeometry, SphereGeometry } from 'three'
import type { BufferGeometry } from 'three'
import { buildModel } from './buildModel'
import type { Shape } from './buildModel'

/** The separately moving pieces of a person. Arms and legs are used twice. */
export interface PersonModel {
  torso: BufferGeometry
  head: BufferGeometry
  arm: BufferGeometry
  leg: BufferGeometry
}

interface PersonLook {
  skin: string
  top: string
  legs: string
  shoes: string
  /** Extra shapes on the torso; origin at the feet. */
  torso: Shape[]
  /** Extra shapes on the head; origin at the head's center. */
  head: Shape[]
}

/** Both faces share the same eyes and ears. */
const face = (skin: string): Shape[] =>
  [-1, 1].flatMap((side) => [
    {
      geometry: new SphereGeometry(0.018, 12, 10),
      color: '#1d1a1a',
      position: [side * 0.047, 0.004, 0.117],
      scale: [0.8, 1.25, 0.5],
    } satisfies Shape,
    { geometry: new SphereGeometry(0.026, 12, 10), color: skin, position: [side * 0.128, -0.01, 0] } satisfies Shape,
  ])

/** Builds the shared big-headed body, dressed in the given colors and extras. */
export function buildPerson({ skin, top, legs, shoes, torso, head }: PersonLook): PersonModel {
  return {
    torso: buildModel([
      { geometry: new CapsuleGeometry(0.092, 0.06, 8, 20), color: top, position: [0, 0.275, 0], scale: [1, 1, 0.82] },
      ...torso,
    ]),
    head: buildModel([{ geometry: new SphereGeometry(0.13, 28, 20), color: skin }, ...face(skin), ...head]),
    // Both hang down from the joint at their origin.
    arm: buildModel([
      { geometry: new CapsuleGeometry(0.031, 0.08, 6, 12), color: top, position: [0, -0.055, 0] },
      { geometry: new SphereGeometry(0.031, 14, 10), color: skin, position: [0, -0.135, 0] },
    ]),
    leg: buildModel([
      { geometry: new CapsuleGeometry(0.04, 0.08, 6, 12), color: legs, position: [0, -0.075, 0] },
      { geometry: new SphereGeometry(0.043, 14, 10), color: shoes, position: [0, -0.172, 0.018], scale: [1, 0.65, 1.5] },
    ]),
  }
}
