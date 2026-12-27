import { Plugin } from "@opencode/plugin"

/**
 * Loop guard: deny the 3rd identical failing shell command in a session.
 * Ported from ZCode's hooks/loop-guard.py (1-hour TTL, threshold 2 failures).
 */
const TTL = 60 * 60 * 1000
const THRESHOLD = 2

type Entry = { count: number; ts: number }
const state = new Map<string, Entry>()

function hash(cmd: string): string {
  const s = cmd.trim().replace(/\s+/g, " ")
  let h = 0
  for (let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) | 0
  return String(h)
}

function commandOf(event: any): string {
  return String(event?.input?.command ?? "")
}

function failed(event: any): boolean {
  if (event.status === "error") return true
  const exit = event?.result?.output?.exitCode ?? event?.result?.metadata?.exit
  return typeof exit === "number" && exit !== 0
}

export default Plugin.define({
  id: "loop-guard",
  async setup(ctx) {
    const pending = new Map<string, string>()

    await ctx.tool.hook("execute.before", (event: any) => {
      if (event.tool !== "shell" && event.tool !== "bash") return
      const cmd = commandOf(event)
      if (!cmd) return
      const h = hash(cmd)
      const e = state.get(h)
      if (e && Date.now() - e.ts < TTL && e.count >= THRESHOLD) {
        throw new Error(
          `LOOP GUARD: this command already failed ${e.count} times in this session. ` +
            `Change the approach instead of rerunning it: ${cmd.slice(0, 160)}`,
        )
      }
      const key = String(event.callID ?? event.toolCallID ?? event.id ?? h)
      pending.set(key, cmd)
    })

    await ctx.tool.hook("execute.after", (event: any) => {
      if (event.tool !== "shell" && event.tool !== "bash") return
      const key = String(event.callID ?? event.toolCallID ?? event.id ?? "")
      const cmd = commandOf(event) || (key ? pending.get(key) ?? "" : "")
      if (key) pending.delete(key)
      if (!cmd) return
      const h = hash(cmd)
      if (failed(event)) {
        const e = state.get(h) ?? { count: 0, ts: 0 }
        e.count += 1
        e.ts = Date.now()
        state.set(h, e)
      } else if (event.status === "completed") {
        state.delete(h)
      }
    })
  },
})