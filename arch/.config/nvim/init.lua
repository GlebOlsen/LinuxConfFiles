-- Plugin-free, Neovim 0.12+. Needs: ripgrep fzf git lazygit scooter gree xclip (wl-clipboard on Wayland)

vim.g.mapleader = ' '
vim.g.loaded_tutor_mode_plugin = 1

local opt = vim.opt
local map = vim.keymap.set
local autocmd = vim.api.nvim_create_autocmd

opt.undofile = true
opt.undolevels = 10000
opt.clipboard = 'unnamedplus'
opt.updatetime = 250

opt.tabstop = 2
opt.shiftwidth = 2
opt.expandtab = true
opt.breakindent = true

opt.ignorecase = true
opt.smartcase = true
if vim.fn.executable('rg') == 1 then
  opt.grepprg = 'rg --vimgrep --smart-case'
end

opt.number = true
opt.relativenumber = true
opt.cursorline = true
opt.sidescrolloff = 8
opt.termguicolors = true
opt.showtabline = 0
-- uselast: a closed picker or lazygit tab returns to the tab it was opened from, not its right neighbour
opt.tabclose = 'uselast'
opt.splitright = true
opt.splitbelow = true
opt.fillchars = { eob = ' ', vert = '┃' }
opt.shortmess:append('I')
opt.list = true
opt.listchars = {
  tab = '→ ',
  trail = '•',
}

opt.autocomplete = true
opt.completeopt = { 'menu', 'fuzzy' }
opt.pumheight = 12
opt.pummaxwidth = 40
opt.pumborder = 'single'

opt.wildmode = 'longest:full,full'
opt.wildoptions = { 'pum', 'fuzzy' }
opt.wildignorecase = true
opt.wildignore:append({ '*/.git/*', '*/node_modules/*', '*/.venv/*' })

-- `nvim <dir>` starts in that directory with an empty buffer
-- Done now, before startup loads the argument: netrw never draws it and no directory buffer is left behind
if vim.fn.argc() == 1 and vim.fn.isdirectory(vim.fn.argv(0)) == 1 then
  vim.api.nvim_set_current_dir(vim.fn.argv(0))
  vim.cmd('%argdelete | bwipeout')
end

autocmd('ColorScheme', {
  callback = function()
    local function hl(key, colors)
      for color, groups in pairs(colors) do
        for _, group in ipairs(groups) do vim.api.nvim_set_hl(0, group, { [key] = color }) end
      end
    end
    hl('bg', {
      ['#5C7500'] = { 'Visual' },
      ['#262626'] = { 'CursorLine', 'CursorLineSign' },
      NONE = { 'SignColumn', 'NormalFloat', 'PmenuSbar' },
      ['#4A1F1F'] = { 'GitPreviewOld' },
      ['#1F3A1F'] = { 'GitPreviewNew' },
      ['#6E2B2B'] = { 'GitPreviewOldCursor' },
      ['#2F5A2F'] = { 'GitPreviewNewCursor' },
    })
    -- javaScriptBraces: JS has no bundled treesitter parser; legacy syntax links braces to Function
    hl('fg', {
      ['#FFFFFF'] = { 'Identifier', 'Special', 'javaScriptBraces' },
      ['#FF00FF'] = { 'Statement', 'PreProc' },
      ['#00FF00'] = { 'Function', '@function.builtin' },
      ['#3399FF'] = { 'Type', '@type.builtin' },
      ['#FFFF00'] = { 'Constant', '@constant.builtin', 'Changed' },
      ['#FF8000'] = { 'String', 'Character' },
      ['#00FFFF'] = { 'Operator' },
      ['#8AD0FF'] = { 'LineNrAbove' },
      ['#FFC799'] = { 'LineNrBelow' },
      ['#A8C4E6'] = { 'Comment' },
      ['#B3FF00'] = { 'WinSeparator' },
    })
    vim.api.nvim_set_hl(0, 'CursorLineNr', { fg = '#B3FF00', bg = '#262626', bold = true })
    vim.api.nvim_set_hl(0, 'Pmenu', { fg = '#FFFFFF', bg = 'NONE' })
    vim.api.nvim_set_hl(0, 'PmenuSel', { fg = '#000000', bg = '#FFFFFF' })
    vim.api.nvim_set_hl(0, 'StatusLine', { fg = '#000000', bg = '#B3FF00', bold = true })
    vim.api.nvim_set_hl(0, 'StatusLineNC', { fg = '#C4BAA8', bg = '#2A2119' })
  end,
})
vim.cmd.colorscheme 'vim'

opt.statusline = table.concat({
  "%{get(b:, 'git_head', '')}",
  ' %<%F %m%r',
  '%=',
  '%y ',
  '%{&fileencoding} ',
  '%{&fileformat} ',
  ' %l:%c ',
  ' %P ',
})

-- Runs git in the current file's directory; on_done gets trimmed stdout ('' when git fails) and raw stdout (false when git fails)
local function git(args, on_done)
  -- vim.system throws on a missing binary
  if vim.fn.executable('git') == 0 then return end
  local cmd = vim.list_extend({ 'git', '-C', vim.fn.expand('%:p:h') }, args)
  vim.system(cmd, { text = true }, vim.schedule_wrap(function(obj)
    local out = obj.code == 0 and obj.stdout
    on_done(out and vim.trim(out) or '', out)
  end))
