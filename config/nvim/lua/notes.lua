-- Work notes inside nvim: a thin front-end for the ,today/,week/,proj/,standup/,ask
-- scripts in ~/dots/bin. Keymaps live under <leader>n (see M.setup).
local M = {}

local notes_dir = vim.env.NOTES_DIR or vim.fn.expand("~/northern.tech/docs")

-- resolve a script even if nvim was started without ~/.local/bin on PATH
local function bin(name)
    local p = vim.fn.exepath(name)
    return p ~= "" and p or vim.fn.expand("~/.local/bin/" .. name)
end

-- run a script synchronously; trimmed stdout, or nil after showing the error
local function run(args)
    args = vim.deepcopy(args)
    args[1] = bin(args[1])
    local r = vim.system(args, { text = true }):wait()
    if r.code ~= 0 then
        vim.notify(vim.fn.fnamemodify(args[1], ":t") .. ": " .. vim.trim(r.stderr or ""), vim.log.levels.ERROR)
        return nil
    end
    return vim.trim(r.stdout or "")
end

-- cursor on the last line of the Log section, same as ,today does
local function goto_log_end()
    vim.fn.cursor(1, 1)
    if vim.fn.search("^## Notes", "W") > 0 then
        vim.fn.search("\\S", "bW")
    end
    vim.cmd("normal! $")
end

local function open_file(path, at_log)
    if not path or path == "" then return end
    vim.cmd.edit(vim.fn.fnameescape(path))
    if at_log then goto_log_end() end
end

