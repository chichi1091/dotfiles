/** @jsxImportSource @opentui/solid */
import type { TuiTheme, TuiThemeCurrent } from "@opencode-ai/plugin/tui"
import { createMemo, For, Show, type JSX } from "solid-js"
import { formatPercent, formatReset, recommendationFor, statusFor, warningsFor } from "../rules.ts"
import type { UsageEntry, UsageStatus } from "../types.ts"

function statusColor(status: UsageStatus | undefined, theme: TuiThemeCurrent) {
  if (status === "critical") return theme.error
  if (status === "warn") return theme.warning
  if (status === "ok") return theme.success
  return theme.textMuted
}

/** One row per provider/model: marker, status dot, label, usage %, reset countdown. */
function UsageRow(props: { theme: TuiTheme; entry: UsageEntry; labelWidth: number }): JSX.Element {
  const theme = () => props.theme.current
  const status = () => statusFor(props.entry.percent)
  const dot = () => statusColor(status(), theme())
  const percent = () => formatPercent(props.entry.percent)

  return (
    <text>
      <span style={{ fg: props.entry.active ? theme().accent : theme().textMuted }}>{props.entry.active ? "▶" : " "}</span>
      <span style={{ fg: dot() }}> ●</span>
      <span style={{ fg: theme().text }}> {props.entry.label.padEnd(props.labelWidth)}</span>
      <span style={{ fg: dot() }}>{percent().padStart(4)}</span>
      <span style={{ fg: theme().textMuted }}> ⟳{formatReset(props.entry.resetInMs)}</span>
    </text>
  )
}

export function UsagePanel(props: { theme: TuiTheme; entries: () => UsageEntry[] }): JSX.Element {
  const theme = () => props.theme.current
  const entries = createMemo(() => props.entries())
  const labelWidth = () => Math.max(6, ...entries().map((entry) => entry.label.length))
  const warnings = createMemo(() => warningsFor(entries()))
  const recommendation = createMemo(() => recommendationFor(entries()))

  return (
    <box>
      <text fg={theme().text}>
        <b>Usage</b>
      </text>
      <For each={entries()}>
        {(entry) => <UsageRow theme={props.theme} entry={entry} labelWidth={labelWidth()} />}
      </For>
      <Show when={warnings().length > 0}>
        <>
          <text fg={theme().warning}>⚠ Warnings ({warnings().length})</text>
          <For each={warnings()}>
            {(warning) => <text fg={theme().textMuted}>• {warning}</text>}
          </For>
        </>
      </Show>
      <Show when={recommendation()}>
        {(rec) => (
          <>
            <text fg={theme().text}>💡 Recommendation</text>
            <text fg={rec().switch ? theme().success : theme().textMuted}>
              {rec().switch ? `Switch to ${rec().label}` : `Stay on ${rec().label}`}
            </text>
          </>
        )}
      </Show>
    </box>
  )
}
