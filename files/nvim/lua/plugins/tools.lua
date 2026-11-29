local highlight = {
  'SnacksIndent1',
  'SnacksIndent2',
  'SnacksIndent3',
  'SnacksIndent4',
  'SnacksIndent5',
  'SnacksIndent6',
  'SnacksIndent7',
  'SnacksIndent8',
}
-- snacks.nvim — pickers, indent guides, notifier, input/terminal.
-- `explorer` is intentionally NOT enabled: the file explorer stays mini.files.
require('snacks').setup {
  picker = {
    enabled = true,
    -- recent-file bonus on top of the fuzzy score
    frecency = true,
  },
  indent = {
    enabled = true,
    indent = {
      enabled = true,
      char = '│',
      -- only draw guides for the block the cursor is in; nothing when the
      -- cursor sits at an indentation level with no enclosing scope
      only_scope = true,
      -- cycle one colour per indent level (DiagnosticInfo/Hint/Warn/Error...)
      hl = highlight,
    },
    scope = { enabled = true, char = '│', underline = false },
    -- `chunk = { enabled = true }` renders whole blocks with ┌ └ corners
    -- chunk = { enabled = false },
    chunk = {
      -- when enabled, scopes will be rendered as chunks, except for the
      -- top-level scope which will be rendered as a scope.
      enabled = false,
      -- only show chunk scopes in the current window
      only_current = false,
      priority = 200,
      hl = highlight, ---@type string|string[] hl group for chunk scopes
      char = {
        corner_top = '┌',
        corner_bottom = '└',
        -- corner_top = "╭",
        -- corner_bottom = "╰",
        horizontal = '─',
        vertical = '│',
        arrow = '>',
      },
    },
    animate = { enabled = true, style = 'out', duration = { step = 15, total = 250 } },
  },
  notifier = {
    enabled = true,
    style = 'compact',
    top_down = true,
    timeout = 3000,
    width = { min = 40, max = 0.4 },
    level = vim.log.levels.INFO,
  },
  input = { enabled = true },
  terminal = { enabled = true, win = { style = 'terminal', border = 'rounded', backdrop = false } },
  -- no "big file" notification spam, just the size guard
  bigfile = { enabled = true, size = 1.5 * 1024 * 1024, notify = false },
  quickfile = { enabled = true, exclude = { 'latex', 'typst' } },
  bufdelete = { enabled = true },
}

-- mini.files: the file explorer
require('mini.files').setup()
require('mini.jump').setup()
require('mini.jump2d').setup()

-- mini.diff
require('mini.diff').setup {
  view = {
    style = 'sign',
    signs = { add = '│', change = '│', delete = '│' },
  },
}
vim.keymap.set('n', '<Leader>go', function()
  MiniDiff.toggle_overlay()
end, { desc = 'Diff overlay' })

-- codediff.nvim — also the backend for jj.nvim's diff module
require('codediff').setup()
vim.keymap.set('n', '<Leader>gv', '<Cmd>CodeDiff<CR>', { desc = 'CodeDiff' })

-- jj.nvim — jj subcommands from Neovim (`:J log`, `:J desc`, `:J st`, ...).
-- Picker backend: snacks. Log/status buffer keymaps keep their upstream
-- defaults; override them under `cmd.keymaps.log` / `cmd.keymaps.status`
-- if needed (nil disables one).
require('jj').setup {
  picker = { snacks = {} },
  diff = { backend = 'codediff' },
  cmd = {
    -- close the log buffer after <CR> checks out a revision
    close_on_edit = true,
    describe = {
      editor = { type = 'buffer', keymaps = { close = { '<C-c>', 'q' } } },
    },
  },
}