end

local function git_notify(args, empty)
  git(args, function(out) vim.notify(out ~= '' and out or empty) end)
end

-- Gutter bar on lines that differ from HEAD (staged and unstaged): green added, yellow changed, red deleted below
local git_ns = vim.api.nvim_create_namespace('git_signs')
local function buf_text(buf)
  return table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), '\n') .. (vim.bo[buf].eol and '\n' or '')
end

local function git_signs(buf)
  local start = vim.uv.hrtime()
  vim.api.nvim_buf_clear_namespace(buf, git_ns, 0, -1)
  local base = vim.b[buf].git_base
  if not base then return end
  local text = buf_text(buf)
  -- An empty buffer is one empty line, which would count as added to an empty file
  if base == '' and text == '\n' then return end
  -- hunk = { old_start, old_count, new_start, new_count }; a pure deletion has new_count 0 and marks the line above
  for _, h in ipairs(vim.text.diff(base, text, { result_type = 'indices' })) do
    local first = math.max(h[3], 1)
    for l = first, math.max(h[3] + h[4] - 1, first) do
      local hl = h[4] == 0 and 'Removed' or l - h[3] >= h[2] and 'Added' or 'Changed'
      vim.api.nvim_buf_set_extmark(buf, git_ns, l - 1, 0, { sign_text = '┃', sign_hl_group = hl })
    end
  end
  vim.b[buf].git_cost = (vim.uv.hrtime() - start) / 1e6
end

-- Hunk under the cursor: the window shows a read-only copy of the file with the old lines (red) back above the
-- new ones (green), so every motion, wrap and the gutter work as usual; leaving the hunk, q or Esc return to the file
local preview_ns = vim.api.nvim_create_namespace('git_preview')
local preview -- open preview: first old row o, old line count n, old start a
local function preview_lnum(l)
  if not preview or l < preview.o then return l end
  return l < preview.o + preview.n and preview.a + l - preview.o or l - preview.n
end
-- Gutter and statusline of the copy show the file's line numbers and the old numbers on old lines
function _G.git_preview_nr()
  local w = math.max(vim.wo.numberwidth - 1, #tostring(vim.fn.line('$')))
  if vim.v.virtnum ~= 0 then return (' '):rep(w + 1) end
  if vim.v.relnum > 0 and vim.wo.relativenumber then return ('%' .. w .. 'd '):format(vim.v.relnum) end
  return ('%' .. (vim.wo.relativenumber and '-' or '') .. w .. 'd '):format(preview_lnum(vim.v.lnum))
end
function _G.git_preview_line() return preview_lnum(vim.fn.line('.')) end

local function preview_hunk()
  local win, src, view = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf(), vim.fn.winsaveview()
  local base = vim.b.git_base
  if preview or not base then return end
  -- { old_start, old_count, new_start, new_count }; a pure deletion sits below line new_start (0: above line 1)
  local h = vim.iter(vim.text.diff(base, buf_text(src), { result_type = 'indices' })):find(function(h)
    local l = view.lnum
    return l >= h[3] and l < h[3] + math.max(h[4], 1) or l == 1 and h[3] == 0
  end)
  if not h then return end
  local a, n, m = h[1], h[2], h[4]
  local o = m == 0 and h[3] + 1 or h[3]
  local cur = view.lnum < o and view.lnum or view.lnum + n
  local lo, hi = math.min(o, cur), math.max(o + n + m - 1, cur)

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.api.nvim_buf_get_lines(src, 0, -1, false))
  for _, s in ipairs(vim.api.nvim_buf_get_extmarks(src, git_ns, 0, -1, { details = true })) do
    vim.api.nvim_buf_set_extmark(buf, preview_ns, s[2], 0, { sign_text = s[4].sign_text, sign_hl_group = s[4].sign_hl_group })
  end
  vim.api.nvim_buf_set_lines(buf, o - 1, o - 1, false, vim.list_slice(vim.split(base, '\n'), a, a + n - 1))
  for r = o, o + n + m - 1 do
    local old = r < o + n
    vim.api.nvim_buf_set_extmark(buf, preview_ns, r - 1, 0, {
      line_hl_group = old and 'GitPreviewOld' or 'GitPreviewNew', sign_text = old and '┃' or nil, sign_hl_group = 'Removed',
    })
  end
  vim.bo[buf].tabstop, vim.bo[buf].shiftwidth, vim.bo[buf].filetype = vim.bo[src].tabstop, vim.bo[src].shiftwidth, vim.bo[src].filetype
  vim.bo[buf].modifiable, vim.bo[buf].bufhidden = false, 'wipe'
  vim.b[buf].git_head = vim.b[src].git_head

  preview = { o = o, n = n, a = a }
  local path = vim.api.nvim_buf_get_name(src):gsub('%%', '%%%%')
  vim.cmd('noautocmd keepalt keepjumps buffer ' .. buf)
  vim.wo[win][0].statuscolumn = '%s%{v:lua.git_preview_nr()}'
  vim.wo[win][0].statusline = vim.o.statusline:gsub('%%F', function() return path end):gsub('%%m', vim.bo[src].modified and '[+]' or '')
    :gsub('%%l', '%%{v:lua.git_preview_line()}'):gsub('&fileencoding', "getbufvar(" .. src .. ", '&fileencoding')")
  vim.fn.winrestview({ topline = view.topline <= o and view.topline or view.topline + n, lnum = cur, col = view.col, curswant = view.curswant })

  local function close()
    if not preview then return end
    preview = nil
    if vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == buf then
      vim.api.nvim_win_call(win, function()
        local v = vim.fn.winsaveview()
        local r = v.lnum
        v.lnum = r < o and r or r >= o + n and r - n or view.lnum
        v.topline = v.topline < o and v.topline or math.max(v.topline - n, o)
        vim.cmd('noautocmd keepalt keepjumps buffer ' .. src)
        -- Setting it again shrinks the gutter back to the file's width
        vim.wo.statuscolumn = vim.wo.statuscolumn
        vim.fn.winrestview(v)
      end)
    end
    if vim.api.nvim_buf_is_valid(buf) then vim.api.nvim_buf_delete(buf, { force = true }) end
  end
  -- The gray cursorline hides under the red and green, so the hunk has its own lighter cursor line
  local mark
  local function moved()
    local r = vim.fn.line('.')
    if vim.fn.mode() == 'n' and (r < lo or r > hi) then return close() end
    if mark then vim.api.nvim_buf_del_extmark(buf, preview_ns, mark) end
    mark = r >= o and r < o + n + m and vim.api.nvim_buf_set_extmark(buf, preview_ns, r - 1, 0, {
      line_hl_group = r < o + n and 'GitPreviewOldCursor' or 'GitPreviewNewCursor', priority = 5000,
    }) or nil
  end
  moved()
  autocmd({ 'CursorMoved', 'ModeChanged' }, { buffer = buf, callback = moved })
  autocmd({ 'WinLeave', 'BufWipeout' }, { buffer = buf, callback = vim.schedule_wrap(close) })
  for _, key in ipairs({ 'q', '<Esc>' }) do map('n', key, close, { buffer = buf }) end
  -- The copy is read-only: insert keys continue in the file at the same spot
  for _, key in ipairs({ 'i', 'a', 'I', 'A', 'o', 'O' }) do
    map('n', key, function() close() vim.api.nvim_feedkeys(key, 'n', false) end, { buffer = buf })
  end
