import type { UsageProvider, UsageSnapshot } from "../types.ts"

const HOUR = 60 * 60 * 1000
const DAY = 24 * HOUR

/**
 * Mock provider used while the dashboard is UI-only.
 * Values mirror the requested sample layout; reset countdowns are fixed
 * offsets meant to read as "time until reset" at snapshot time.
 */
export function createMockUsageProvider(): UsageProvider {
  return {
    id: "mock",
    async snapshot(): Promise<UsageSnapshot> {
      return {
        entries: [
          { id: "openai/gpt-5.5", label: "GPT-5.5", percent: 32, resetInMs: 2 * DAY, active: false },
          { id: "anthropic/claude", label: "Claude", percent: 84, resetInMs: 18 * HOUR, active: false },
          { id: "zai-coding-plan/glm-5.2", label: "GLM-5.2", percent: 98, resetInMs: 3 * HOUR, active: true },
          { id: "google/gemini", label: "Gemini", percent: 12, resetInMs: 5 * DAY, active: false },
        ],
      }
    },
  }
}
