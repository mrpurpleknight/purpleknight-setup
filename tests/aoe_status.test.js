import { expect, mock, spyOn, test } from "bun:test"
import { mkdtemp, readFile, realpath, rm, writeFile } from "node:fs/promises"
import { tmpdir } from "node:os"
import { join } from "node:path"

mock.module("@opencode/plugin/tui", () => ({ Plugin: { define: plugin => plugin } }))
const { default: plugin } = await import("../opencode/plugins/aoe-status/tui.js")

test("the selected pane alone can answer its current prompt", async () => {
  const dir = await mkdtemp(join(await realpath(tmpdir()), "aoe-status-"))
  const snapshot = join(dir, "integration-agent-of-empires.opencode.json")
  const reply = join(dir, "integration-agent-of-empires.opencode.reply.json")
  const read = async () => JSON.parse(await readFile(snapshot, "utf8"))
  const previous = { AOE_INTEGRATION_DIR: process.env.AOE_INTEGRATION_DIR, AOE_INSTANCE_ID: process.env.AOE_INSTANCE_ID }
  const permissions = [], answers = []
  let route = { type: "session", sessionID: "one" }
  const source = { type: "tool", messageID: "msg", id: "call" }
  let request = { sessionID: "one", id: "permit", action: "shell", resources: ["ls"], save: ["ls *"], source }
  const input = { command: "ls" }
  const form = {
    sessionID: "two", id: "choose", metadata: { kind: "question" },
    fields: [{ type: "string", key: "q", title: "Color", description: "Which color?",
      options: [{ label: "Purple", value: "violet" }] }],
  }
  const session = {
    root: id => id, family: id => [id, "unrelated"], status: () => "running", get: () => ({}),
    message: { list: () => [{ id: "msg", content: [
      { type: "tool", id: "call", name: "shell", state: { status: "running", input } },
    ] }] },
    permission: { list: id => id === "one" ? [request] : [], reply: input => permissions.push(input) },
    form: { list: id => id === "two" ? [form] : [], reply: input => answers.push(input) },
  }
  let tick, close
  const timer = spyOn(globalThis, "setInterval").mockImplementation(fn => {
    tick = fn
    return { unref() {} }
  })
  async function send(report, response) {
    await writeFile(reply, JSON.stringify({
      ...report, prompt_id: report.prompt.id, response_id: crypto.randomUUID(), response,
    }), { mode: 0o600 })
    await tick()
  }
  try {
    process.env.AOE_INTEGRATION_DIR = dir
    process.env.AOE_INSTANCE_ID = "pane1"
    close = await plugin.setup({
      app: { version: "2.7.0" }, data: { session }, ui: { router: { current: () => route } },
    })
    await tick()
    const first = await read()
    expect(first.prompt).toMatchObject({ title: "shell: ls", allow_always: false })
    await send(first, { kind: "approval", choice: "allow_always" })
    expect(permissions).toEqual([])
    route.sessionID = "two"
    await send(first, { kind: "approval", choice: "allow" })
    await tick()
    expect(permissions).toEqual([])
    const second = await read()
    expect(second.prompt.questions[0].question).toBe("Which color?")
    await send(second, { kind: "question", answers: [{ id: "q", selected_options: ["Purple"] }] })
    expect(answers).toEqual([{ sessionID: "two", formID: "choose", answer: { q: "violet" } }])
    form.fields[0].options[0].label = " Purple "
    await tick()
    expect(await read()).toMatchObject({ status: "waiting", prompt: null })
    route = { type: "home" }
    await tick()
    expect(await Bun.file(snapshot).exists()).toBe(false)
    route = { type: "session", sessionID: "one" }
    await tick()
    await send(first, { kind: "approval", choice: "allow" })
    expect(permissions).toEqual([])
    await send(await read(), { kind: "approval", choice: "deny" })
    expect(permissions).toEqual([{ sessionID: "one", requestID: "permit", decision: "reject" }])
    for (const command of ["cd somewhere\nls", "ls", "x".repeat(220)]) {
      input.command = command
      input.workdir = command === "ls" ? "/elsewhere" : undefined
      request = { ...request, id: "unsafe", resources: [command.startsWith("cd") ? "ls" : command] }
      await tick()
      expect(await read()).toMatchObject({ status: "waiting", prompt: null, reply_keys: [] })
    }
    route.sessionID = "child"
    const parents = { child: "root", sibling: "root", grandchild: "child" }
    session.get = id => ({ parentID: parents[id] })
    session.root = () => "root"
    session.family = () => ["root", "sibling", "child", "grandchild"]
    session.form.list = id => ["sibling", "grandchild"].includes(id)
      ? [{ ...form, id: "color-" + id, sessionID: id }] : []
    form.fields[0].options[0].label = "Purple"
    await tick()
    expect(await read()).toMatchObject({ provider_session_id: "grandchild", prompt: { id: "color-grandchild" } })
  } finally {
    close?.()
    timer.mockRestore()
    for (const [key, value] of Object.entries(previous)) {
      if (value === undefined) delete process.env[key]
      else process.env[key] = value
    }
    await rm(dir, { recursive: true, force: true })
  }
})