end

-- Waits ten times as long as the last redraw took: instant in a normal file, and a large one only
-- redraws once typing pauses
local git_timer = vim.uv.new_timer()
local function git_signs_later(buf)
  git_timer:start(math.floor((vim.b[buf].git_cost or 0) * 10), 0, vim.schedule_wrap(function()
    if vim.api.nvim_buf_is_loaded(buf) then git_signs(buf) end
  end))
end

autocmd({ 'TextChanged', 'TextChangedI', 'TextChangedP' }, {
  callback = function(args) git_signs_later(args.buf) end,
})

autocmd('FileChangedShellPost', {
  desc = 'A reload from disk wipes the signs',
  callback = function(args) git_signs(args.buf) end,
})

-- A buffer that holds a file: not a terminal, help, quickfix or the explorer
local function is_file_buf(buf)
  return vim.bo[buf].buftype == '' and vim.bo[buf].filetype ~= 'netrw'
end

-- BufEnter: branch is per buffer; FocusGained: branch switched outside nvim; DirChanged: unnamed buffers
autocmd({ 'BufEnter', 'FocusGained', 'DirChanged' }, {
  callback = function(args)
    if not is_file_buf(args.buf) then return end
    git({ 'rev-parse', '--abbrev-ref', 'HEAD' }, function(head)
      if not vim.api.nvim_buf_is_valid(args.buf) then return end
      vim.b[args.buf].git_head = head ~= '' and ('  ⎇ ' .. head .. ' ') or ''
      vim.cmd.redrawstatus()
    end)
    local name = vim.fn.expand('%:t')
    if name == '' then return end
    git({ 'show', 'HEAD:./' .. name }, function(_, base)
      if not vim.api.nvim_buf_is_loaded(args.buf) then return end
      vim.b[args.buf].git_base = base
      git_signs(args.buf)
    end)
  end,
})

-- Built-in autoread rechecks every file on FocusGained, but on BufEnter only the buffer being entered
autocmd('BufEnter', {
  desc = 'Reload files changed outside Neovim, also those open in other windows',
  callback = function()
    if vim.fn.getcmdwintype() == '' then vim.cmd('checktime') end
  end,
})

vim.g.netrw_banner = 0
vim.g.netrw_liststyle = 3
vim.g.netrw_bufsettings = 'noma nomod nu rnu nobl nowrap ro'

local function is_edit_win(win)
  return vim.api.nvim_win_is_valid(win) and is_file_buf(vim.api.nvim_win_get_buf(win))
end

-- File window: the current one, else the last focused, else any in the tab
local function edit_window()
  local wins = { vim.api.nvim_get_current_win(), vim.t.edit_win or -1 }
  return vim.iter(vim.list_extend(wins, vim.api.nvim_tabpage_list_wins(0))):find(is_edit_win)
end

