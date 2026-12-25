import { Plugin } from "@opencode/plugin/tui"

// OpenCode lists a model's levels from the lowest to the highest.
function move(ctx: Plugin.Context, step: 1 | -1) {
  const levels = ctx.ui.model.variant.list()
  const selected = ctx.ui.model.current()
  if (!selected || !levels.length) return
  const location = ctx.location ?? ctx.data.location.default()
  const model = ctx.data.location.model.list(location)
    ?.find(m => m.id === selected.modelID && m.providerID === selected.providerID)
  const settings = model?.settings as { effort?: string; reasoningEffort?: string } | undefined
  // Without an explicit choice, start from the level the model already uses.
  const active = selected.variant ?? settings?.effort ?? settings?.reasoningEffort
    ?? model?.experimental?.defaultVariant ?? "medium"
  const index = levels.indexOf(active)
  const next = index < 0 ? 0 : Math.max(0, Math.min(levels.length - 1, index + step))
  ctx.ui.model.variant.set(levels[next])
}

export default Plugin.define({
  id: "personal.effort-keys",
  setup(ctx) {
    ctx.keymap.layer(() => ({ commands: [
      { id: "effort.raise", title: "Raise effort", group: "Model", bind: "shift+up", run: () => move(ctx, 1) },
      { id: "effort.lower", title: "Lower effort", group: "Model", bind: "shift+down", run: () => move(ctx, -1) },
    ] }))
  },
})
