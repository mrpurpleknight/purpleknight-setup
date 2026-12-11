-- navic (LSP breadcrumbs) in the TOP winbar — VS Code / IntelliJ style.
--
-- We deliberately do NOT use the editor.navic extra (removed from lazy.lua):
-- that extra inserts navic into the bottom statusline (lualine_c), and due to
-- plugin-opts load order it kept re-adding navic AFTER our removal ran, leaving
-- a duplicate breadcrumb (top + bottom). So this file is now the SINGLE source
-- of truth for navic — it sets nvim-navic up itself (the same attach hook the
-- extra used) and renders the breadcrumb ONLY in the winbar. No filtering, no
-- ordering races.
return {
  -- nvim-navic: attach to any LSP client that provides document symbols
  -- (basedpyright / vtsls / dartls ...).
  {
    "SmiteshP/nvim-navic",
    lazy = true,
    init = function()
      vim.g.navic_silence = true
    end,
    opts = function()
      Snacks.util.lsp.on({ method = "textDocument/documentSymbol" }, function(buffer, client)
        require("nvim-navic").attach(client, buffer)
      end)
      return {
        separator = " ",
        highlight = true,
        depth_limit = 5,
        icons = LazyVim.config.icons.kinds,
        lazy_update_context = true,
      }
    end,
  },

  -- lualine: render navic in the winbar (top) only — never the statusline.
  {
    "nvim-lualine/lualine.nvim",
    optional = true,
    opts = function(_, opts)
      local navic = { "navic", color_correction = "dynamic" }
      opts.winbar = { lualine_c = { navic } }
      opts.inactive_winbar = { lualine_c = { navic } }
      -- don't draw an (empty) winbar on non-code / special buffers
      opts.options = opts.options or {}
      local disabled = opts.options.disabled_filetypes or {}
      disabled.winbar = {
        "snacks_dashboard",
        "snacks_explorer",
        "snacks_terminal",
        "snacks_picker_list",
        "neo-tree",
        "Outline",
        "trouble",
        "lazy",
        "mason",
        "help",
        "qf",
        "toggleterm",
        "dashboard",
        "alpha",
        "ministarter",
      }
      opts.options.disabled_filetypes = disabled
    end,
  },
}
