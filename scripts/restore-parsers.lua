local data = vim.fn.stdpath("data")
vim.env.PATH = data .. "/mason/bin:" .. vim.env.PATH
vim.opt.rtp:prepend(data .. "/lazy/nvim-treesitter")
local expected = require("nvim-treesitter.parsers")
local languages = vim.json.decode(vim.env.PURPLEKNIGHT_PARSERS)

local function current(language)
  local library = data .. "/site/parser/" .. language .. ".so"
  local revision = data .. "/site/parser-info/" .. language .. ".revision"
  return vim.fn.filereadable(library) == 1
    and vim.fn.filereadable(revision) == 1
    and vim.fn.readfile(revision)[1] == expected[language].install_info.revision
end

local missing = vim.tbl_filter(function(language)
  return not current(language)
end, languages)
if #missing > 0 then
  require("nvim-treesitter").install(missing, { force = true, summary = true }):wait()
end
for _, language in ipairs(languages) do
  assert(current(language), "Missing or incorrect parser revision for " .. language)
  assert(vim.treesitter.language.add(language, { path = data .. "/site/parser/" .. language .. ".so" }))
end
