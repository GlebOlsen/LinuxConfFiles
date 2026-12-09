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

vim.g.netrw_banner = 0
vim.g.netrw_liststyle = 3
vim.g.netrw_bufsettings = 'noma nomod nu rnu nobl nowrap ro'

autocmd('ColorScheme', {
  callback = function()
    local function hl(key, colors)
      for color, groups in pairs(colors) do
        for _, group in ipairs(groups) do vim.api.nvim_set_hl(0, group, { [key] = color }) end
      end
    end
    hl('bg', {
      ['#5C7500'] = { 'Visual' },
      ['#262626'] = { 'CursorLine' },
      NONE = { 'SignColumn', 'NormalFloat', 'PmenuSbar' },
    })
    -- javaScriptBraces: JS has no bundled treesitter parser; legacy syntax links braces to Function
    hl('fg', {
      ['#FFFFFF'] = { 'Identifier', 'Special', 'javaScriptBraces' },
      ['#FF00FF'] = { 'Statement', 'PreProc' },
      ['#00FF00'] = { 'Function', '@function.builtin' },
      ['#3399FF'] = { 'Type', '@type.builtin' },
      ['#FFFF00'] = { 'Constant', '@constant.builtin' },
      ['#FF8000'] = { 'String', 'Character' },
      ['#00FFFF'] = { 'Operator' },
      ['#8AD0FF'] = { 'LineNrAbove' },
      ['#FFC799'] = { 'LineNrBelow' },
    })
    vim.api.nvim_set_hl(0, 'CursorLineNr', { fg = '#B3FF00', bg = '#262626', bold = true })
    vim.api.nvim_set_hl(0, 'Comment', { fg = '#A8C4E6' })
    vim.api.nvim_set_hl(0, 'Pmenu', { fg = '#FFFFFF', bg = 'NONE' })
    vim.api.nvim_set_hl(0, 'PmenuSel', { fg = '#000000', bg = '#FFFFFF' })
    vim.api.nvim_set_hl(0, 'StatusLine', { fg = '#000000', bg = '#B3FF00', bold = true })
    vim.api.nvim_set_hl(0, 'StatusLineNC', { fg = '#C4BAA8', bg = '#2A2119' })
    vim.api.nvim_set_hl(0, 'WinSeparator', { fg = '#B3FF00' })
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

-- BufEnter: branch is per buffer; FocusGained: branch switched outside nvim; DirChanged: unnamed buffers
autocmd({ 'BufEnter', 'FocusGained', 'DirChanged' }, {
  callback = function(args)
    if vim.bo[args.buf].buftype ~= '' then return end
    local name = vim.api.nvim_buf_get_name(args.buf)
    local dir = name ~= '' and vim.fn.fnamemodify(name, ':h') or vim.fn.getcwd()
    vim.system({ 'git', '-C', dir, 'rev-parse', '--abbrev-ref', 'HEAD' }, { text = true }, vim.schedule_wrap(function(obj)
      if not vim.api.nvim_buf_is_valid(args.buf) then return end
      local head = obj.code == 0 and vim.trim(obj.stdout or '') or ''
      vim.b[args.buf].git_head = head ~= '' and ('  ⎇ ' .. head .. ' ') or ''
    end))
  end,
})

autocmd('VimEnter', {
  desc = 'Change cwd to directory passed as argument',
  callback = function()
    local arg = vim.fn.argv(0)
    if arg ~= '' and vim.fn.isdirectory(arg) == 1 then
      vim.cmd('cd ' .. vim.fn.fnameescape(arg))
    end
  end,
})

-- BufEnter: built-in autoread only rechecks the buffer being entered, not files open in other windows
autocmd({ 'FocusGained', 'BufEnter' }, {
  desc = 'Reload files changed outside Neovim',
  callback = function()
    if vim.fn.getcmdwintype() == '' then vim.cmd('checktime') end
  end,
})

autocmd('FileType', {
  pattern = 'netrw',
  desc = 'Statusline shows the parent of the tree root; stop double-click from going up a directory (netrw maps <2-LeftMouse> to -)',
  callback = function(args)
    vim.opt_local.statusline = " %{fnamemodify(get(w:, 'netrw_treetop', getcwd()), ':~:h')}"
    map('n', '<2-LeftMouse>', '<Nop>', { buffer = args.buf })
  end,
})

autocmd('WinEnter', {
  desc = 'Explorer left as the only window collapses into an empty buffer',
  callback = function()
    if vim.bo.filetype ~= 'netrw' or #vim.api.nvim_tabpage_list_wins(0) > 1 then return end
    vim.cmd('enew | setlocal statusline=')
    vim.t.netrw_lexbufnr = nil
  end,
})

autocmd('QuickFixCmdPost', {
  pattern = { 'grep', 'grepadd' },
  command = 'cwindow',
})

local function open_pick(s)
  local file, lnum, col = s:match('^(.-):(%d+):(%d+)')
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
  local pick = vim.fn.tempname()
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
      if vim.api.nvim_get_current_buf() == buf then chrome(true) end
      if vim.api.nvim_buf_is_valid(buf) then vim.api.nvim_buf_delete(buf, { force = true }) end
      vim.cmd('checktime')
      local picked = vim.fn.filereadable(pick) == 1 and vim.fn.readfile(pick)[1]
      vim.fn.delete(pick)
      if tmp then vim.fn.delete(tmp) end
      if picked and picked ~= '' then open_pick(picked) end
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
  local names = vim.tbl_map(function(b) return b.name end, bufs)
  pick_list(vim.tbl_filter(function(name) return name ~= '' end, names))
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

local function blame_line()
  local out = vim.fn.systemlist({
    'git', '-C', vim.fn.expand('%:p:h'), 'blame', '-L', vim.fn.line('.') .. ',+1', '--', vim.fn.expand('%:p'),
  })
  vim.notify(out[1] or 'no blame')
end

local function diff_stat()
  local out = vim.fn.systemlist({ 'git', '-C', vim.fn.expand('%:p:h'), 'diff', 'HEAD', '--shortstat' })
  vim.notify(vim.trim(out[1] or '') ~= '' and vim.trim(out[1]) or 'no changes')
end

-- Negative netrw_winsize is absolute columns: 25% of the screen, capped for wide displays
local function toggle_explorer()
  vim.g.netrw_winsize = -math.min(math.floor(vim.o.columns * 0.25), 40)
  vim.cmd('Lexplore!')
end

-- One shell kept alive across toggles; 30% of the screen, capped for tall displays
local shell_buf
local function toggle_shell()
  local win = shell_buf and vim.fn.bufwinid(shell_buf) or -1
  if win ~= -1 then
    pcall(vim.api.nvim_win_close, win, false)
    return
  end
  vim.cmd('botright ' .. math.min(math.floor(vim.o.lines * 0.3), 15) .. 'split')
  vim.wo.winfixheight = true
  -- jobwait -1 = still running; a shell that exited non-zero leaves a dead buffer behind
  if shell_buf and vim.api.nvim_buf_is_valid(shell_buf) and vim.fn.jobwait({ vim.bo[shell_buf].channel }, 0)[1] == -1 then
    vim.api.nvim_win_set_buf(0, shell_buf)
  else
    vim.cmd.terminal()
    shell_buf = vim.api.nvim_get_current_buf()
    vim.bo[shell_buf].buflisted = false
    map('t', '<C-t>', toggle_shell, { buffer = shell_buf, desc = 'Toggle Terminal' })
    map('t', '<C-k>', '<C-\\><C-n>', { buffer = shell_buf, desc = 'Leave terminal without leaving' })
    autocmd('BufEnter', { buffer = shell_buf, command = 'startinsert', desc = 'Entering the terminal goes straight to typing' })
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
map('n', '<leader>gb', blame_line, { desc = 'Git Blame Line' })
map('n', '<leader>gs', diff_stat, { desc = 'Git Diff Shortstat (staged + unstaged)' })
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
map('v', '<leader>fm', '=', { desc = 'Format Selection (Indent)' })
map('n', '<leader>u', function()
  vim.cmd.packadd('nvim.undotree')
  if require('undotree').open({ command = 'topleft 10new' }) then return end
  vim.api.nvim_win_set_height(0, math.min(vim.api.nvim_win_text_height(0, {}).all, 10))
end, { desc = 'Undo Tree' })

-- New splits start with an empty buffer instead of a second view of the current one
map('n', '<C-w>s', '<cmd>new<CR>', { desc = 'Split below, empty buffer' })
map('n', '<C-w>v', '<cmd>vnew<CR>', { desc = 'Split right, empty buffer' })
for from, to in pairs({ sp = 'new', split = 'new', vs = 'vnew', vsplit = 'vnew' }) do
  vim.cmd(("cnoreabbrev <expr> %s getcmdtype() == ':' && getcmdline() ==# '%s' ? '%s' : '%s'"):format(from, from, to, from))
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

map('n', '<A-j>', '<cmd>m .+1<CR>==', { desc = 'Move line down' })
map('n', '<A-k>', '<cmd>m .-2<CR>==', { desc = 'Move line up' })
map('v', 'J', ":m '>+1<CR>gv=gv", { desc = 'Move text down' })
map('v', 'K', ":m '<-2<CR>gv=gv", { desc = 'Move text up' })
map('v', '<', '<gv', { desc = 'Indent left and reselect' })
map('v', '>', '>gv', { desc = 'Indent right and reselect' })

map('i', '<Tab>', function()
  if vim.fn.pumvisible() == 1 then
    return vim.fn.complete_info({ 'selected' }).selected ~= -1 and '<C-y>' or '<C-n>'
  end
  return '<Tab>'
end, { expr = true, desc = 'Accept or select next completion' })

map('i', '<S-Tab>', function()
  return vim.fn.pumvisible() == 1 and '<C-p>' or '<S-Tab>'
end, { expr = true, desc = 'Select previous completion' })
