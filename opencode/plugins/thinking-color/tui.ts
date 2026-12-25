import { Plugin } from "@opencode/plugin/tui"
import { MarkdownRenderable, Renderable, RGBA, SyntaxStyle } from "@opentui/core"

// Between Catppuccin Macchiato Mauve (headings) and Red (errors), so it reads as neither.
const COLOR = RGBA.fromHex("#d793d1")

// Themes have no reasoning color. In a session only reasoning is Markdown drawn in the muted color,
// so repaint those blocks and leave all other muted text alone.
export default Plugin.define({
  id: "personal.thinking-color",
  setup(ctx) {
    let style: SyntaxStyle | undefined
    const styleFrom = (source: SyntaxStyle) => SyntaxStyle.fromStyles(
      Object.fromEntries(source.getRegisteredNames().map((name) => [name, { ...source.getStyle(name), fg: COLOR }])),
      ctx.renderer.nativeScene,
    )
    const repaint = async () => {
      for (const node of Renderable.renderablesByNumber.values()) {
        if (!(node instanceof MarkdownRenderable) || !node.fg?.equals(ctx.theme.text.muted)) continue
        node.syntaxStyle = style ??= styleFrom(node.syntaxStyle)
        node.fg = COLOR
      }
    }
    ctx.renderer.setFrameCallback(repaint)
    return () => ctx.renderer.removeFrameCallback(repaint)
  },
})
