-- AstroNvim's lazy_snapshot pins aerial to "^2.2" (v2.7.0), which breaks on
-- Neovim 0.12 (iter_matches no longer returns single nodes). Track master instead.
---@type LazySpec
return {
  "stevearc/aerial.nvim",
  version = false,
  branch = "master",
}
