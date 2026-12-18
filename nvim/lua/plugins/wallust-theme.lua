return {
  -- 1. install the neopywal plugin
  {
    "RedsXDD/neopywal.nvim",
    name = "neopywal",
    lazy = false, -- theme must load immediately at startup
    priority = 1000, -- very high priority so it loads before the UI
    opts = {
      -- optional: transparent background (true) if the terminal is transparent
      transparent_background = false,
      -- Red means "error" only. The palette's red accents (color1 = keywords,
      -- color4 = variables/titles, color5 = numbers/macros) are swapped for
      -- greys and muted tones here; errors and removed diff lines stay red.
      custom_colors = {
        all = {
          color1 = "#9aa5b1", -- keywords, statements, operators: steel grey
          color9 = "#b4bec9",
          color4 = "#9fb3b8", -- UI accents (titles, matches): grey-teal
          color12 = "#b8c8cc",
          color5 = "#b8a0c8", -- numbers, booleans, macros: muted lavender
          color13 = "#cbb8d8",
          statement = "#9aa5b1",
          conditional = "#9aa5b1",
          loop = "#9aa5b1",
          label = "#9aa5b1",
          exception = "#9aa5b1",
          operator = "#9aa5b1",
          keyword = "#9aa5b1",
          number = "#b8a0c8",
          boolean = "#b8a0c8",
          float = "#b8a0c8",
          preproc = "#b8a0c8",
          include = "#b8a0c8",
          define = "#b8a0c8",
          macro = "#b8a0c8",
          precondit = "#b8a0c8",
          special = "#b8a0c8",
          specialchar = "#b8a0c8",
          variable = "#d4d4d4",
          identifier = "#c8c8c8",
          func = "#d1b391", -- functions: tan
          type = "#8fb0a8",
          structure = "#8fb0a8",
          storageclass = "#8fb0a8",
          typedef = "#8fb0a8",
          string = "#a3b39f",
          tag = "#9aa5b1",
          directory = "#9fb3b8",
          warn = "#d1a052",
          error = "#e0161e",
          diff_removed = "#e0161e",
        },
      },
    },
    config = function(_, opts)
      require("neopywal").setup(opts)
      vim.cmd.colorscheme("neopywal")

      -- Live reload: wallust rewrites this file on every wallpaper change, but a
      -- running nvim only reads it at startup - watch it and re-apply the theme.
      local wal = vim.fn.expand("~/.cache/wal/colors-wal.vim")
      local fse = vim.uv.new_fs_event()
      local function watch()
        fse:start(wal, {}, vim.schedule_wrap(function()
          pcall(function()
            -- Purge every neopywal module, not just one: the palette is cached
            -- in neopywal.lib.palette (which actually reads colors-wal.vim),
            -- so clearing only "neopywal.core" - a module that doesn't even
            -- exist - left the old colors in place and the reload was a no-op.
            for mod in pairs(package.loaded) do
              if mod == "neopywal" or mod:match("^neopywal%.") then
                package.loaded[mod] = nil
              end
            end
            require("neopywal").setup(opts)
            vim.cmd.colorscheme("neopywal")
          end)
          -- editors replace the file (rename), so re-arm the watch on the new inode
          fse:stop()
          vim.defer_fn(watch, 100)
        end))
      end
      if vim.uv.fs_stat(wal) then watch() end
    end,
  },

  -- 2. tell AstroNvim to use this theme as the default
  {
    "AstroNvim/astroui",
    ---@type AstroUIOpts
    opts = {
      colorscheme = "neopywal",
    },
  },
}
