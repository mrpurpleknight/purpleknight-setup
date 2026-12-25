import { Plugin } from "@opencode/plugin/tui"
import { createEffect } from "solid-js"

// OpenCode offers a new session the last level used with its model. Offer high instead, once for
// each new session and model, so that a level chosen there still applies. Open sessions keep theirs.
export default Plugin.define({
  id: "personal.default-effort",
  setup(ctx) {
    let done: string | undefined
    createEffect(() => {
      const model = ctx.ui.model.current()
      if (ctx.ui.router.current().type !== "home") return void (done = undefined)
      const key = model && `${model.providerID}/${model.modelID}`
      if (!key || key === done || !ctx.ui.model.variant.list().includes("high")) return
      done = key
      if (model.variant !== "high") ctx.ui.model.variant.set("high")
    })
  },
})
