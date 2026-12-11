-- Peek window (IntelliJ "Quick Definition" / VSCode peek): preview & edit
-- definitions, references, implementations and type-defs without leaving the
-- current buffer. Additive — your gd/gr (jump + picker list) are unchanged.
-- gp* slightly shadows the niche built-in gp/gP (paste-after-cursor); say the
-- word and I'll move these under <leader>.
return {
  {
    "DNLHC/glance.nvim",
    cmd = "Glance",
    opts = {
      detached = true, -- auto-close the peek when you leave the source buffer
      border = { enable = true },
      hooks = {
        -- If there's only one result, jump straight there instead of opening the list
        before_open = function(results, open, jump, method)
          if #results == 1 then
            jump(results[1])
          else
            open(results)
          end
        end,
      },
    },
    keys = {
      { "gpd", "<cmd>Glance definitions<cr>", desc = "Peek Definitions" },
      { "gpr", "<cmd>Glance references<cr>", desc = "Peek References" },
      { "gpi", "<cmd>Glance implementations<cr>", desc = "Peek Implementations" },
      { "gpy", "<cmd>Glance type_definitions<cr>", desc = "Peek Type Definitions" },
    },
  },
}