-- sidekick.nvim — terminal wrapper for AI CLIs (pi, claude, codex, opencode,
-- gemini, ...). Ships a `pi` adapter in `sk/cli/pi.lua` (`pi`, `--continue`,
-- `--resume`). Context is sent as `{this}` / `{file}` / `{selection}` /
-- `{diagnostics}` prompts.
--
-- NES (next edit suggestions) is disabled because it needs Copilot's
-- `copilot-language-server` LSP, which is not installed. Enable `nes` after
-- adding the server via `vim.lsp.enable 'copilot'`.
require('sidekick').setup {
  nes = { enabled = false },
  cli = {
    -- also reload buffers when an AI CLI edits them on disk
    watch = true,
    win = {
      layout = 'right',
      split = { width = 90 },
      -- `<C-.>` (the upstream hide key) is not encodable in many terminals, so
      -- add `<C-]>` (0x1D, always sent; unused by pi's keybindings) as a hide
      -- key that works in both normal and terminal mode.
      keys = {
        hide_ctrl_bracket = { '<C-]>', 'hide', mode = 'nt', desc = 'hide the CLI window' },
      },
    },
  },
}

-- stylua: ignore start
local sidekick = function(fn)
  return function() fn(require 'sidekick.cli') end
end

vim.keymap.set('n', '<Leader>aa', sidekick(function(cli) cli.toggle { name = 'pi' } end), { desc = 'pi toggle' })
vim.keymap.set('n', '<Leader>ai', sidekick(function(cli) cli.select() end), { desc = 'AI CLI select' })
vim.keymap.set({ 'n', 't' }, '<Leader>ad', sidekick(function(cli) cli.close() end), { desc = 'AI CLI detach' })
vim.keymap.set({ 'n', 'x' }, '<Leader>at', sidekick(function(cli) cli.send { msg = '{this}' } end), { desc = 'AI send this' })
vim.keymap.set('n', '<Leader>af', sidekick(function(cli) cli.send { msg = '{file}' } end), { desc = 'AI send file' })
vim.keymap.set('x', '<Leader>av', sidekick(function(cli) cli.send { msg = '{selection}' } end), { desc = 'AI send selection' })
vim.keymap.set({ 'n', 'x' }, '<Leader>ap', sidekick(function(cli) cli.prompt() end), { desc = 'AI prompt library' })
-- Mirror of the in-pane `<C-]>` hide key (buffer-local, set via `cli.win.keys`
-- below): from a normal buffer the same key brings the pane back, so `<C-]>`
-- toggles both ways. Normal mode only, to avoid stealing it from other
-- terminal buffers.
vim.keymap.set('n', '<C-]>', sidekick(function(cli) cli.toggle { name = 'pi', focus = true } end), { desc = 'pi show/hide' })
-- stylua: ignore end

-- mini.clue
local miniclue = require 'mini.clue'
miniclue.setup {
  triggers = {
    -- Leader triggers
    { mode = { 'n', 'x' }, keys = '<Leader>' },

    -- `[` and `]` keys
    { mode = 'n', keys = '[' },
    { mode = 'n', keys = ']' },

    -- Built-in completion
    { mode = 'i', keys = '<C-x>' },

    -- `g` key
    { mode = { 'n', 'x' }, keys = 'g' },

    -- Marks
    { mode = { 'n', 'x' }, keys = "'" },
    { mode = { 'n', 'x' }, keys = '`' },

    -- Registers
    { mode = { 'n', 'x' }, keys = '"' },
    { mode = { 'i', 'c' }, keys = '<C-r>' },

    -- Window commands
    { mode = 'n', keys = '<C-w>' },

    -- `z` key
    { mode = { 'n', 'x' }, keys = 'z' },

    -- `<Leader>j` group: jj commands + Jump2d
    { mode = 'n', keys = '<Leader>j' },

    -- `<Leader>a` group: sidekick AI CLIs
    { mode = 'n', keys = '<Leader>a' },
  },

  clues = {
    -- Enhance this by adding descriptions for <Leader> mapping groups
    miniclue.gen_clues.square_brackets(),
    miniclue.gen_clues.builtin_completion(),
    miniclue.gen_clues.g(),
    miniclue.gen_clues.marks(),
    miniclue.gen_clues.registers(),
    miniclue.gen_clues.windows(),
    miniclue.gen_clues.z(),

    -- <Leader>g group
    { mode = 'n', keys = '<Leader>g', desc = '+goto/git' },
    -- <Leader>v group
    { mode = 'n', keys = '<Leader>v', desc = '+jj' },
    -- <Leader>j group (jj commands + Jump2d)
    { mode = 'n', keys = '<Leader>j', desc = '+jj/jump' },
    -- <Leader>a group (sidekick AI CLIs)
    { mode = 'n', keys = '<Leader>a', desc = '+ai' },
  },
}

-- mini.hipatterns
local hipatterns = require 'mini.hipatterns'
hipatterns.setup {
  highlighters = {
    -- Highlight standalone 'FIXME', 'HACK', 'TODO', 'NOTE'
    fixme = { pattern = '%f[%w]()FIXME()%f[%W]', group = 'MiniHipatternsFixme' },
    hack = { pattern = '%f[%w]()HACK()%f[%W]', group = 'MiniHipatternsHack' },
    todo = { pattern = '%f[%w]()TODO()%f[%W]', group = 'MiniHipatternsTodo' },
    note = { pattern = '%f[%w]()NOTE()%f[%W]', group = 'MiniHipatternsNote' },

    -- Highlight hex color strings (`#rrggbb`) using that color
    hex_color = hipatterns.gen_highlighter.hex_color(),
  },
}
