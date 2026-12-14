local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
  vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable",
    lazypath,
  })
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  -- GitHub Dark/Light Default theme (load before other UI plugins). The
  -- dark/light variant is chosen to follow the terminal in lua/colorscheme.lua.
  {
    "projekt0n/github-nvim-theme",
    name = "github-theme",
    lazy = false,
    priority = 1000,
    config = function()
      require("github-theme").setup({})
    end,
  },
  -- Lua helper library used by many plugins.
  { "nvim-lua/plenary.nvim",       lazy = true },
  -- Filetype icons for UI plugins.
  { "nvim-tree/nvim-web-devicons", lazy = true },
  -- Syntax-aware parsing: real highlighting, indent, and flash.nvim's treesitter jumps.
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "master",
    lazy = false,
    build = ":TSUpdate",
    config = function()
      require("nvim-treesitter.configs").setup({
        ensure_installed = {
          "lua", "vim", "vimdoc", "bash", "markdown", "markdown_inline", "query", "c_sharp", "xml",
          "javascript", "typescript", "tsx", "json", "yaml", "dockerfile", "html", "css",
        },
        auto_install = true,
        highlight = { enable = true },
      })
    end,
  },

  -- Statusline at the bottom of each window.
  {
    "nvim-lualine/lualine.nvim",
    event = "VeryLazy",
    opts = {
      options = {
        theme = "auto",
        globalstatus = true,
      },
    },
  },
  -- Popup hints for available keybindings.
  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {},
  },
  -- Fuzzy finder for files, text, buffers, and help.
  {
    "nvim-telescope/telescope.nvim",
    version = false,
    cmd = "Telescope",
    -- Loaded on VeryLazy too so the ui-select override below is active before any
    -- vim.ui.select call (e.g. code actions), not just after :Telescope has run once.
    event = "VeryLazy",
    dependencies = {
      "nvim-lua/plenary.nvim",
      "nvim-telescope/telescope-ui-select.nvim", -- floating popup for vim.ui.select (code actions, etc.)
    },
    config = function()
      require("telescope").setup({
        extensions = {
          ["ui-select"] = require("telescope.themes").get_dropdown({}),
        },
      })
      require("telescope").load_extension("ui-select")
    end,
  },
  -- VS Code-style lightbulb: shows a sign when code actions are available at the cursor.
  {
    "kosayoda/nvim-lightbulb",
    event = "VeryLazy",
    opts = {
      autocmd = { enabled = true },
      sign = { enabled = true, text = "💡" },
    },
  },
  -- Move between Neovim splits and on into Zellij panes at the edge (keymaps
  -- in lua/keymaps.lua; the Zellij half is vim-zellij-navigator in config.kdl).
  {
    "smart-splits-nvim/smart-splits.nvim",
    lazy = true,
    init = function()
      -- Set before load: detection goes by $TERM_PROGRAM, which is Ghostty's.
      vim.g.smart_splits_multiplexer_integration = vim.env.ZELLIJ and "zellij" or false
    end,
    -- Moving past the outer edge does nothing ('wrap' isn't supported with
    -- Zellij); at a Neovim edge the Zellij pane in that direction gets focus.
    opts = { move = { at_edge = "stop" } },
  },
  -- Visual undo history tree toggle.
  {
    "mbbill/undotree",
    cmd = "UndotreeToggle",
  },
  -- Add/change/delete surrounding characters quickly.
  {
    "tpope/vim-surround",
    event = "VeryLazy",
  },
  -- Fast jump/search motions across the current buffer.
  {
    "folke/flash.nvim",
    event = "VeryLazy",
    opts = {},
    keys = {
      { "s", mode = { "n", "x", "o" }, function() require("flash").jump() end,              desc = "Flash jump" },
      { "S", mode = { "n", "x", "o" }, function() require("flash").treesitter() end,        desc = "Flash treesitter" },
      { "r", mode = "o",               function() require("flash").remote() end,            desc = "Remote flash" },
      { "R", mode = { "o", "x" },      function() require("flash").treesitter_search() end, desc = "Treesitter search" },
    },
  },
  -- Auto-close brackets, quotes, and pairs while typing.
  {
    "windwp/nvim-autopairs",
    event = "InsertEnter",
    config = true,
  },
  -- Toggle line/block comments with easy keymaps.
  {
    "numToStr/Comment.nvim",
    event = "VeryLazy",
    opts = {},
  },
  -- Edit the filesystem like a normal buffer; replaces netrw as the file explorer.
  {
    "stevearc/oil.nvim",
    lazy = false,
    dependencies = { "nvim-tree/nvim-web-devicons" },
    opts = {
      default_file_explorer = true,
      view_options = {
        show_hidden = true,
      },
    },
  },
  -- Persistent left sidebar file tree (VS Code Explorer-style), distinct from oil's buffer-editing style.
  {
    "nvim-tree/nvim-tree.lua",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    lazy = false,
    opts = {
      disable_netrw = false,
      hijack_netrw = false, -- oil.nvim already owns netrw
      view = { width = 30, side = "left" },
      renderer = { group_empty = true },
      update_focused_file = { enable = true },
    },
  },
  {
    "romgrk/barbar.nvim",
    dependencies = {
      "nvim-tree/nvim-web-devicons", -- icons
    },
    init = function()
      vim.g.barbar_auto_setup = false
    end,
    config = function()
      require("barbar").setup({
        animation = false, -- faster
        auto_hide = false,
        tabpages = true,
        clickable = true,
        icons = {
          buffer_index = true,
          buffer_number = false,
          button = "",
          diagnostics = {
            [vim.diagnostic.severity.ERROR] = { enabled = true },
            [vim.diagnostic.severity.WARN]  = { enabled = true },
          },
          gitsigns = {
            added = { enabled = true },
            changed = { enabled = true },
            deleted = { enabled = true },
          },
        },
      })
    end,
  },
  -- Completion engine. Not lazy: on load it adds its completion capabilities to
  -- vim.lsp.config("*"), which has to happen before the first server starts.
  {
    "saghen/blink.cmp",
    version = "1.*",
    lazy = false,
    opts = {
      -- "super-tab": Tab selects+accepts, like VS Code/Rider intellisense.
      keymap = { preset = "super-tab" },
      completion = { documentation = { auto_show = true } },
      sources = {
        default = { "lsp", "path", "snippets", "buffer" },
      },
    },
  },
  -- Default server configs (cmd, filetypes, root markers) for vim.lsp.config/
  -- vim.lsp.enable; per-server overrides live in lua/lsp.lua.
  { "neovim/nvim-lspconfig", lazy = false },
  -- Installs language servers and formatters into Neovim's data dir, so they
  -- don't depend on which nvm node version is active. :Mason to browse.
  { "mason-org/mason.nvim", lazy = false, opts = {} },
  {
    "mason-org/mason-lspconfig.nvim",
    lazy = false,
    dependencies = { "mason-org/mason.nvim", "neovim/nvim-lspconfig" },
    opts = {
      -- C# is easy-dotnet's Roslyn (below), not a Mason server.
      ensure_installed = {
        "lua_ls", "bashls", "ts_ls", "eslint", "jsonls", "yamlls",
        "dockerls", "docker_compose_language_service", "marksman",
      },
      -- vim.lsp.enable() every installed server, except formatters Mason also
      -- maps to an LSP (stylua has an --lsp mode; conform runs it instead).
      automatic_enable = { exclude = { "stylua" } },
    },
  },
  {
    "WhoIsSethDaniel/mason-tool-installer.nvim",
    lazy = false,
    dependencies = { "mason-org/mason.nvim" },
    opts = { ensure_installed = { "prettier", "stylua", "shfmt" } },
  },
  -- JSON/YAML schemas (package.json, tsconfig, compose, GitHub workflows...)
  -- for jsonls/yamlls; required from lua/lsp.lua.
  { "b0o/SchemaStore.nvim", lazy = true },
  -- Formatting. On save it only runs a formatter the project opts into
  -- (a prettier/stylua config or an .editorconfig for shfmt), so work repos
  -- don't get reformatted wholesale; <leader>cf formats on demand and falls
  -- back to the language server (Roslyn for C#).
  {
    "stevearc/conform.nvim",
    event = "BufWritePre",
    cmd = "ConformInfo",
    keys = {
      {
        "<leader>cf",
        function() require("conform").format({ async = true, lsp_format = "fallback" }) end,
        mode = { "n", "v" },
        desc = "Format buffer/selection",
      },
    },
    config = function()
      local web = { "prettier" }
      require("conform").setup({
        formatters_by_ft = {
          lua = { "stylua" },
          sh = { "shfmt" },
          bash = { "shfmt" },
          javascript = web, javascriptreact = web, typescript = web, typescriptreact = web,
          json = web, jsonc = web, yaml = web, markdown = web, css = web, scss = web, html = web,
        },
        formatters = {
          prettier = { require_cwd = true },
          stylua = { require_cwd = true },
          shfmt = {
            condition = function(_, ctx)
              return vim.fs.find(".editorconfig", { path = ctx.dirname, upward = true })[1] ~= nil
            end,
          },
        },
        format_on_save = function()
          if vim.g.disable_autoformat then return end
          return { timeout_ms = 1000, lsp_format = "never" }
        end,
      })
      vim.api.nvim_create_user_command("FormatToggle", function()
        vim.g.disable_autoformat = not vim.g.disable_autoformat
        vim.notify("Format on save " .. (vim.g.disable_autoformat and "off" or "on"))
      end, { desc = "Toggle format on save" })
    end,
  },
  -- Git change markers in the sign column, hunk navigation/staging and blame
  -- (also feeds barbar's per-buffer git counts).
  {
    "lewis6991/gitsigns.nvim",
    event = { "BufReadPre", "BufNewFile" },
    opts = {
      on_attach = function(buf)
        local gs = require("gitsigns")
        local function map(mode, lhs, rhs, desc)
          vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = desc })
        end
        map("n", "]h", function() gs.nav_hunk("next") end, "Next git hunk")
        map("n", "[h", function() gs.nav_hunk("prev") end, "Previous git hunk")
        map("n", "<leader>hs", gs.stage_hunk, "Stage hunk")
        map("n", "<leader>hr", gs.reset_hunk, "Reset hunk")
        map("v", "<leader>hs", function() gs.stage_hunk({ vim.fn.line("."), vim.fn.line("v") }) end, "Stage lines")
        map("v", "<leader>hr", function() gs.reset_hunk({ vim.fn.line("."), vim.fn.line("v") }) end, "Reset lines")
        map("n", "<leader>hp", gs.preview_hunk, "Preview hunk")
        map("n", "<leader>hb", function() gs.blame_line({ full = true }) end, "Blame line")
        map("n", "<leader>hB", gs.toggle_current_line_blame, "Toggle inline blame")
        map("n", "<leader>hd", gs.diffthis, "Diff against index")
      end,
    },
  },
  -- .NET/C# IDE layer: Roslyn LSP, build/run/watch, test runner, NuGet, DAP registration.
  {
    "GustavEikaas/easy-dotnet.nvim",
    ft = { "cs", "fsproj", "csproj", "sln", "slnx", "fs" },
    cmd = "Dotnet",
    dependencies = { "nvim-lua/plenary.nvim" },
    config = function()
      require("easy-dotnet").setup({
        lsp = {
          config = {
            capabilities = require("lsp").capabilities(),
          },
        },
        debugger = { enabled = true },
        test_runner = { viewmode = "float" },
        picker = "telescope",
      })
    end,
  },
  -- Debug Adapter Protocol client; easy-dotnet.nvim auto-registers the netcoredbg configs onto this.
  {
    "mfussenegger/nvim-dap",
    keys = {
      { "<F5>", function() require("dap").continue() end,   desc = "DAP: Continue" },
      { "<F9>", function() require("dap").toggle_breakpoint() end, desc = "DAP: Toggle breakpoint" },
      { "<F10>", function() require("dap").step_over() end, desc = "DAP: Step over" },
      { "<F11>", function() require("dap").step_into() end, desc = "DAP: Step into" },
      { "<S-F11>", function() require("dap").step_out() end, desc = "DAP: Step out" },
    },
  },
  -- Visual UI (breakpoints, scopes, stack, REPL) for nvim-dap.
  {
    "rcarriga/nvim-dap-ui",
    dependencies = { "mfussenegger/nvim-dap", "nvim-neotest/nvim-nio" },
    keys = {
      { "<leader>du", function() require("dapui").toggle() end, desc = "Toggle DAP UI" },
    },
    config = function()
      local dap, dapui = require("dap"), require("dapui")
      dapui.setup()
      dap.listeners.after.event_initialized["dapui_config"] = function()
        dapui.open()
      end
      dap.listeners.before.event_terminated["dapui_config"] = function()
        dapui.close()
      end
      dap.listeners.before.event_exited["dapui_config"] = function()
        dapui.close()
      end
    end,
  },
}, {
  -- Separate from the VSCode set's lazy-lock-vscode.json: lazy rewrites its
  -- lockfile with only the current spec's plugins, so a shared one flip-flops.
  lockfile = vim.fn.stdpath("config") .. "/lazy-lock.json",
  checker = { enabled = false },
})
