/** @jsxImportSource @opentui/solid */
import type { TuiPlugin, TuiPluginModule, TuiSlotContext } from "@opencode-ai/plugin/tui"
import { createSignal } from "solid-js"
import { createMockUsageProvider } from "./provider/mock.ts"
import type { UsageEntry, UsageProvider, UsageSnapshot } from "./types.ts"
import { UsagePanel } from "./view/UsagePanel.tsx"

const id = "usage-dashboard"

/**
 * Reactive snapshot holder. A future provider integration can call
 * `refresh()` (e.g. from an event subscription or timer) to push a new
 * snapshot into the view without touching the UI layer.
 */
/**
 * Take a snapshot defensively: `snapshot()` may be sync or async and is
 * documented as never-throwing, but a misbehaving provider must never break
 * the panel or the plugin lifecycle. Returns undefined on failure.
 */
async function takeSnapshot(provider: UsageProvider): Promise<UsageSnapshot | undefined> {
  try {
    return await Promise.resolve(provider.snapshot())
  } catch {
    return undefined
  }
}

function createUsageStore(provider: UsageProvider, initial: UsageEntry[]) {
  const [entries, setEntries] = createSignal<UsageEntry[]>(initial)
  return {
    entries,
    async refresh() {
      const snapshot = await takeSnapshot(provider)
      if (snapshot) setEntries(snapshot.entries)
    },
  }
}

const tui: TuiPlugin = async (api) => {
  // Mock data only for now. Swap `createMockUsageProvider()` for a real
  // UsageProvider implementation once provider integrations land.
  const provider = createMockUsageProvider()
  const snapshot = (await takeSnapshot(provider)) ?? { entries: [] as UsageEntry[] }
  const store = createUsageStore(provider, snapshot.entries)

  // order 150 => directly below the built-in Context panel (100), above MCP (200).
  api.slots.register({
    order: 150,
    slots: {
      sidebar_content(ctx: TuiSlotContext) {
        return <UsagePanel theme={ctx.theme} entries={store.entries} />
      },
    },
  })
}

const plugin: TuiPluginModule & { id: string } = {
  id,
  tui,
}

export default plugin
