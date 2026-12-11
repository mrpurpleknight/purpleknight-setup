-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua

-- Root detection — prefer .git so monorepos root at the top level
vim.g.root_spec = { { ".git" }, "lsp", "cwd" }

-- Disable unused providers
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0

-- Select the Python language server before LazyVim loads its language settings.
vim.g.lazyvim_python_lsp = "basedpyright"

vim.filetype.add({ extension = { gdshaderinc = "gdshader" } })

local fallback_jdk = vim.env.PURPLEKNIGHT_JAVA_HOME
if (vim.env.JAVA_HOME or "") == "" and fallback_jdk and vim.fn.executable(fallback_jdk .. "/bin/java") == 1 then
  local java = vim.fn.exepath("java")
  local has_registered_jdk = java == "/usr/bin/java" and vim.system({ "/usr/libexec/java_home" }):wait().code == 0
  if java == "" or (java == "/usr/bin/java" and not has_registered_jdk) then
    vim.env.JAVA_HOME = fallback_jdk
    vim.env.PATH = fallback_jdk .. "/bin:" .. vim.env.PATH
  end
end
