/**
 * Provider-agnostic usage data model.
 *
 * A UsageProvider is any source that can report quota usage and reset
 * countdowns for AI models/providers. The dashboard UI only depends on this
 * interface, so new providers (vendor APIs, proxies, local accounting, ...)
 * can be added without touching the view layer.
 */

/** Coarse usage severity derived from the usage percentage. */
export type UsageStatus = "ok" | "warn" | "critical"

/** Severity thresholds in percent. `warn` is [WARN, CRITICAL), `critical` is >= CRITICAL. */
export const USAGE_THRESHOLDS = {
  warn: 70,
  critical: 95,
} as const

export type UsageEntry = {
  /**
   * Unique, stable identifier for the provider/model,
   * e.g. "openai/gpt-5.5" or "mock/claude".
   */
  id: string
  /** Short display label shown in the sidebar, e.g. "GPT-5.5". */
  label: string
  /** Quota usage in percent (0-100). `null` when unavailable. */
  percent: number | null
  /** Milliseconds until the quota resets. `null` when unknown. */
  resetInMs: number | null
  /** Whether this model is the currently active model. */
  active: boolean
}

export type UsageSnapshot = {
  /**
   * One row per provider/model, rendered in the given order.
   * Entries are treated as immutable: providers must always return fresh
   * objects (the view keys rows by reference for reactivity).
   */
  entries: UsageEntry[]
}

export interface UsageProvider {
  /** Unique provider id used for diagnostics. */
  readonly id: string
  /** Return the current usage snapshot. Never throws; report gaps via `null` fields. */
  snapshot(): UsageSnapshot | Promise<UsageSnapshot>
}
