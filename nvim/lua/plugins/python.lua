return {
  -- Python venv selector — pick the right interpreter per project
  {
    "linux-cultist/venv-selector.nvim",
    branch = "main",
    dependencies = { "neovim/nvim-lspconfig" },
    ft = "python",
    opts = {
      options = { enable_default_searches = false },
      search = {
        project_venvs = {
          command = "fd -HIa --full-path --max-depth 3 --color never '/[.]?venv/bin/python$' .",
        },
      },
    },
    keys = {
      { "<leader>cv", "<cmd>VenvSelect<cr>", desc = "Select Python Venv", ft = "python" },
    },
  },

  -- Project-specific type checking settings take precedence over these defaults.
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        basedpyright = {
          -- The installer provides basedpyright on PATH.
          -- mason=false stops LazyVim re-installing it via Mason on every start.
          mason = false,
          settings = {
            basedpyright = {
              analysis = {
                -- Fallback strictness for repos without a [tool.pyright].
                typeCheckingMode = "standard",
                -- The inlay hints you wanted (label.png): inferred variable
                -- types, return types, and call-argument names, shown dimmed.
                inlayHints = {
                  variableTypes = true,
                  callArgumentNames = true,
                  functionReturnTypes = true,
                  genericTypes = true,
                },
              },
            },
            python = {
              venvPath = ".",
              venv = ".venv",
            },
          },
        },
      },
    },
  },
}
