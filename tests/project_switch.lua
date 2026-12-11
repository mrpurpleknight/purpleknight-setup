local confirm = dofile("nvim/lua/plugins/projects.lua")[1].opts.picker.sources.projects.confirm
local initial = vim.fn.getcwd()
local project = vim.fn.tempname()
vim.fn.mkdir(project, "p")
local file = project .. "/draft.txt"
local opened = false
Snacks = { explorer = { open = function() opened = true end } }
local picker = { close = function() end }

local ok, err = pcall(function()
  vim.fn.writefile({ "saved" }, file)
  vim.cmd.edit(vim.fn.fnameescape(file))
  local draft = vim.api.nvim_get_current_buf()
  vim.api.nvim_buf_set_lines(draft, 0, -1, false, { "unsaved draft" })
  vim.cmd.enew()
  confirm(picker, { file = project })
  assert(vim.fn.getcwd() == initial and not opened)
  assert(vim.bo[draft].modified and vim.api.nvim_buf_get_lines(draft, 0, -1, false)[1] == "unsaved draft")
  assert(vim.fn.readfile(file)[1] == "saved")

  vim.api.nvim_set_current_buf(draft)
  vim.cmd.write()
  confirm(picker, { file = project })
  assert(vim.uv.fs_realpath(vim.fn.getcwd()) == vim.uv.fs_realpath(project) and opened)
  assert(vim.fn.readfile(file)[1] == "unsaved draft")
end)
vim.cmd.tcd(vim.fn.fnameescape(initial))
vim.fn.delete(project, "rf")
assert(ok, err)
