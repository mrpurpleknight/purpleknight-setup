-- TypeScript/React: turn ON the inlay hints LazyVim ships OFF, to match the
-- IntelliJ / label.png "dimmed inferred types" experience. Deep-merges with
-- LazyVim's vtsls settings (return types / param types are already on).
return {
  {
    "jay-babu/mason-nvim-dap.nvim",
    -- Existing machines can still have Microsoft's retired Chrome adapter installed.
    opts = { handlers = { chrome = function() end } },
  },
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        vtsls = {
          settings = {
            typescript = {
              inlayHints = {
                variableTypes = { enabled = true, suppressWhenTypeMatchesName = true },
                parameterNames = { enabled = "all" },
                parameterTypes = { enabled = true },
                propertyDeclarationTypes = { enabled = true },
                functionLikeReturnTypes = { enabled = true },
                enumMemberValues = { enabled = true },
              },
            },
            javascript = {
              inlayHints = {
                variableTypes = { enabled = true, suppressWhenTypeMatchesName = true },
                parameterNames = { enabled = "all" },
                parameterTypes = { enabled = true },
                propertyDeclarationTypes = { enabled = true },
                functionLikeReturnTypes = { enabled = true },
                enumMemberValues = { enabled = true },
              },
            },
            -- Stop truncating long hints at 30 chars so you see full inferred types
            vtsls = { experimental = { maxInlayHintLength = 50 } },
          },
        },
      },
    },
  },
}
