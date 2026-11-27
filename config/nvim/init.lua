-----------------------------------------------------------
-- BASIC OPTIONS
-----------------------------------------------------------
vim.g.mapleader = " "
vim.o.number = true
vim.o.relativenumber = true
vim.o.termguicolors = true
vim.o.wrap = true
-- vim.o.colorcolumn = "80"
vim.api.nvim_set_hl(0, "VirtColumn", { fg = "#3a3a4a", bg = "None" })
-- vim.o.textwidth = 72
vim.o.swapfile = false
vim.o.ignorecase = true
vim.o.smartindent = true
vim.o.tabstop = 4
vim.o.shiftwidth = 4
vim.o.signcolumn = "yes:1" -- diagnostics/marks slot; git gets its own fixed slot via statuscolumn below
vim.o.clipboard = "unnamedplus"
vim.o.expandtab = true

-----------------------------------------------------------
-- STATUSCOLUMN: fixed slots so signs don't shift the line
-- number around depending on what's present on a line.
-- layout: [git (always col 1)] [diagnostics (always col 2)] [number]
-----------------------------------------------------------
function _G.Statuscolumn()
    local ok, gitsigns = pcall(require, "gitsigns")
    local git_col = (ok and gitsigns.statuscolumn()) or "  "
    return git_col .. "%s%=%{v:relnum==0?v:lnum:v:relnum} "
end
vim.o.statuscolumn = "%!v:lua.Statuscolumn()"

-----------------------------------------------------------
-- LAZY (PLUGIN MANAGER)
-----------------------------------------------------------
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
    vim.fn.system({
        "git", "clone", "--filter=blob:none",
        "https://github.com/folke/lazy.nvim.git", lazypath
    })
end
vim.opt.rtp:prepend(lazypath)

