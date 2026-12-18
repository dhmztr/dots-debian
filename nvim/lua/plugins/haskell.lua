-- Haskell: HLS through astrolsp / nvim-lspconfig, like every other language,
-- instead of haskell-tools.nvim (astrocommunity.pack.haskell still provides
-- hoogle search, snippets and neotest). One HLS per project.
--
-- HLS: haskell-language-server-wrapper from ghcup or apt (haskell-language-server).
--
-- HLS features that misbehaved and are turned off:
--  * semantic tokens: while the code does not parse, HLS answers with an
--    error ("Rule Failed: GetHieAst") and nvim drops the highlighting until
--    the next successful parse, so colours flickered on and off while typing.
--    Treesitter highlights Haskell anyway.
--  * inlay hints: the only providers were the importLens / explicit-fields
--    plugins, which also spam "-32803 Rule Failed" on non-compiling modules;
--    with them off, an inlay-hint request fails with -32601 (error popup).
--  * .cabal buffers: HLS handles few requests there, so AstroNvim's
--    reference highlight and inlay hints popped up -32601 errors. HLS still
--    reads the .cabal file to build the project; haskell-tools ran a second
--    server just for it.

---@type LazySpec
return {
  { "mrcjkb/haskell-tools.nvim", enabled = false },
  {
    "AstroNvim/astrolsp",
    opts = function(_, opts)
      opts.handlers = opts.handlers or {}
      opts.handlers.hls = nil -- the pack sets false because haskell-tools started HLS
      opts.servers = require("astrocore").list_insert_unique(opts.servers or {}, { "hls" })
      opts.config = opts.config or {}
      opts.config.hls = {
        cmd = { "haskell-language-server-wrapper", "--lsp" },
        filetypes = { "haskell", "lhaskell" },
        settings = {
          haskell = {
            formattingProvider = "fourmolu",
            plugin = {
              importLens = { globalOn = false },
              ["explicit-fields"] = { globalOn = false },
              semanticTokens = { globalOn = false },
            },
          },
        },
        on_init = function(client)
          client.server_capabilities.semanticTokensProvider = nil
          client.server_capabilities.inlayHintProvider = nil
        end,
      }
    end,
  },
}
