import { afterAll, beforeAll, expect, mock, test } from "bun:test"
import { realpathSync, statSync } from "node:fs"
import { mkdir, mkdtemp, realpath, rm, symlink, writeFile } from "node:fs/promises"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { pathToFileURL } from "node:url"

const root = await mkdtemp(join(await realpath(tmpdir()), "local-links-"))
const home = join(root, "home")
const directory = join(home, "Project #1")
const image = "Pictures/Art set/comparison.jpg"
const movie = "/Volumes/P7/Art set/video.mp4"
const app = "/Volumes/P7/Game.app"
// Mount the test volumes inside the fixture, never on a real disk.
const diskPath = path => path.startsWith("/Volumes/") ? join(root, path) : path
mock.module("node:fs/promises", () => ({
  async realpath(path) {
    const file = realpathSync.native(diskPath(path))
    return file.startsWith(`${root}/Volumes/`) ? file.slice(root.length) : file
  },
  stat: async path => statSync(diskPath(path)),
}))
const open = mock()
mock.module("node:child_process", () => ({ execFile: open }))
mock.module("@opencode/plugin/tui", () => ({ Plugin: { define: plugin => plugin } }))
mock.module("node:os", () => ({ homedir: () => home }))
const { default: plugin } = await import("../opencode/plugins/local-links/tui.js")

beforeAll(async () => {
  await mkdir(join(directory, "Pictures/Art set"), { recursive: true })
  await writeFile(join(directory, image), "")
  for (const name of ["100%.jpg", "a%20b.jpg", "a b.jpg"]) await writeFile(join(directory, name), "")
  await writeFile(join(root, "outside.jpg"), "")
  await symlink(join(root, "outside.jpg"), join(directory, "shortcut.jpg"))
  await mkdir(diskPath("/Volumes/P7/Art set"), { recursive: true })
  await mkdir(diskPath(app))
  await writeFile(diskPath(movie), "")
  await mkdir(diskPath("/Volumes/P70"))
  await writeFile(diskPath("/Volumes/P70/other.jpg"), "")
  await symlink(join(root, "outside.jpg"), diskPath("/Volumes/P7/shortcut.jpg"))
})

afterAll(async () => {
  await rm(root, { recursive: true, force: true })
})

function click(href, confirm = false) {
  const { promise, resolve } = Promise.withResolvers()
  let prompt
  open.mockImplementation((command, args, done) => {
    resolve({ prompt, command, args })
    done(null)
  })
  const renderer = {
    sendMouseEvent: () => resolve("delegated"),
    getLinkAt: () => href,
    getSelection: () => ({ isStart: true, behavior: "cell" }),
  }
  const context = {
    renderer,
    location: { directory: home },
    ui: {
      dialog: { confirm({ message }) {
        prompt = message
        // The mocked filesystem completes in microtasks. Let the click finish after cancellation.
        if (!confirm) setImmediate(() => resolve(message))
        return typeof confirm === "function" ? confirm() : confirm
      } },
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

test("ask before opening P7 media from a path or escaped file URL", async () => {
  open.mockClear()
  expect(await click(movie)).toBe(`QuickTime Player\n${movie}`)
  expect(open).not.toHaveBeenCalled()
  expect(await click(pathToFileURL(movie).href, true)).toEqual({
    prompt: `QuickTime Player\n${movie}`, command: "/usr/bin/open", args: ["-b", "com.apple.QuickTimePlayerX", movie],
  })
})

test("reveal a confirmed application bundle in Finder without launching it", async () => {
  expect(await click(pathToFileURL(app).href, true)).toEqual({
    prompt: `Finder\n${app}`, command: "/usr/bin/open", args: ["-R", app],
  })
  expect(await click("/Volumes/P7/Art set")).toBe("blocked")
})

test("never offer files outside the allowed folders, including symlink escapes", async () => {
  expect(await click("../../outside.jpg")).toBe("blocked")
  expect(await click("%2e%2e/%2e%2e/outside.jpg")).toBe("blocked")
  expect(await click("shortcut.jpg")).toBe("blocked")
  expect(await click("/Volumes/P7/shortcut.jpg")).toBe("blocked")
  expect(await click("/Volumes/P70/other.jpg")).toBe("blocked")
  expect(await click("file:///Volumes/P7/%2e%2e/P70/other.jpg")).toBe("blocked")
  expect(await click("file://remote/data.jpg")).toBe("blocked")
})

test("do not follow a link swapped in during confirmation", async () => {
  const path = "/Volumes/P7/frame.jpg"
  await writeFile(diskPath(path), "")
  open.mockClear()
  expect(await click(path, async () => {
    await rm(diskPath(path))
    await symlink(join(root, "outside.jpg"), diskPath(path))
    return true
  })).toBe("blocked")
  expect(open).not.toHaveBeenCalled()
})

test("leave web links and anchors to OpenCode", async () => {
  for (const link of ["https://example.com/image.jpg", "//example.com/path", "#details", "mailto:a@example.com"]) {
    expect(await click(link)).toBe("delegated")
  }
})
