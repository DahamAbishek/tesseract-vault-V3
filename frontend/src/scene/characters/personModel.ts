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

const PUPIL = '#1d1a1a'

/** Plain dots, or wide-open eyes with the whites showing. */
export type Eyes = 'dots' | 'wide'

const eye = (eyes: Eyes, side: number): Shape[] =>
  eyes === 'dots'
    ? [{ geometry: new SphereGeometry(0.018, 12, 10), color: PUPIL, position: [side * 0.047, 0.004, 0.117], scale: [0.8, 1.25, 0.5] }]
    : [
        { geometry: new SphereGeometry(0.036, 18, 14), color: '#ffffff', position: [side * 0.049, 0.01, 0.108], scale: [0.9, 1.15, 0.6] },
        { geometry: new SphereGeometry(0.013, 12, 10), color: PUPIL, position: [side * 0.047, 0.01, 0.129], scale: [1, 1.1, 0.5] },
      ]

/** A head with a face and ears, plus `extras` such as hair. Origin at its center. */
export function buildHead(skin: string, extras: Shape[], eyes: Eyes = 'dots'): BufferGeometry {
  const ears = [-1, 1].map(
    (side) => ({ geometry: new SphereGeometry(0.026, 12, 10), color: skin, position: [side * 0.128, -0.01, 0] }) satisfies Shape,
  )
  return buildModel([
    { geometry: new SphereGeometry(0.13, 28, 20), color: skin },
    ...eye(eyes, -1),
    ...eye(eyes, 1),
    ...ears,
    ...extras,
  ])
}

/** Builds the shared big-headed body, dressed in the given colors and extras. */
export function buildPerson({ skin, top, legs, shoes, torso, head }: PersonLook): PersonModel {
  return {
    torso: buildModel([
      { geometry: new CapsuleGeometry(0.092, 0.06, 8, 20), color: top, position: [0, 0.275, 0], scale: [1, 1, 0.82] },
      ...torso,
    ]),
    head: buildHead(skin, head),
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