-- read-only scratch buffer in a split; q closes it
local function scratch(title, lines, vertical)
    vim.cmd(vertical and "botright vnew" or "botright new")
    local buf = vim.api.nvim_get_current_buf()
    vim.bo[buf].buftype = "nofile"
    vim.bo[buf].bufhidden = "wipe"
    vim.bo[buf].swapfile = false
    vim.bo[buf].filetype = "markdown"
    pcall(vim.api.nvim_buf_set_name, buf, title)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    if not vertical then
        vim.api.nvim_win_set_height(0, math.min(#lines + 1, math.floor(vim.o.lines / 2)))
    end
    vim.wo.wrap = true
    vim.keymap.set("n", "q", "<cmd>close<CR>", { buffer = buf, nowait = true, desc = "Close" })
    return buf
end

local function show(title, args, vertical)
    local out = run(args)
    if out then scratch(title, vim.split(out, "\n", { plain = true }), vertical) end
    return out
end

-----------------------------------------------------------
-- actions
-----------------------------------------------------------
function M.today()
    open_file(run({ ",today", "--path" }), true)
end

-- latest day note before today (Monday -> Friday), never creates one
function M.previous()
    local today = os.date("%Y-%m-%d")
    local prev
    for _, f in ipairs(vim.fn.glob(notes_dir .. "/*/W*/????-??-??.md", false, true)) do
        local d = vim.fn.fnamemodify(f, ":t:r")
        if d < today and (not prev or d > vim.fn.fnamemodify(prev, ":t:r")) then prev = f end
    end
    if prev then open_file(prev, true) else vim.notify("no earlier day note") end
end

function M.week()
    if run({ ",week", "--create" }) then open_file(run({ ",week", "--path" })) end
end

function M.week_summary()
    show("week summary", { ",week", "-s" })
end

function M.standup()
    local out = show("standup", { ",standup" })
    if out then
        vim.fn.setreg("+", out)
        vim.notify("standup copied to clipboard")
    end
end

function M.timeline(slug)
    if slug then
        show("#" .. slug, { ",proj", slug, "-l" })
        return
    end
    -- current buffer is a project file? use it, else pick one
    local cur = vim.api.nvim_buf_get_name(0)
    if cur:find(notes_dir .. "/projects/", 1, true) == 1 then
        return M.timeline(vim.fn.fnamemodify(cur, ":t:r"))
    end
    local slugs = vim.tbl_map(function(f) return vim.fn.fnamemodify(f, ":t:r") end,
        vim.fn.glob(notes_dir .. "/projects/*.md", false, true))
    vim.ui.select(slugs, { prompt = "Project timeline" }, function(s)
        if s then M.timeline(s) end
    end)
end

-- telescope picker over all projects (,proj -L -a: active first, sub-projects
-- indented under their parent) with the compact ,proj --preview
function M.projects()
    local out = run({ ",proj", "-L", "-a" }) or ""
    local lines = vim.tbl_filter(function(l)
        return l ~= "" and not l:match("^no projects yet")
    end, vim.split(out, "\n", { plain = true }))

    local pickers = require("telescope.pickers")
    local finders = require("telescope.finders")
    local conf = require("telescope.config").values
    local previewers = require("telescope.previewers")
    local actions = require("telescope.actions")
    local state = require("telescope.actions.state")

    local function create_or_open(name)
        if name and name ~= "" then open_file(run({ ",proj", name, "--create" })) end
    end

    pickers.new({}, {
        prompt_title = "Projects | enter: open | <C-a>: create from prompt | <C-l>: timeline",
        finder = finders.new_table({
            results = lines,
            entry_maker = function(line)
                local slug = line:match("^%s*(%S+)")
                return { value = slug, display = line, ordinal = line,
                    path = notes_dir .. "/projects/" .. slug .. ".md" }
            end,
        }),
        sorter = conf.generic_sorter({}),
        previewer = previewers.new_buffer_previewer({
            title = "Project",
            define_preview = function(self, entry)
                local out = vim.system({ ",proj", entry.value, "--preview" },
                    { text = true, env = { NO_COLOR = "1" } }):wait().stdout or ""
                vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false,
                    vim.split(out, "\n", { plain = true }))
                vim.bo[self.state.bufnr].filetype = "markdown"
            end,
        }),
        attach_mappings = function(prompt_bufnr, map_key)
            actions.select_default:replace(function()
                local e = state.get_selected_entry()
                local q = state.get_current_line()
                actions.close(prompt_bufnr)
                create_or_open(e and e.value or q) -- no match: create from prompt
            end)
            local function create()
                local q = state.get_current_line()
                actions.close(prompt_bufnr)
                create_or_open(q)
            end
            local function timeline()
                local e = state.get_selected_entry()
                actions.close(prompt_bufnr)
                if e then M.timeline(e.value) end
            end
            for _, mode in ipairs({ "i", "n" }) do
                map_key(mode, "<C-a>", create)
                map_key(mode, "<C-l>", timeline)
            end
            return true
        end,
    }):find()
end

-- stream ,ask into a vertical scratch buffer; closing the buffer stops the model
function M.ask(extra)
    vim.ui.input({ prompt = extra and "Ask (this week): " or "Ask notes: " }, function(q)
        if not q or vim.trim(q) == "" then return end
        local buf = scratch("ask: " .. q, { "> " .. q, "" }, true)
        local function append(data)
            vim.schedule(function()
                if not vim.api.nvim_buf_is_valid(buf) then return end
                local parts = vim.split(data, "\n", { plain = true })
                local last = vim.api.nvim_buf_get_lines(buf, -2, -1, false)[1] or ""
                parts[1] = last .. parts[1]
                vim.api.nvim_buf_set_lines(buf, -2, -1, false, parts)
            end)
        end
        local args = { bin(",ask") }
        vim.list_extend(args, extra or {})
        table.insert(args, q)
        local job = vim.system(args, {
            text = true,
            stdout = function(_, data) if data then append(data) end end,
            stderr = function(_, data)
                if data then vim.schedule(function() vim.notify(vim.trim(data)) end) end
            end,
        })
        vim.api.nvim_create_autocmd("BufWipeout", {
            buffer = buf, once = true,
            callback = function() pcall(function() job:kill(15) end) end,
        })
    end)
end

function M.find()
    require("telescope.builtin").find_files({ cwd = notes_dir, prompt_title = "Notes" })
end

function M.grep()
    require("telescope.builtin").live_grep({ cwd = notes_dir, prompt_title = "Grep notes" })
end

-----------------------------------------------------------
-- keymaps
-----------------------------------------------------------
function M.setup()
    local map = vim.keymap.set
    map("n", "<leader>nt", M.today, { desc = "notes: today" })
    map("n", "<leader>ny", M.previous, { desc = "notes: previous day note" })
    map("n", "<leader>nw", M.week, { desc = "notes: week doc" })
    map("n", "<leader>ns", M.week_summary, { desc = "notes: week summary" })
    map("n", "<leader>nS", M.standup, { desc = "notes: standup (copies to clipboard)" })
    map("n", "<leader>np", M.projects, { desc = "notes: projects" })
    map("n", "<leader>nl", function() M.timeline() end, { desc = "notes: project timeline" })
    map("n", "<leader>na", function() M.ask() end, { desc = "notes: ask (all history)" })
    map("n", "<leader>nA", function() M.ask({ "-w", os.date("%V") }) end, { desc = "notes: ask (this week)" })
    map("n", "<leader>nf", M.find, { desc = "notes: find file" })
    map("n", "<leader>ng", M.grep, { desc = "notes: grep" })
    pcall(function() require("which-key").add({ { "<leader>n", group = "notes" } }) end)
end

return M
