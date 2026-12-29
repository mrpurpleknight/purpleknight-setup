import { afterAll, beforeAll, expect, mock, test } from "bun:test"
import { mkdir, mkdtemp, realpath, rm, symlink, writeFile } from "node:fs/promises"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { pathToFileURL } from "node:url"

const root = await mkdtemp(join(await realpath(tmpdir()), "local-links-"))
const home = join(root, "home")
const directory = join(home, "Project #1")
const image = "Pictures/Art set/comparison.jpg"
mock.module("@opencode/plugin/tui", () => ({ Plugin: { define: plugin => plugin } }))
mock.module("node:os", () => ({ homedir: () => home }))
const { default: plugin } = await import("../opencode/plugins/local-links/tui.js")

beforeAll(async () => {
  await mkdir(join(directory, "Pictures/Art set"), { recursive: true })
  await writeFile(join(directory, image), "")
  for (const name of ["100%.jpg", "a%20b.jpg", "a b.jpg"]) await writeFile(join(directory, name), "")
  await writeFile(join(root, "outside.jpg"), "")
  await symlink(join(root, "outside.jpg"), join(directory, "shortcut.jpg"))
})

afterAll(async () => {
  await rm(root, { recursive: true, force: true })
})

function click(href) {
  const { promise, resolve } = Promise.withResolvers()
  const renderer = {
    sendMouseEvent: () => resolve("delegated"),
    getLinkAt: () => href,
    getSelection: () => ({ isStart: true, behavior: "cell" }),
  }
  const context = {
    renderer,
    location: { directory: home },
    ui: {
      dialog: { confirm({ message }) { resolve(message); return false } },
      toast: { show() { resolve("blocked") } },
    },
  }
  const stop = plugin.setup(context)
  context.location = { directory }
  renderer.sendMouseEvent(null, { type: "up", button: 0, isDragging: true, modifiers: {} })
  stop()
  return promise
}

test("resolve relative links against the current chat, including spaces and escapes", async () => {
  const expected = `Anteprima\n${join(directory, image)}`
  expect(await click(image)).toBe(expected)
  expect(await click("./Pictures/Art%20set/comparison.jpg")).toBe(expected)
})

test("absolute paths and file URLs refer to the same file", async () => {
  const path = join(directory, image)
  expect(await click(path)).toBe(`Anteprima\n${path}`)
  expect(await click(pathToFileURL(path).href)).toBe(`Anteprima\n${path}`)
})

test("prefer a literal filename over interpreting percent escapes in a plain path", async () => {
  for (const name of ["100%.jpg", "a%20b.jpg"]) {
    expect(await click(name)).toBe(`Anteprima\n${join(directory, name)}`)
  }
  expect(await click(pathToFileURL(join(directory, "a b.jpg")).href)).toBe(`Anteprima\n${join(directory, "a b.jpg")}`)
})

test("never offer to open files outside home, including symlinks", async () => {
  expect(await click("../../outside.jpg")).toBe("blocked")
  expect(await click("%2e%2e/%2e%2e/outside.jpg")).toBe("blocked")
  expect(await click("shortcut.jpg")).toBe("blocked")
  expect(await click("file://remote/data.jpg")).toBe("blocked")
})

test("leave web links and anchors to OpenCode", async () => {
  for (const link of ["https://example.com/image.jpg", "//example.com/path", "#details", "mailto:a@example.com"]) {
    expect(await click(link)).toBe("delegated")
  }
})
