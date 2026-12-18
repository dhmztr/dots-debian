-- Mason installs the formatters conform.nvim uses (plugins/conform.lua) on
-- top of what the community packs already ask for.
-- Not from Mason: Haskell's language server and debug adapter (pack.haskell
-- asks for them); Mason needs ghcup / stack to build those and fails on every
-- start without them. HLS comes from ghcup or apt (plugins/haskell.lua).
local skip = { ["haskell-language-server"] = true, ["haskell-debug-adapter"] = true }

---@type LazySpec
return {
  "WhoIsSethDaniel/mason-tool-installer.nvim",
  opts = function(_, opts)
    opts.ensure_installed = vim.tbl_filter(
      function(tool) return not skip[type(tool) == "table" and tool[1] or tool] end,
      require("astrocore").list_insert_unique(
        opts.ensure_installed or {},
        { "stylua", "shfmt", "prettier", "ruff", "fourmolu" }
      )
    )
  end,
}
