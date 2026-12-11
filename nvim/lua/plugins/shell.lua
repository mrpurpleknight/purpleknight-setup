-- Shell (bash/sh): there is no LazyVim extra for shell, so it's wired manually.
-- bash-language-server is the authoritative bash LSP — completion, hover (man
-- pages), go-to-definition for functions/vars — and it surfaces shellcheck
-- diagnostics automatically when shellcheck is on PATH. shfmt (already in your
-- conform formatters) handles formatting. No nvim-lint shellcheck entry on
-- purpose: bashls already reports shellcheck, so a second source would duplicate.
return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        bashls = {},
      },
    },
  },
  {
    "mason.nvim",
    opts = { ensure_installed = { "bash-language-server", "shellcheck", "shfmt" } },
  },
}
