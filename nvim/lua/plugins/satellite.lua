-- Decorated scrollbar (lewis6991 — the gitsigns author): a thin right-edge bar
-- that projects the WHOLE buffer onto the window edge, surfacing what's
-- off-screen. Your left gutter signs + inline diagnostics only mark the lines
-- currently on screen; this answers "are there errors/changes below me I can't
-- see, and how are my search hits spread across the file?".
--
-- All 6 handlers are on by default and reuse data you already produce — no
-- external tools, no extra config:
--   cursor      -> current viewport ("thumb")
--   diagnostic  -> LSP errors/warnings/hints (basedpyright . vtsls . dartls)
--   gitsigns    -> uncommitted add/change/delete hunks (uses gitsigns)
--   search      -> every `/` match's position in the file
--   marks       -> your vim marks (ma, mb, ...)
--   quickfix    -> quickfix entries (grug-far, :cope, LSP refs -> quickfix)
--
-- Right-edge only, so it never collides with your left snacks.statuscolumn.
-- Runtime toggle: :SatelliteDisable / :SatelliteEnable. If a side panel ever
-- shows an unwanted bar, hide it via opts.excluded_filetypes = { "..." }.
return {
  {
    "lewis6991/satellite.nvim",
    event = "VeryLazy",
    opts = {},
  },
}
