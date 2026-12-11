assert(vim.v.errmsg == "", vim.v.errmsg)
assert(vim.g.colors_name == "catppuccin-macchiato", "Personal theme did not load")
local plugins = require("lazy.core.config").plugins
local pins = vim.json.decode(table.concat(vim.fn.readfile(vim.env.PURPLEKNIGHT_PLUGIN_LOCK), "\n"))
assert(vim.tbl_count(plugins) == vim.tbl_count(pins), "Unexpected number of configured plugins")
for name, plugin in pairs(plugins) do
  assert(pins[name], "Configured plugin missing from the repository lockfile: " .. name)
  for _, task in ipairs(plugin._.tasks or {}) do
    if task:has_errors() then
      error(name .. ": " .. task:output(vim.log.levels.ERROR))
    end
  end
end

-- Trigger the same completion setup as the first insert in Kitty. Its native
-- fuzzy matcher is downloaded asynchronously for the current macOS architecture.
require("lazy").load({ plugins = { "blink.cmp" } })
assert(vim.wait(300000, function()
  return package.loaded["blink.cmp.completion"] ~= nil
end), "Timed out waiting for blink.cmp")
assert(require("blink.cmp.fuzzy.rust"), "Native completion matcher did not load")

-- Install the server pinned by copilot.lua before the first editing session.
local server, failure
require("copilot.lsp.installer").ensure("binary", function(err, path)
  failure, server = err, path
end)
assert(vim.wait(750000, function()
  return failure ~= nil or server ~= nil
end), "Timed out waiting for the Copilot language server")
assert(server and vim.fn.executable(server) == 1, failure or "Copilot language server is not executable")
