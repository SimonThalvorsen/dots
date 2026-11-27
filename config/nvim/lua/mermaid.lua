-- Inline mermaid diagrams (kitty only): every ```mermaid block is rendered with
-- mmdr (cargo install mermaid-rs-renderer) to a PNG cached by content, and shown
-- in place of the block with image.nvim: the whole block is concealed (needs
-- 'conceallevel' > 0; moving the cursor onto a line shows it) and the image hangs
-- off the line above it. Re-renders on save while shown.
--   M.toggle()      <leader>md, diagrams only
--   M.set(buf, on)  used by <leader>mm to follow markview's in-place render
local M = {}

local cache = vim.fn.stdpath("cache") .. "/mermaid"
local ns = vim.api.nvim_create_namespace("mermaid_inline")
local shown = {} -- bufnr -> { imgs = { image.nvim images }, win, conceallevel = set by us }

local query = [[
(fenced_code_block
  (info_string (language) @lang)
  (code_fence_content) @code) @block
]]

-- { src = diagram text, open = row of ```mermaid, close = row of the closing fence }
local function blocks(buf)
    local ok, parser = pcall(vim.treesitter.get_parser, buf, "markdown")
    if not ok or not parser then return {} end
    local q = vim.treesitter.query.parse("markdown", query)
    local out = {}
    for _, match in q:iter_matches(parser:parse()[1]:root(), buf, 0, -1, { all = true }) do
        local cap = {}
        for id, nodes in pairs(match) do cap[q.captures[id]] = nodes[1] end
        if vim.treesitter.get_node_text(cap.lang, buf) == "mermaid" then
            local sr, _, er, ec = cap.block:range()
            table.insert(out, {
                src = vim.treesitter.get_node_text(cap.code, buf),
                open = sr,
                close = ec == 0 and er - 1 or er,
            })
        end
    end
    return out
end

local MMDR_ARGS = { "-i", "-", "-e", "png", "-t", "dark" } -- see `mmdr --help`

-- mmdr from PATH, else cargo's bin dir (nvim started outside a login shell)
local function mmdr()
    if vim.fn.executable("mmdr") == 1 then return "mmdr" end
    local p = vim.fn.expand("~/.cargo/bin/mmdr")
    return vim.fn.executable(p) == 1 and p or nil
end

local function supported()
    if not (vim.env.KITTY_WINDOW_ID or vim.env.TERM == "xterm-kitty") then
        return false, "mermaid: inline images need kitty"
    end
    if not mmdr() then return false, "mermaid: mmdr not found (cargo install mermaid-rs-renderer)" end
    return true
end

local function png_for(src, cb)
    local key = vim.fn.sha256(table.concat(MMDR_ARGS, " ") .. "\n" .. src):sub(1, 16)
    local file = cache .. "/" .. key .. ".png"
    if vim.uv.fs_stat(file) then return cb(file) end
    vim.fn.mkdir(cache, "p")
    local cmd = vim.list_extend({ mmdr(), "-o", file }, MMDR_ARGS)
    vim.system(cmd, { stdin = src, text = true }, vim.schedule_wrap(function(r)
        if r.code ~= 0 then
            vim.notify("mmdr: " .. vim.trim(r.stderr or ""), vim.log.levels.WARN)
            return cb(nil)
        end
        cb(file)
    end))
end

local function clear(buf)
    local state = shown[buf]
    if not state then return end
    shown[buf] = nil
    for _, img in ipairs(state.imgs) do img:clear() end
    if vim.api.nvim_buf_is_valid(buf) then vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1) end
    -- put 'conceallevel' back, unless something (markview) changed it since
    if state.conceallevel and vim.api.nvim_win_is_valid(state.win)
        and vim.wo[state.win].conceallevel == state.conceallevel.set then
        vim.wo[state.win].conceallevel = state.conceallevel.old
    end
end

local function render(buf)
    local old = shown[buf]
    clear(buf)
    local win = vim.fn.bufwinid(buf)
    if win == -1 then return end
    local state = { imgs = {}, win = win, conceallevel = old and old.conceallevel }
    shown[buf] = state
    if vim.wo[win].conceallevel == 0 then
        vim.wo[win].conceallevel = 2
        state.conceallevel = { old = 0, set = 2 }
    end
    for _, b in ipairs(blocks(buf)) do
        png_for(b.src, function(file)
            -- toggled off or re-rendered meanwhile: drop this result
            if not file or shown[buf] ~= state or not vim.api.nvim_win_is_valid(win) then return end
            -- the image's padding lines must hang off a visible line: nvim's markdown
            -- highlighting conceals the fences themselves once 'conceallevel' > 0
            local anchor = b.open > 0 and b.open - 1 or b.close + 1
            if anchor >= vim.api.nvim_buf_line_count(buf) then return end
            local img = require("image").from_file(file, {
                window = win, buffer = buf, with_virtual_padding = true, x = 0, y = anchor,
            })
            if not img then return end
            img:render({ x = 0, y = anchor })
            table.insert(state.imgs, img)
            -- hide the diagram source (keeps it visible if rendering failed)
            vim.api.nvim_buf_set_extmark(buf, ns, b.open, 0, {
                end_row = b.close, end_col = #vim.api.nvim_buf_get_lines(buf, b.close, b.close + 1, false)[1],
                conceal_lines = "",
            })
        end)
    end
end

function M.set(buf, on, quiet)
    buf = (buf == nil or buf == 0) and vim.api.nvim_get_current_buf() or buf
    if not on then return clear(buf) end
    local ok, why = supported()
    if not ok then
        if not quiet then vim.notify(why, vim.log.levels.WARN) end
        return
    end
    if #blocks(buf) == 0 then
        if not quiet then vim.notify("mermaid: no ```mermaid blocks in this buffer") end
        return clear(buf)
    end
    render(buf)
end

function M.is_shown(buf) return shown[(buf == nil or buf == 0) and vim.api.nvim_get_current_buf() or buf] ~= nil end

function M.toggle() M.set(0, not M.is_shown(0)) end

local group = vim.api.nvim_create_augroup("mermaid_inline", { clear = true })
vim.api.nvim_create_autocmd("BufWritePost", {
    group = group,
    callback = function(ev) if shown[ev.buf] then render(ev.buf) end end,
})
vim.api.nvim_create_autocmd({ "BufUnload", "BufWinLeave" }, {
    group = group,
    callback = function(ev) clear(ev.buf) end,
})

return M
