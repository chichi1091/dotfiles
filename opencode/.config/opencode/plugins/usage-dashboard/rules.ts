import type { UsageEntry, UsageStatus } from "./types.ts"
import { USAGE_THRESHOLDS } from "./types.ts"

/**
 * Map a usage percentage to a coarse status. `null` percent is treated as unknown.
 * Invalid values (non-finite, < 0, > 100) are also treated as unknown.
 */
export function statusFor(percent: number | null): UsageStatus | undefined {
  if (percent === null || percent === undefined) return undefined
  if (!Number.isFinite(percent) || percent < 0 || percent > 100) return undefined
  if (percent >= USAGE_THRESHOLDS.critical) return "critical"
  if (percent >= USAGE_THRESHOLDS.warn) return "warn"
  return "ok"
}

export type UsageWarning = string

const DAY_MS = 24 * 60 * 60 * 1000

/**
 * Rule-based warnings, most severe first, at most one per model (deduped by entry id):
 * - model at >= critical threshold => "<label> quota almost exhausted"
 * - otherwise, model resetting within 24h (0 = resetting now) => "<label> resets within 24h"
 */
export function warningsFor(entries: UsageEntry[]): UsageWarning[] {
  const seen = new Set<string>()
  const exhausted: UsageWarning[] = []
  const resetting: UsageWarning[] = []
  for (const entry of entries) {
    if (seen.has(entry.id)) continue
    if (statusFor(entry.percent) === "critical") {
      seen.add(entry.id)
      exhausted.push(`${entry.label} quota almost exhausted`)
    } else if (entry.resetInMs !== null && entry.resetInMs >= 0 && entry.resetInMs <= DAY_MS) {
      seen.add(entry.id)
      resetting.push(`${entry.label} resets within 24h`)
    }
  }
  return [...exhausted, ...resetting]
}

export type UsageRecommendation = {
  /** True when the rules suggest switching away from the active model. */
  switch: boolean
  /** Recommended model label (switch target, or the active model when staying). */
  label: string
}

/**
 * Rule-based recommendation:
 * - active model critical (>= 95%) => switch to the first healthy (green)
 *   model in display order, which keeps the suggestion stable and lets the
 *   provider list encode user preference
 * - otherwise                      => stay on the active model
 * Falls back to the active model when no healthy candidate exists.
 */
export function recommendationFor(entries: UsageEntry[]): UsageRecommendation | undefined {
  const active = entries.find((entry) => entry.active)
  if (!active) return undefined

  if (statusFor(active.percent) === "critical") {
    const best = entries.find((entry) => entry !== active && statusFor(entry.percent) === "ok")
    if (best) return { switch: true, label: best.label }
  }

  return { switch: false, label: active.label }
}

/** Humanize a reset countdown in ms as e.g. "45m", "18h", "2d". Returns "—" for unknown. */
export function formatReset(resetInMs: number | null): string {
  if (resetInMs === null || resetInMs === undefined) return "—"
  if (resetInMs <= 0) return "0m"
  const minutes = Math.round(resetInMs / 60_000)
  if (minutes < 60) return `${minutes}m`
  const hours = Math.round(minutes / 60)
  if (hours < 24) return `${hours}h`
  const days = Math.round(hours / 24)
  return `${days}d`
}

/** Format a usage percentage for display, clamped to 0-100. Returns "—" for unknown/invalid. */
export function formatPercent(percent: number | null): string {
  if (percent === null || percent === undefined || !Number.isFinite(percent) || percent < 0) return "—"
  return `${Math.round(Math.min(100, percent))}%`
}
