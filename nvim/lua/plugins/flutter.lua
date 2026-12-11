return {
  -- Avoid a DOUBLE dartls: disable LazyVim's lspconfig dartls so only
  -- flutter-tools manages the Dart language server (else: duplicate diagnostics).
  {
    "neovim/nvim-lspconfig",
    opts = { servers = { dartls = { enabled = false } } },
  },
  {
    "nvim-flutter/flutter-tools.nvim",
    ft = "dart",
    dependencies = { "nvim-lua/plenary.nvim" },
    opts = {
      -- Use the Flutter SDK selected by each project's FVM configuration.
      fvm = true,
      -- root_patterns left default { ".git", "pubspec.yaml" }: git-first roots one
      -- analysis context at the Melos monorepo root → cross-package go-to-def works.
      lsp = {
        -- NOTE: lsp.color is deprecated upstream; Neovim 0.12+ renders document
        -- colors natively, so we don't set it.
        settings = {
          showTodos = true,
          completeFunctionCalls = true,
          renameFilesWithClasses = "prompt",
          enableSnippets = true,
          updateImportsOnRename = true,
          -- Dart reads the formatter width from the project's analysis_options.yaml.
        },
      },
      widget_guides = { enabled = true },
      closing_tags = { enabled = true, highlight = "Comment", prefix = "// " },
      dev_log = { enabled = true, open_cmd = "tabedit" },
      -- You have nvim-dap already → Flutter debugging + breakpoints via DAP.
      debugger = { enabled = true, run_via_dap = true, exception_breakpoints = {} },
    },
  },
}