-----------------------------------------------------------
-- PLUGINS
-----------------------------------------------------------
require("lazy").setup({
    -----------------------------------------------------------
    -- FORMATTING (Conform)
    -----------------------------------------------------------
    {
        "stevearc/conform.nvim",
        event = { "BufWritePre" },
        cmd = { "ConformInfo" },
        opts = {
            formatters_by_ft = {
                lua = { "stylua" },
                rust = { "rustfmt" },
                cpp = { "clang-format" },
                c = { "clang-format" },
                python = { "black", "pyright" },
                json = { "prettier" },
                -- Use a sub-list to run only the first available formatter
                javascript = { "prettierd", "prettier", stop_after_first = true },
                -- *.cf files get ft=cf3 from the vim_cf3 plugin
                cf3 = { "cfengine-format" },
                cfengine = { "cfengine-format" },
            },
            formatters = {
                ["clang-format"] = {
                    -- Use .clang-format file from project root if it exists
                    prepend_args = function(self, ctx)
                        -- Search for .clang-format in current directory and parent directories
                        local clang_format = vim.fn.findfile(".clang-format", ".;")
                        if clang_format ~= "" then
                            return { "--style=file:" .. vim.fn.fnamemodify(clang_format, ":p") }
                        end
                        return {}
                    end,
                },
                ["cfengine-format"] = {
                    command = "cfengine",
                    args = { "format", "$FILENAME" },
                    -- `cfengine format` rewrites the file on disk rather than
                    -- printing to stdout, so format via a temp file
                    stdin = false,
                },
            },
            -- format_on_save = {
            -- 	timeout_ms = 1000,
            -- 	lsp_fallback = true,
            -- },
        },
    },

    -----------------------------------------------------------
    -- THIN COLORCOLUMN
    -----------------------------------------------------------
    {
        "lukas-reineke/virt-column.nvim",
        opts = {
            char = "│",
            virtcolumn = "72, 80, 100",
            highlight = "VirtColumn",
        },
    },

    -----------------------------------------------------------
    -- UI + THEME
    -----------------------------------------------------------
    {
        "vague2k/vague.nvim",
        lazy = false,
        priority = 1000,
        config = function()
            require("vague").setup({ transparent = true })
            vim.cmd("colorscheme vague")
        end
    },

    -----------------------------------------------------------
    -- STATUSLINE
    -----------------------------------------------------------
    {
        "nvim-lualine/lualine.nvim",
        dependencies = { "nvim-tree/nvim-web-devicons" },
        opts = {
            options = {
                theme = "auto",
                component_separators = { left = "", right = "" },
                section_separators = { left = "", right = "" },
                globalstatus = true,
            },
            sections = {
                lualine_a = { "mode" },
                lualine_b = { "branch", "diff", "diagnostics" },
                lualine_c = { { "filename", path = 1 } }, -- relative path
                lualine_x = { "filetype" },
                lualine_y = { "progress" },
                lualine_z = { "location" },
            },
        },
    },

    -----------------------------------------------------------
    -- FILETREE
    -----------------------------------------------------------
    {
        "stevearc/oil.nvim",
        opts = {
            float = { border = "rounded", max_width = 0.7, max_height = 0.6 },
            lsp_file_methods = { enabled = true },
            win_options = {
                -- oil-git-status needs two sign-column slots (index + worktree);
                -- opt out of the global custom statuscolumn so it renders normally
                signcolumn = "yes:2",
                statuscolumn = "",
            },
            view_options = {
                -- Show files and directories that start with "."
                show_hidden = true,
            }
        },
    },
    {
        "refractalize/oil-git-status.nvim",
        dependencies = { "stevearc/oil.nvim" },
        config = true,
    },

    -----------------------------------------------------------
    -- GITSIGNS (colored added/changed/removed markers)
    -----------------------------------------------------------
    {
        "lewis6991/gitsigns.nvim",
        event = { "BufReadPre", "BufNewFile" },
        opts = {
            signs = {
                add          = { text = "▐" },
                change       = { text = "▐" },
                delete       = { text = "_" },
                topdelete    = { text = "‾" },
                changedelete = { text = "▐" },
                untracked    = { text = "▐" },
            },
        },
    },

    -----------------------------------------------------------
    -- TELESCOPE
    -----------------------------------------------------------
    {
        "nvim-telescope/telescope.nvim",
        branch = "0.1.x",
        dependencies = {
            "nvim-lua/plenary.nvim",
            "nvim-tree/nvim-web-devicons",
            "nvim-telescope/telescope-ui-select.nvim",
            "LinArcX/telescope-env.nvim",
        },
        config = function()
            local telescope = require("telescope")
            telescope.setup({
                defaults = {
                    sorting_strategy = "ascending",
                    layout_config = { prompt_position = "top" },
                    preview = { treesitter = false, },
                },
            })
            telescope.load_extension("ui-select")
            telescope.load_extension("env")
        end
    },

    -----------------------------------------------------------
    -- TREESITTER
    -----------------------------------------------------------
    {
        "nvim-treesitter/nvim-treesitter",
        build = ":TSUpdate",
        opts = { highlight = { enable = true } },
    },

    -----------------------------------------------------------
    -- LSP + AUTOCOMPLETE + SNIPPETS
    -----------------------------------------------------------
    {
        "neovim/nvim-lspconfig",
        dependencies = {
            "williamboman/mason.nvim",
            "williamboman/mason-lspconfig.nvim",
            "hrsh7th/nvim-cmp",
            "hrsh7th/cmp-nvim-lsp",
            "hrsh7th/cmp-buffer",
            "hrsh7th/cmp-path",
            "L3MON4D3/LuaSnip",
        },
        config = function()
            -------------------------------------------------------
            -- Mason
            -------------------------------------------------------
            require("mason").setup()
            require("mason-lspconfig").setup({
                ensure_installed = { "lua_ls", "rust_analyzer", "clangd" },
            })

            -------------------------------------------------------
            -- CMP (Autocomplete)
            -------------------------------------------------------
            local cmp = require("cmp")
            cmp.setup({
                snippet = {
                    expand = function(args)
                        require("luasnip").lsp_expand(args.body)
                    end,
                },
                mapping = cmp.mapping.preset.insert({
                    ["<CR>"] = cmp.mapping.confirm({ select = true }),
                    ["<C-Space>"] = cmp.mapping.complete(),
                }),
                sources = cmp.config.sources({
                    { name = "nvim_lsp" },
                    { name = "path" },
                    { name = "buffer" },
                }),
            })

            -------------------------------------------------------
            -- LSP SETUP
            -------------------------------------------------------
            -- local lspconfig = require("lspconfig")
            -- local capabilities = require("cmp_nvim_lsp").default_capabilities()
            --
            -- for _, server in ipairs(require("mason-lspconfig").get_installed_servers()) do
            --   lspconfig[server].setup({
            --     capabilities = capabilities,
            --   })
            -- end

            -------------------------------------------------------
            -- LSP KEYMAPS
            -------------------------------------------------------
            local map = vim.keymap.set
            map("n", "<leader>lf", function()
                require("conform").format({
                    lsp_fallback = true, -- Fall back to LSP formatting if no conform formatters are found
                    async = false,       -- Set to true for non-blocking format, but can cause issues if you edit while it runs
                    timeout_ms = 1000,   -- Timeout in milliseconds
                })
            end, { desc = "Format current file with conform" })
            map("v", "<leader>lf", function()
                require("conform").format({
                    lsp_fallback = true,
                    async = false,
                    timeout_ms = 1000,
                })
            end, { desc = "Format selected text with conform" })
            map("n", "<leader>la", vim.lsp.buf.code_action, { desc = "Quick fix" })
            map("n", "<leader>ld", vim.lsp.buf.definition, { desc = "Goto definition" })
            map("n", "<leader>lu", vim.lsp.buf.references, { desc = "Goto usages" })
            map("n", "<leader>lq", vim.lsp.buf.hover, { desc = "Hover docstring" })
            map("n", "<leader>li", vim.diagnostic.open_float, { desc = "Hover error" })
            map("n", "<leader>lS", ":Telescope lsp_document_symbols<CR>", { desc = "LSP symbols outline" })
            map("n", "<leader>lr", vim.lsp.buf.rename, { desc = "Rename variable" })
        end
    },


    -------------------------------------------------------
    -- WHICH-KEY
    -------------------------------------------------------
    {
        "folke/which-key.nvim",
        event = "VeryLazy",
        opts = {
            -- your configuration comes here
            -- or leave it empty to use the default settings
            -- refer to the configuration section below
        },
        keys = {
            {
                "<leader>?",
                function()
                    require("which-key").show({ global = false })
                end,
                desc = "Buffer Local Keymaps (which-key)",
            },
        },
    },

    -----------------------------------------------------------
    -- LAZYGIT
    -----------------------------------------------------------
    {
        "kdheepak/lazygit.nvim",
        cmd = "LazyGit",
    },

    -----------------------------------------------------------
    -- GIT BLAME
    -----------------------------------------------------------
    {
        "f-person/git-blame.nvim",
        event = "VeryLazy",
        opts = {
            enabled = false, -- Start with blame disabled
            message_template = " <author> • <date> • <summary>",
            date_format = "%r",
        },
    },

    -----------------------------------------------------------
    -- MARKS
    -----------------------------------------------------------
    { "chentoast/marks.nvim",         config = true },

    -----------------------------------------------------------
    -- TYPST PREVIEW
    -----------------------------------------------------------
    { "chomosuke/typst-preview.nvim", ft = "typst" },

    -----------------------------------------------------------
    -- MARKDOWN PREVIEW (in nvim, off until toggled)
    -----------------------------------------------------------
    {
        "OXY2DEV/markview.nvim",
        cmd = "Markview", -- loaded on first use (keys below), not on every .md
        opts = {
            preview = { enable = false },
            markdown_inline = {
                checkboxes = { -- square nerd-font boxes; the default circles look like bullets
                    checked = { text = "\u{f0c52}", hl = "MarkviewCheckboxChecked", scope_hl = "MarkviewCheckboxChecked" },
                    unchecked = { text = "\u{f0131}", hl = "MarkviewCheckboxUnchecked", scope_hl = "MarkviewCheckboxUnchecked" },
                },
            },
        },
        keys = {
            { "<leader>mp", "<cmd>Markview splitToggle<CR>", desc = "Markdown preview side-by-side" },
            { "<leader>mm", function()
                vim.cmd("Markview attach") -- buffers opened before the first load aren't attached yet
                vim.cmd("Markview toggle")
                -- mermaid diagrams follow the render (quietly a no-op outside kitty)
                local buf = vim.api.nvim_get_current_buf()
                local st = require("markview.state").get_buffer_state(buf, false)
                require("mermaid").set(buf, st ~= nil and st.enable, true)
            end, desc = "Markdown render in place (+ mermaid diagrams)" },
        },
    },

    -----------------------------------------------------------
    -- MERMAID DIAGRAMS (kitty only): mmdr renders, image.nvim shows; see lua/mermaid.lua
    -----------------------------------------------------------
    {
        "3rd/image.nvim",
        lazy = true, -- required by lua/mermaid.lua on first use
        opts = {
            backend = "kitty",
            processor = "magick_cli", -- ImageMagick CLI, no luarocks needed
            integrations = {},        -- only our mermaid images, not every markdown image link
        },
    },

    -----------------------------------------------------------
    -- CFENGINE 3 SYNTAX
    -----------------------------------------------------------
    {
        "neilhwatson/vim_cf3",
        config = function()
            -- Disable all features except syntax highlighting
            vim.g.loaded_cf3_plugin = 1
            vim.g.cf3_fold_enable = 0
        end
    },
})