-- Lexplore pins netrw_chgwin to window 1 or 2, which shifts when the undo tree or terminal opens
-- schedule: a new window only gets its buftype after WinNew
-- WinResized: <C-w>H/J/K/L renumber the windows and fire none of the others
autocmd({ 'WinEnter', 'WinNew', 'WinClosed', 'BufWinEnter', 'WinResized' }, {
  desc = 'Explorer opens files in the file window',
  callback = vim.schedule_wrap(function()
    vim.t.edit_win = edit_window()
    vim.g.netrw_chgwin = vim.t.edit_win and vim.fn.win_id2win(vim.t.edit_win) or -1
  end),
})

-- Explorer (netrw sidebar): nvim's cwd follows the tree root, entries with uncommitted changes get a *, ? lists the keys
local tree_ns = vim.api.nvim_create_namespace('tree_git')

local function explorer_win()
  local win = vim.fn.bufwinid(vim.t.netrw_lexbufnr or -1)
  return win ~= -1 and win or nil
end

-- Global: netrw gives its own window a local directory
local function global_cwd() return vim.fs.normalize(vim.fn.getcwd(-1, -1)) end

-- Highlight group per changed path under root: Added (new or untracked) or Changed (anything else)
-- Every parent directory gets the group of its changes, or Changed when they differ
local function git_changes(root)
  local changed = {}
  -- vim.system throws on a missing binary
  if vim.fn.executable('git') == 0 then return changed end
  -- status -s prints paths relative to root
  local st = vim.system({ 'git', '-C', root, '-c', 'core.quotePath=false', 'status', '-s', '-uall', '--', '.' }, { text = true }):wait()
  for line in (st.code == 0 and st.stdout or ''):gmatch('[^\n]+') do
    local path, hl = root, line:find('^.?[?A]') and 'Added' or 'Changed'
    for part in line:sub(4):gsub('^.* %-> ', ''):gsub('"', ''):gmatch('[^/]+') do
      path = vim.fs.joinpath(path, part)
      changed[path] = (changed[path] or hl) == hl and hl or 'Changed'
    end
  end
  return changed
end

-- Full path of the entry on each explorer line, filled in by explorer_refresh
local explorer_paths = {}

-- Entry under the cursor; explorer_paths describes the sidebar only, so nil in any other netrw buffer
local function explorer_path()
  return vim.api.nvim_get_current_buf() == vim.t.netrw_lexbufnr and explorer_paths[vim.fn.line('.')] or nil
end

