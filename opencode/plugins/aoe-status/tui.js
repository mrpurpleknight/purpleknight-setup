import { Plugin } from "@opencode/plugin/tui"
import { unlink } from "node:fs/promises"
import { join } from "node:path"
import {
  HEARTBEAT_MS, REPLY_KEY, REPLY_NAME, REPLY_POLL_MS, SNAPSHOT_NAME, SNAPSHOT_SCHEMA_VERSION,
  approvalPrompt, ensurePrivateDirectories, formPrompt, integrationPaths, isSupportedVersion,
  providerReply, readReply, readSnapshot, resolveInstanceId, runSync, writeSnapshot,
} from "./upstream/index.ts"
import { planFormReply } from "./upstream/forms.ts"

function approval(session, request) {
  if (request.resources.length !== 1) return null
  const [resource] = request.resources
  const text = `${request.action}: ${resource}`
  const prompt = approvalPrompt(request)
  if (prompt?.title !== text || /[\p{Cc}\p{Cf}]/u.test(text)) return null
  if (request.action === "shell") {
    // The scanner may omit e.g. a leading cd. Require the exact command, in this project's directory.
    const source = request.source
    if (source?.type !== "tool") return null
    const message = session.message.list(request.sessionID)?.find(item => item.id === source.messageID)
    const tool = message?.content.find(part => part.type === "tool" && part.id === source.id)
    if (tool?.name !== "shell" || tool.state.status !== "running") return null
    const input = tool.state.input
    if (input.command !== resource || input.workdir || input.background || input.persistent) return null
  }
  return { ...prompt, allow_always: false }
}

function question(form) {
  if (form.metadata?.kind !== "question") return null
  for (const field of form.fields) {
    const labels = (field.options ?? []).map(option => option.label)
    if (new Set(labels).size !== labels.length || labels.some(label => label !== label.trim())) return null
  }
  const fields = form.fields.map(field => ({ ...field, title: field.description || field.title }))
  return formPrompt({ ...form, fields }) ?? null
}

// A child view shows its descendants but not the other branches of the same conversation.
function subtree(session, id) {
  const children = new Map()
  for (const member of session.family(id)) {
    const parent = session.get(member)?.parentID
    if (!parent) continue
    if (!children.has(parent)) children.set(parent, [])
    children.get(parent).push(member)
  }
  const visible = new Set([id])
  for (const owner of visible) for (const child of children.get(owner) ?? []) visible.add(child)
  return visible
}

// The service sees every chat. Only the terminal knows which one this AoE pane displays.
function current(ctx) {
  const route = ctx.ui.router.current()
  if (route.type !== "session" || !route.sessionID) return
  const session = ctx.data.session
  const id = route.sessionID
  for (const owner of subtree(session, id)) {
    const request = session.permission.list(owner)?.[0]
    if (request?.sessionID === owner) return { owner, status: "waiting", prompt: approval(session, request) }
    const form = session.form.list(owner)?.[0]
    if (form?.sessionID === owner) return { owner, status: "waiting", prompt: question(form), form }
  }
  const idle = session.status(id) === "idle"
  const failed = session.get(id)?.outcome === "failed"
  return { owner: id, status: idle ? (failed ? "error" : "idle") : "running", prompt: null }
}

export default Plugin.define({
  id: "personal.aoe-status",
  async setup(ctx) {
    const instance = resolveInstanceId(process.env, runSync)
    if (!instance || !isSupportedVersion(ctx.app.version)) return
    const uid = process.getuid()
    const { root, dir, managed } = integrationPaths(process.env, uid, instance)
    if (!await ensurePrivateDirectories(root, dir, uid, managed)) return

    let revision = Date.now()
    let published, lastWrite = 0, closed = false, busy = false
    async function clear() {
      const report = readSnapshot(dir, uid, instance)
      if (report?.writer_pid === process.pid && report.revision === revision)
        await unlink(join(dir, SNAPSHOT_NAME)).catch(() => {})
      published = undefined
    }

    async function sync() {
      const state = current(ctx)
      if (!state) {
        if (published) await clear()
        return
      }
      const { owner, status, prompt, form } = state
      const key = JSON.stringify([owner, status, prompt])
      const changed = key !== published
      if (changed) revision++
      const report = {
        schema_version: SNAPSHOT_SCHEMA_VERSION, instance_id: instance, writer_pid: process.pid,
        provider_version: ctx.app.version, provider_session_id: owner, revision, status, prompt,
        reply_keys: prompt ? [REPLY_KEY] : [],
      }
      if (changed || Date.now() - lastWrite >= HEARTBEAT_MS) {
        await writeSnapshot(dir, report)
        published = key
        lastWrite = Date.now()
        return
      }
      if (!prompt) return
      // The upstream reader checks pane, process, session, revision, prompt and answer.
      const reply = readReply(dir, uid, report)
      if (!reply) return
      const session = ctx.data.session
      const call = providerReply(prompt, reply)
      if (call?.kind === "approval") {
        await session.permission.reply({ sessionID: owner, requestID: prompt.id, decision: call.choice })
      } else if (call?.kind === "question" && form) {
        const plan = planFormReply(report, form, reply.response.answers)
        if (!plan) return
        await session.form.reply(plan)
      } else return
      await clear()
      await unlink(join(dir, REPLY_NAME)).catch(() => {})
    }

    async function tick() {
      if (closed || busy) return
      busy = true
      try {
        await sync()
      } catch {
        // A missing hook or a rejected answer must not interrupt OpenCode.
      } finally {
        busy = false
        if (closed) await clear()
      }
    }
    const timer = setInterval(tick, REPLY_POLL_MS)
    timer.unref()
    return () => {
      closed = true
      clearInterval(timer)
      if (!busy) return clear()
    }
  },
})
