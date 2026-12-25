import { Plugin } from "@opencode/plugin"

// Start every model at high. The level chosen for a session or an agent still wins.
export default Plugin.define({
  id: "personal.default-effort",
  async setup(ctx) {
    await ctx.model.transform((editor) => {
      for (const model of editor.list()) {
        const high = model.variants.find((variant) => variant.id === "high")
        if (!high) continue
        editor.update(model.providerID, model.id, (draft) => {
          draft.settings = { ...draft.settings, ...high.settings }
        })
      }
    })
  },
})