local function explorer_refresh()
  local win = explorer_win()
  local root = win and vim.w[win].netrw_treetop
  if not root then return end
  root = vim.fs.normalize(root)
  if global_cwd() ~= root then vim.api.nvim_set_current_dir(root) end
  local buf, changed, stack = vim.t.netrw_lexbufnr, git_changes(root), {}
  explorer_paths = {}
  vim.api.nvim_buf_clear_namespace(buf, tree_ns, 0, -1)
  -- Tree lines are a bar and a space per level (| or │, netrw picks by UI), then the name, then a type
  -- suffix (/ * @) or a tab and a link target
  for i, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
    local prefix = line:match('^[|│ ]*')
    local depth = select(2, prefix:gsub(' ', ''))
    -- In a terminal netrw draws the levels with |; show the full-height bar over it
    for col in prefix:gmatch('()|') do
      vim.api.nvim_buf_set_extmark(buf, tree_ns, i - 1, col - 1, { virt_text = { { '│', 'netrwTreeBar' } }, virt_text_pos = 'overlay', hl_mode = 'combine' })
    end
    if depth > 0 then
      stack[depth] = line:sub(#prefix + 1):gsub('\t.*', ''):gsub('[*@|=/]$', '')
      explorer_paths[i] = vim.fs.joinpath(root, unpack(stack, 1, depth))
      local hl = changed[explorer_paths[i]]
      if hl then
        vim.api.nvim_buf_set_extmark(buf, tree_ns, i - 1, #prefix, { end_col = #line, hl_group = hl, virt_text = { { ' *', hl } }, hl_mode = 'combine' })
      end
    end
  end
end

-- netrw sets the filetype several times per redraw, and :wall writes several files: one refresh covers them all
local refresh_queued = false
local function explorer_refresh_later()
  if refresh_queued then return end
  refresh_queued = true
  vim.schedule(function() refresh_queued = false explorer_refresh() end)
end

autocmd({ 'BufWritePost', 'FocusGained', 'TabEnter' }, {
  desc = 'Explorer picks up git changes',
  callback = explorer_refresh_later,
})

local function is_under(name, path) return name == path or vim.startswith(name, path .. '/') end

-- Buffers of path, or of files under it when it is a directory
local function path_bufs(path)
  return vim.tbl_filter(function(b) return is_under(vim.api.nvim_buf_get_name(b), path) end, vim.api.nvim_list_bufs())
end

-- Redraws the tree and keeps the expanded folders, except under gone: netrw fails on listing a missing folder
local function explorer_reload(gone)
  local dict = vim.w.netrw_treedict or {}
  for dir in pairs(dict) do
    if gone and is_under(dir, gone) then dict[dir] = nil end
  end
  vim.w.netrw_treedict = dict
  vim.fn['netrw#Call']('NetrwRefresh', 1, vim.w.netrw_treetop)
end

-- netrw's own D wipes buffers by partial name and closes the window of an open file
local function explorer_delete()
  local path = explorer_path()
  if not path then return end
  local what = vim.fn.isdirectory(path) == 1 and 'folder and everything in it' or 'file'
  if vim.fn.confirm(('Delete %s %s?'):format(what, vim.fn.fnamemodify(path, ':~:.')), '&Yes\n&No', 2) ~= 1 then return end
  if vim.fn.delete(path, 'rf') ~= 0 then return vim.notify('Could not delete ' .. path, vim.log.levels.ERROR) end
  for _, b in ipairs(path_bufs(path)) do
    for _, w in ipairs(vim.fn.win_findbuf(b)) do vim.api.nvim_win_call(w, vim.cmd.enew) end
    vim.api.nvim_buf_delete(b, { force = true })
  end
  explorer_reload(path)
end

-- netrw's own R leaves open buffers on the old name
local function explorer_rename()
  local path = explorer_path()
  if not path then return end
  local new = vim.fn.input('Rename to: ', vim.fs.basename(path), 'file')
  if new == '' then return end
  -- A bare name stays in the same folder; a relative path is taken from there
  new = vim.fs.normalize(new:sub(1, 1) == '/' and new or vim.fs.joinpath(vim.fs.dirname(path), new))
  if new == path then return end
  if vim.uv.fs_stat(new) then return vim.notify(new .. ' already exists', vim.log.levels.ERROR) end
  vim.fn.mkdir(vim.fs.dirname(new), 'p')
  if vim.fn.rename(path, new) ~= 0 then return vim.notify('Could not rename ' .. path, vim.log.levels.ERROR) end
  for _, b in ipairs(path_bufs(path)) do
    vim.api.nvim_buf_set_name(b, new .. vim.api.nvim_buf_get_name(b):sub(#path + 1))
    -- edit: ties an unmodified buffer to the file under its new name; a modified one keeps its changes
    if not vim.bo[b].modified then vim.api.nvim_buf_call(b, function() vim.cmd('silent! edit') end) end
  end
  explorer_reload(path)
end

-- netrw's own % opens the new file inside the explorer window, and its d ignores the folder under the cursor
local function explorer_new(folder)
  local root, path = vim.fs.normalize(vim.w.netrw_treetop), explorer_path()
  -- Starts in the folder under the cursor, or the folder of the file under it
  local dir = not path and root or vim.fn.isdirectory(path) == 1 and path or vim.fs.dirname(path)
  local name = vim.fn.input(folder and 'New folder: ' or 'New file: ', dir == root and '' or dir:sub(#root + 2) .. '/', 'file')
  if name == '' or not folder and name:sub(-1) == '/' then return end
  local new = vim.fs.normalize(vim.fs.joinpath(root, name))
  if vim.uv.fs_stat(new) then return vim.notify(new .. ' already exists', vim.log.levels.ERROR) end
  vim.fn.mkdir(folder and new or vim.fs.dirname(new), 'p')
  if folder then return explorer_reload() end
  vim.fn.writefile({}, new)
  explorer_reload()
  local win = edit_window()
  if win then vim.api.nvim_set_current_win(win) else vim.cmd('topleft vnew') end
  vim.cmd.edit(vim.fn.fnameescape(new))
end

-- The last two lines are the legend for the * colors
local explorer_keys = {
  'l       enter folder / open',
  'h       parent folder',
  'Enter   expand / open',
  'v  o    open in split',
  't       open in tab',
  '%       new file',
  'd       new folder',
  'R       rename',
  'D       delete',
  'gh      toggle dotfiles',
  'Ctrl-l  refresh',
  '?       close help',
  '',
  '* modified',
  '* new',
}

-- Panel under the explorer listing its keys
local function explorer_help()
  if pcall(vim.api.nvim_win_close, vim.t.explorer_help or -1, true) or vim.bo.filetype ~= 'netrw' then return end
  vim.cmd('belowright ' .. #explorer_keys .. 'new')
  vim.t.explorer_help = vim.api.nvim_get_current_win()
  vim.api.nvim_buf_set_lines(0, 0, -1, false, explorer_keys)
  vim.cmd('setlocal buftype=nofile bufhidden=wipe nobuflisted nomodifiable nonumber norelativenumber nolist nowrap winfixheight statusline=\\ Explorer\\ keys')
  for i, hl in ipairs({ 'Changed', 'Added' }) do
    vim.api.nvim_buf_set_extmark(0, tree_ns, #explorer_keys - 3 + i, 0, { end_col = 1, hl_group = hl })
  end
  map('n', '?', explorer_help, { buffer = 0, desc = 'Close explorer keys' })
  vim.cmd.wincmd('p')
end

-- Negative netrw_winsize is absolute columns: 25% of the screen, capped for wide displays
-- netrw keeps the expanded folders on its window, so they are saved on close and put back on reopen
local function toggle_explorer()
  pcall(vim.api.nvim_win_close, vim.t.explorer_help or -1, true)
  local win = explorer_win()
  if win then vim.t.explorer_tree = { root = vim.w[win].netrw_treetop, dict = vim.w[win].netrw_treedict } end
  -- After `:e <dir>` or :Explore the current window shows netrw; the sidebar would share that buffer and Lexplore then closes the wrong window
  if not win and vim.bo.filetype == 'netrw' then vim.cmd.enew() end
  vim.g.netrw_winsize = -math.min(math.floor(vim.o.columns * 0.25), 40)
  vim.cmd('Lexplore!')
  local saved = vim.t.explorer_tree
  if not win and saved and saved.dict and saved.root == vim.w.netrw_treetop then
    vim.w.netrw_treedict = saved.dict
    vim.fn['netrw#Call']('NetrwRefresh', 1, saved.root)
  end
end

autocmd('DirChanged', {
  pattern = 'global',
  desc = 'Explorer is reopened so its tree starts at the new cwd',
  callback = function()
    local win = explorer_win()
    if not win or vim.fs.normalize(vim.w[win].netrw_treetop or '') == global_cwd() then return end
    local cur = vim.api.nvim_get_current_win()
    toggle_explorer()
    toggle_explorer()
    if cur ~= win and vim.api.nvim_win_is_valid(cur) then vim.api.nvim_set_current_win(cur) end
  end,
})

autocmd('FileType', {
  pattern = 'netrw',
  desc = 'Explorer statusline, keys and git marks',
  callback = function(args)
    -- Parent of the tree root
    vim.opt_local.statusline = " %{fnamemodify(get(w:, 'netrw_treetop', getcwd()), ':~:h')}"
    -- netrw maps <2-LeftMouse> to -, so a double-click would go up a directory
    map('n', '<2-LeftMouse>', '<Nop>', { buffer = args.buf })
    map('n', '?', explorer_help, { buffer = args.buf, desc = 'Toggle explorer keys' })
    map('n', 'D', explorer_delete, { buffer = args.buf, nowait = true, desc = 'Delete file or folder' })
    map('n', 'R', explorer_rename, { buffer = args.buf, nowait = true, desc = 'Rename or move' })
    map('n', '%', explorer_new, { buffer = args.buf, nowait = true, desc = 'New file' })
    map('n', 'd', function() explorer_new(true) end, { buffer = args.buf, nowait = true, desc = 'New folder' })
    -- netrw's own refresh opens the root in the edit window (netrw_chgwin) and forgets the expanded folders
    map('n', '<C-l>', explorer_reload, { buffer = args.buf, desc = 'Refresh' })
    -- remap: - and gn are netrw mappings; they move the tree root
    map('n', 'h', '-', { buffer = args.buf, remap = true, desc = 'Up to the parent directory' })
    map('n', 'l', function()
      local line = vim.fn.getline('.')
      return line:find('/$') and line ~= '../' and 'gn' or '<CR>'
    end, { buffer = args.buf, remap = true, expr = true, desc = 'Go into the directory, or open the file' })
    -- netrw sets the filetype again on every redraw, which wipes the marks; later: the listing is filled in after it
    explorer_refresh_later()
  end,
})

-- nowinfixwidth: Lexplore pins the width, which would stick to the reused window
autocmd('WinEnter', {
  desc = 'Explorer sidebar left as the only window collapses into an empty buffer',
  callback = function()
    if vim.api.nvim_get_current_buf() ~= vim.t.netrw_lexbufnr or #vim.api.nvim_tabpage_list_wins(0) > 1 then return end
    vim.cmd('enew | setlocal nowinfixwidth')
    vim.t.netrw_lexbufnr = nil
  end,
})

autocmd('QuickFixCmdPost', {
  pattern = { 'grep', 'grepadd' },
  command = 'cwindow',
})

-- s is a path, or path:line:col:text from live grep
local function open_pick(s)
  local file, lnum, col
  if vim.fn.filereadable(s) == 0 then file, lnum, col = s:match('^(.-):(%d+):(%d+)') end
  vim.api.nvim_set_current_win(edit_window() or 0)
  vim.cmd.drop(vim.fn.fnameescape(file or s))
  if lnum then
    pcall(vim.api.nvim_win_set_cursor, 0, { tonumber(lnum), math.max(tonumber(col) - 1, 0) })
    vim.cmd('normal! zz')
  end
end

-- Statusline and command line, hidden while a TUI tab is focused
local function chrome(on)
  vim.o.laststatus = on and 2 or 0
  vim.o.cmdheight = on and 1 or 0
end

-- Runs a TUI in its own tab; a path or path:line:col written to $LIM_PICK is opened on exit
local function term(cmd, tmp)
  -- A string command is one of the fzf pickers
  local bin = type(cmd) == 'table' and cmd[1] or 'fzf'
  if vim.fn.executable(bin) == 0 then return vim.notify(bin .. ' is not installed', vim.log.levels.ERROR) end
  local pick, cwd = vim.fn.tempname(), vim.fn.getcwd()
  vim.cmd('tabnew')
  local buf = vim.api.nvim_get_current_buf()
  autocmd({ 'BufEnter', 'BufLeave' }, {
    buffer = buf,
    callback = function(args) chrome(args.event == 'BufLeave') end,
  })
  chrome(false)
  vim.fn.jobstart(cmd, {
    term = true,
    env = { LIM_PICK = pick },
    on_exit = function()
      if vim.api.nvim_buf_is_valid(buf) then vim.api.nvim_buf_delete(buf, { force = true }) end
      vim.cmd('checktime')
      local picked = vim.fn.filereadable(pick) == 1 and vim.fn.readfile(pick)[1]
      vim.fn.delete(pick)
      if tmp then vim.fn.delete(tmp) end
      -- The job ran in cwd, which can differ from the file window's: netrw gives its sidebar a local directory
      if picked and picked ~= '' then
        open_pick((picked:find('^/') or picked:find('://', 1, true)) and picked or cwd .. '/' .. picked)
      end
    end,
  })
  vim.cmd('startinsert')
end

local fzf_preview = " --preview 'head -n 200 -- {}'"

local function pick_files()
  term('rg --files --hidden --glob "!.git" | fzf' .. fzf_preview .. ' > "$LIM_PICK"')
end

-- Paths are shown relative to cwd
local function pick_list(paths)
  local src = vim.fn.tempname()
  vim.fn.writefile(vim.tbl_map(function(p) return vim.fn.fnamemodify(p, ':.') end, paths), src)
  term('fzf' .. fzf_preview .. ' < ' .. vim.fn.shellescape(src) .. ' > "$LIM_PICK"', src)
end

local function pick_buffers()
  local bufs = vim.fn.getbufinfo({ buflisted = 1 })
  table.sort(bufs, function(a, b) return a.lastused > b.lastused end)
  pick_list(vim.iter(bufs):map(function(b) return b.name ~= '' and b.name or nil end):totable())
end

local function pick_recent()
  pick_list(vim.tbl_filter(function(f) return vim.fn.filereadable(f) == 1 end, vim.v.oldfiles))
end

-- Live grep: rg reruns on every keystroke, Enter jumps to the match
local function pick_grep(query)
  local rg = '[ -n {q} ] && rg --column --line-number --no-heading --color=always --smart-case'
    .. ' --hidden --glob "!.git" -- {q} || true'
  term(': | fzf --disabled --ansi --delimiter : --query ' .. vim.fn.shellescape(query or '')
    .. " --bind 'start:reload:" .. rg .. "' --bind 'change:reload:" .. rg .. "'"
    .. " --preview 'cat -n -- {1}' --preview-window '+{2}/2' > \"$LIM_PICK\"")
end

-- One shell kept alive across toggles; 30% of the screen, capped for tall displays
local shell_buf
local function toggle_shell()
  local win = vim.fn.bufwinid(shell_buf or -1)
  if win ~= -1 then return pcall(vim.api.nvim_win_close, win, false) end
  vim.cmd('botright ' .. math.min(math.floor(vim.o.lines * 0.3), 15) .. 'split')
  vim.wo.winfixheight = true
  if shell_buf and vim.api.nvim_buf_is_valid(shell_buf) then
    vim.api.nvim_win_set_buf(0, shell_buf)
  else
    vim.cmd.terminal()
    shell_buf = vim.api.nvim_get_current_buf()
    vim.bo[shell_buf].buflisted = false
    map('t', '<C-t>', toggle_shell, { buffer = shell_buf, desc = 'Toggle Terminal' })
    map('t', '<C-k>', '<C-\\><C-n>', { buffer = shell_buf, desc = 'Leave terminal without leaving' })
    autocmd('BufEnter', { buffer = shell_buf, command = 'startinsert', desc = 'Entering the terminal goes straight to typing' })
    -- A non-zero exit keeps its message until the window closes; the wipe then makes the next toggle start a fresh shell
    autocmd('TermClose', { buffer = shell_buf, callback = function(args)
      if vim.api.nvim_buf_is_valid(args.buf) then vim.bo[args.buf].bufhidden = 'wipe' end
    end })
  end
  vim.cmd.startinsert()
end

map('n', '<leader>e', toggle_explorer, { desc = 'Toggle File Explorer' })
map('n', '<C-t>', toggle_shell, { desc = 'Toggle Terminal' })
map('n', '<leader>ff', pick_files, { desc = 'Find Files' })
map('n', '<leader>fg', pick_grep, { desc = 'Live Grep' })
map('n', '<leader>fc', function() pick_grep(vim.fn.expand('<cword>')) end, { desc = 'Grep Word Under Cursor' })
map('n', '<leader>fb', pick_buffers, { desc = 'Find Buffers' })
map('n', '<leader>fr', pick_recent, { desc = 'Recent Files' })
map('n', '<leader>fh', ':help ', { desc = 'Help Tags' })

map('n', '<leader>gg', function() term({ 'lazygit' }) end, { desc = 'Lazygit' })
map('n', '<leader>gb', function()
  git_notify({ 'blame', '-L', vim.fn.line('.') .. ',+1', '--', vim.fn.expand('%:p') }, 'no blame')
end, { desc = 'Git Blame Line' })
map('n', '<leader>gp', preview_hunk, { desc = 'Preview Hunk Inline' })
map('n', '<leader>gs', function() git_notify({ 'diff', 'HEAD', '--shortstat' }, 'no changes') end, { desc = 'Git Diff Shortstat (staged + unstaged)' })
-- silent!: plain wall aborts with E141 when an unnamed buffer is modified
map('n', '<leader>S', function() vim.cmd('silent! wall') term({ 'scooter' }) end, { desc = 'Scooter Search/Replace' })
map('n', '<leader>M', function()
  local on = vim.wo.conceallevel == 0
  vim.wo.conceallevel = on and 2 or 0
  vim.wo.concealcursor = on and 'nc' or ''
  vim.wo.linebreak = on
end, { desc = 'Toggle rendered Markdown view (markup hidden)' })
-- gree leaves two rows for a shell prompt; claim two extra rows and drop its final newline to fill the tab
map('n', '<leader>t', function()
  term({ 'bash', '-c', 'stty rows $(($(tput lines) + 2)); printf %s "$(gree -faddpBIcx .git,node_modules,target,dist,build,__pycache__,.venv,venv,.cache,.direnv,.mypy_cache,.pytest_cache,.next,nimcache,vendor,obj,.vs .)"; read -rsn1' })
end, { desc = 'Tree (gree), any key closes' })

map('n', '<leader>fm', 'mzgg=G`z', { desc = 'Format Buffer (Indent)' })
map('x', '<leader>fm', '=', { desc = 'Format Selection (Indent)' })
map('n', '<leader>u', function()
  vim.cmd.packadd('nvim.undotree')
  local tree = vim.iter(vim.api.nvim_tabpage_list_wins(0)):find(function(win)
    return vim.bo[vim.api.nvim_win_get_buf(win)].filetype == 'nvim-undotree'
  end)
  if tree then return vim.api.nvim_win_close(tree, true) end
  local win = edit_window()
  if not win then return end
  vim.api.nvim_set_current_win(win)
  if require('undotree').open({ command = 'topleft 10new' }) then return end
  -- The tree undoes through nvim_buf_call, which fires no TextChanged for the file
  local src = vim.api.nvim_win_get_buf(win)
  autocmd('CursorMoved', { buffer = 0, callback = function() git_signs_later(src) end })
  vim.wo.winfixheight = true
  vim.api.nvim_win_set_height(0, math.min(vim.api.nvim_win_text_height(0, {}).all, 10))
end, { desc = 'Undo Tree' })

-- New splits start with an empty buffer instead of a second view of the current one
for _, lhs in ipairs({ '<C-w>s', '<C-w><C-s>', '<C-w>S' }) do
  map('n', lhs, '<cmd>new<CR>', { desc = 'Split below, empty buffer' })
end
for _, lhs in ipairs({ '<C-w>v', '<C-w><C-v>' }) do
  map('n', lhs, '<cmd>vnew<CR>', { desc = 'Split right, empty buffer' })
end
for cmd, to in pairs({ split = 'new', vsplit = 'vnew' }) do
  for i = 2, #cmd do
    local from = cmd:sub(1, i)
    map('ca', from, function() return vim.fn.getcmdtype() == ':' and vim.fn.getcmdline() == from and to or from end, { expr = true })
  end
end

for key, side in pairs({ h = 'left', j = 'bottom', k = 'top', l = 'right' }) do
  map('n', '<C-' .. key .. '>', '<C-w>' .. key, { desc = 'Move to ' .. side .. ' window' })
end
-- Arrow = the way the divider moves; the far right/bottom window moves its other border, so the sign flips
for key, v in pairs({ Up = { '', 'j', -5 }, Down = { '', 'j', 5 }, Left = { 'vertical ', 'l', -5 }, Right = { 'vertical ', 'l', 5 } }) do
  map('n', '<C-' .. key .. '>', function()
    local last = vim.fn.winnr() == vim.fn.winnr(v[2])
    vim.cmd(('%sresize %+d'):format(v[1], last and -v[3] or v[3]))
  end, { desc = 'Window: push divider ' .. key:lower() })
end

map('n', 'n', 'nzzzv', { desc = 'Next search result and center' })
map('n', 'N', 'Nzzzv', { desc = 'Previous search result and center' })
map('n', '<Esc>', '<cmd>nohlsearch<CR>', { desc = 'Clear search highlighting' })
-- remap: % is itself a matchit mapping (if/endif, tags)
map({ 'n', 'x', 'o' }, 'mm', '%', { remap = true, desc = 'Jump to matching bracket' })

-- silent!: at the first or last line the move fails with E16, which would also drop the selection
map('n', '<A-j>', '<cmd>silent! m .+1<CR>==', { desc = 'Move line down' })
map('n', '<A-k>', '<cmd>silent! m .-2<CR>==', { desc = 'Move line up' })
map('x', 'J', ":silent! m '>+1<CR>gv=gv", { desc = 'Move text down' })
map('x', 'K', ":silent! m '<-2<CR>gv=gv", { desc = 'Move text up' })
map('x', '<', '<gv', { desc = 'Indent left and reselect' })
map('x', '>', '>gv', { desc = 'Indent right and reselect' })

map('i', '<Tab>', function()
  if vim.fn.pumvisible() == 1 then
    return vim.fn.complete_info({ 'selected' }).selected ~= -1 and '<C-y>' or '<C-n>'
  end
  return '<Tab>'
end, { expr = true, desc = 'Accept or select next completion' })

map('i', '<S-Tab>', function()
  return vim.fn.pumvisible() == 1 and '<C-p>' or '<S-Tab>'
end, { expr = true, desc = 'Select previous completion' })
