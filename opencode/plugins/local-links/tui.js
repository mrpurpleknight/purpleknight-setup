import { Plugin } from "@opencode/plugin/tui"
import { execFile } from "node:child_process"
import { realpath, stat } from "node:fs/promises"
import { homedir } from "node:os"
import { extname, isAbsolute, resolve } from "node:path"
import { fileURLToPath } from "node:url"
import { promisify } from "node:util"

const run = promisify(execFile)
const p7 = "/Volumes/P7/"
const media = new Set([".mp4", ".mov", ".m4v", ".mp3", ".m4a", ".wav"])
const preview = new Set([".png", ".jpeg", ".jpg", ".gif", ".webp", ".pdf", ".heic"])
const unsafe = /[\p{Cc}\p{Cf}]/u
const fileURL = /^file:\/\//i
const otherTarget = /^(?:[a-z][a-z\d+.-]*:|\/\/|[#?])/i

async function localFile(href, directory) {
  if (unsafe.test(href)) throw new Error()
  const home = (await realpath(homedir())) + "/"
  async function checked(path) {
    const root = path.startsWith(p7) ? p7 : home
    if (!path.startsWith(root) || unsafe.test(path)) throw new Error()
    const file = await realpath(path)
    if (!file.startsWith(root) || unsafe.test(file)) throw new Error()
    const info = await stat(file)
    if (!info.isFile() && !(info.isDirectory() && extname(file).toLowerCase() === ".app")) throw new Error()
    return file
  }

  if (fileURL.test(href)) {
    const url = new URL(href)
    if (url.hostname || url.search || url.hash) throw new Error()
    return checked(fileURLToPath(url))
  }
  const base = isAbsolute(href) ? "/" : directory
  if (!base || !isAbsolute(base)) throw new Error()
  try {
    return await checked(resolve(base, href))
  } catch (error) {
    // Markdown can contain either a literal filename or an escaped path.
    if (error.code !== "ENOENT" || !href.includes("%")) throw error
    return checked(resolve(base, decodeURIComponent(href)))
  }
}

async function openLocal(ui, href, directory) {
  const file = await localFile(href, directory)
  const ext = extname(file).toLowerCase()
  const app = media.has(ext) ? "QuickTime Player" : preview.has(ext) ? "Anteprima" : "Finder"
  const args = media.has(ext) ? ["-b", "com.apple.QuickTimePlayerX"]
    : preview.has(ext) ? ["-b", "com.apple.Preview"] : ["-R"]
  const confirmed = await ui.dialog.confirm({
    title: "Apri file locale",
    message: `${app}\n${file}`,
    label: { confirm: app === "Finder" ? "Mostra nel Finder" : "Apri", cancel: "Annulla" },
  })
  if (!confirmed) return
  // A removable volume or link can change while the dialog is open.
  if (await realpath(file) !== file) throw new Error()
  await run("/usr/bin/open", [...args, file])
}

export default Plugin.define({
  id: "personal.local-links",
  setup(context) {
    const { renderer, ui } = context
    // OpenCode 2.6.7 has no link hook. Match its single-click check before dispatch.
    const send = renderer.sendMouseEvent
    if (process.platform !== "darwin" || typeof send !== "function" ||
        typeof renderer.getLinkAt !== "function" || typeof renderer.getSelection !== "function") return
    function dispatch(target, event) {
      if (event.type === "up" && event.button === 0 && event.isDragging &&
          !event.modifiers.ctrl && !event.modifiers.alt && !event.modifiers.shift) {
        const selection = renderer.getSelection()
        if (selection?.isStart && selection.behavior === "cell") {
          const href = renderer.getLinkAt(event.x, event.y)
          if (href && (fileURL.test(href) || !otherTarget.test(href))) {
            void openLocal(ui, href, context.location?.directory).catch(() => ui.toast.show({
              variant: "error", message: "Percorso non disponibile. Sono consentiti solo la cartella utente e P7.",
            }))
            return
          }
        }
      }
      return send.call(this, target, event)
    }
    renderer.sendMouseEvent = dispatch
    return () => {
      if (renderer.sendMouseEvent === dispatch) renderer.sendMouseEvent = send
    }
  },
})
