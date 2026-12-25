return {
  {
    "catppuccin/nvim",
    name = "catppuccin",
    opts = {
      flavour = "macchiato",
      transparent_background = false,
      float = {
        transparent = false,
        solid = false,
      },
      -- Match OpenCode: Mauve borders and headings, and no error red in Markdown text.
      custom_highlights = function(colors)
        local heading_bg = require("catppuccin.utils.colors").darken(colors.mauve, 0.1, colors.base)
        local groups = {
          ["@markup.strong"] = { fg = colors.text, style = { "bold" } },
          ["@markup.italic"] = { fg = colors.yellow, style = { "italic" } },
          FloatBorder = { fg = colors.mauve },
          BlinkCmpMenuBorder = { fg = colors.mauve },
          NoiceCmdlinePopupBorder = { fg = colors.mauve },
          NoiceConfirmBorder = { fg = colors.mauve },
          LineNr = { fg = colors.overlay0 },
          WinSeparator = { fg = colors.surface1 },
        }
        for level = 1, 6 do
          groups["@markup.heading." .. level .. ".markdown"] = { fg = colors.mauve, style = { "bold" } }
          groups["RenderMarkdownH" .. level] = { fg = colors.mauve }
          groups["RenderMarkdownH" .. level .. "Bg"] = { bg = heading_bg }
        end
        return groups
      end,
    },
  },
  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = "catppuccin-macchiato",
    },
  },
}
