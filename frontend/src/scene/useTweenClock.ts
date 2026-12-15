import { useLayoutEffect, useRef } from 'react'
import { useFrame } from '@react-three/fiber'
import { useVaultStore } from '../state/useVaultStore'
import type { Tween } from '../state/useVaultStore'

/** Seconds per beat. Short, because input waits for the turn to finish playing. */
const DURATION: Record<Tween['kind'], number> = { rotate: 0.6, step: 0.36, grab: 0.5, guards: 0.5, caught: 0.8 }
/** Longest step per frame, so a hiccup slows the motion down instead of skipping it. */
const MAX_DELTA = 0.05

/** Runs the current tween from 0 to 1, then tells the store it has finished. */
export function useTweenClock(tween: Tween | null) {
  const finishTween = useVaultStore((s) => s.finishTween)
  const progress = useRef(0)

  useLayoutEffect(() => {
    progress.current = 0
  }, [tween])

  useFrame((_, delta) => {
    if (!tween) return
    // Finish one frame after reaching 1, so the end pose is actually drawn
    // before the next state replaces it.
    if (progress.current >= 1) finishTween(tween)
    else progress.current = Math.min(1, progress.current + Math.min(delta, MAX_DELTA) / DURATION[tween.kind])
  })

  return progress
}