-----------------------------------------------------------
-- KEYMAPS
-----------------------------------------------------------
local map = vim.keymap.set

-- Conform
map('n', '<Leader>uf', '<cmd>FormatToggle<CR>', { desc = 'Toggle autoformat on save (Global)' })

-- Telescope
local tb = require("telescope.builtin")

local function find_files_toggle_hidden()
    local hidden = false
    local function open(default_text)
        local opts = {}
        local file_entry = require("telescope.make_entry").gen_from_file(opts)
        tb.find_files({
            -- Directories get oil's folder icon instead of devicons' generic file icon
            entry_maker = function(line)
                local entry = file_entry(line)
                if entry and line:sub(-1) == "/" then
                    entry.display = function(e)
                        local icon = "\u{f07b}" -- nf-fa-folder, same as oil
                        local path = require("telescope.utils").transform_path(opts, e.value)
                        return icon .. " " .. path, { { { 0, #icon }, "OilDirIcon" } }
                    end
                end
                return entry
            end,
            -- <C-h> also includes gitignored entries (telescope adds --hidden --no-ignore)
            hidden = hidden,
            no_ignore = hidden,
            -- Directories too (fd marks them with a trailing "/")
            find_command = { "fd", "--type", "f", "--type", "d", "--color", "never", "--exclude", ".git" },
            prompt_title = hidden and "Find Files 👁 hidden + ignored" or "Find Files",
            default_text = default_text,
            attach_mappings = function(prompt_bufnr, map_key)
                local actions = require("telescope.actions")
                local action_state = require("telescope.actions.state")
                local function selected_dir()
                    local entry = action_state.get_selected_entry()
                    local path = entry and (entry.path or entry[1])
                    return path and vim.fn.isdirectory(path) == 1 and path or nil
                end
                -- A directory opens in oil (which also moves the cwd there); files as usual
                actions.select_default:replace_if(function() return selected_dir() ~= nil end, function()
                    local dir = selected_dir()
                    actions.close(prompt_bufnr)
                    require("oil").open(dir)
                end)
                local function toggle()
                    hidden = not hidden
                    local prompt = action_state.get_current_line()
                    actions.close(prompt_bufnr)
                    vim.schedule(function() open(prompt) end)
                end
                map_key("i", "<C-h>", toggle)
                map_key("n", "<C-h>", toggle)
                return true
            end,
        })
    end
    open()
end

map("n", "<leader>ff", find_files_toggle_hidden, { desc = "find files (<C-h> toggle hidden + ignored)" })

local function live_grep_toggle_hidden()
    local hidden = false
    local function open(default_text)
        tb.live_grep({
            additional_args = function()
                return hidden and { "--hidden" } or {}
            end,
            prompt_title = hidden and "Live Grep 👁 hidden" or "Live Grep",
            default_text = default_text,
            attach_mappings = function(prompt_bufnr, map_key)
                local actions = require("telescope.actions")
                local action_state = require("telescope.actions.state")
                local function toggle()
                    hidden = not hidden
                    local prompt = action_state.get_current_line()
                    actions.close(prompt_bufnr)
                    vim.schedule(function() open(prompt) end)
                end
                map_key("i", "<C-h>", toggle)
                map_key("n", "<C-h>", toggle)
                return true
            end,
        })
    end
    open()
end

map("n", "<leader>fw", live_grep_toggle_hidden, { desc = "find words (<C-h> toggle hidden)" })
map("n", "<leader>fh", tb.help_tags, { desc = "find help" })

-- Oil
map("n", "<leader>e", "<cmd>Oil<CR>")

-- Make nvim's cwd follow oil like a shell, so telescope searches from the dir you're browsing
vim.api.nvim_create_autocmd("BufEnter", {
    pattern = "oil://*",
    callback = function()
        local dir = require("oil").get_current_dir()
        if dir and vim.fn.isdirectory(dir) == 1 then
            vim.fn.chdir(dir)
        end
    end,
})

-- Work notes (,today/,week/,proj/,standup/,ask), all under <leader>n: see lua/notes.lua
require("notes").setup()

-- Lazygit
map("n", "<leader>gg", "<cmd>LazyGit<CR>", { desc = "Lazygit" })

-- Git Blame
map("n", "<leader>gb", "<cmd>GitBlameToggle<CR>", { desc = "Toggle git blame" })
map("n", "<leader>gs", function()
    if vim.g.gitblame_enabled then
        vim.cmd("GitBlameCopySHA")
    else
        vim.notify("Git blame is off — toggle it with <leader>gb first", vim.log.levels.WARN)
    end
end, { desc = "Copy blame commit SHA (git blame mode only)" })

-- QOL
map("n", "<C-d>", "<C-d>zz")
map("n", "<C-u>", "<C-u>zz")
map("n", "<leader>w", "<cmd>w<CR>", { desc = "Write file" })
map("n", "<leader>q", "<cmd>q<CR>", { desc = "Quit window" })
map("n", "<leader>tw", function()
    vim.wo.wrap = not vim.wo.wrap
    vim.notify("Line wrap " .. (vim.wo.wrap and "on" or "off"))
end, { desc = "Toggle line wrap" })
map("n", "<leader>md", function() require("mermaid").toggle() end, { desc = "Mermaid diagrams inline (kitty)" })

-- BUFFER
map("n", "<leader>bb", tb.buffers, { desc = "find buffers" })
map("n", "<leader>b\\", "<cmd>split<CR>", { desc = "New horisontal buffer" })
map("n", "<leader>b|", "<cmd>vsplit<CR>", { desc = "New vertical buffer" })
map("n", "<C-h>", "<C-w>h")
map("n", "<C-j>", "<C-w>j")
map("n", "<C-k>", "<C-w>k")
map("n", "<C-l>", "<C-w>l")

-- Copy to system clipboard
-- Normal mode: copy current line
map('n', '<leader>y', '"+yy', { desc = "Copy current line to system clipboard" })
-- Visual mode: copy selection
map('v', '<leader>y', '"+y', { desc = "Copy selection to system clipboard" })
-- Normal mode: copy to end of line
map('n', '<leader>Y', '"+yg_', { desc = "Copy to end of line to system clipboard" })

-- Paste from system clipboard
-- Normal mode: paste after cursor
map('n', '<leader>p', '"+p', { desc = "Paste after cursor from system clipboard" })
-- Normal mode: paste before cursor
map('n', '<leader>P', '"+P', { desc = "Paste before cursor from system clipboard" })
-- Visual mode: paste (replaces selection)
map('v', '<leader>p', '"+p', { desc = "Paste (replace selection) from system clipboard" })
-- Visual mode: paste (replaces selection)
map('v', '<leader>P', '"+P', { desc = "Paste (replace selection) from system clipboard" })
