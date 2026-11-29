-- plugins/format.lua — 统一走 treefmt（没有 flake，所以不用 `nix fmt`）
-- 从文件目录向上找项目标记（treefmt 配置，或 treefmt-nix 的 projectRootFile
-- `default.nix`），找到就把内容经 stdin 交给 `treefmt --stdin <abs>`
-- （cwd = 项目根，配置来自 shell.nix 里生成的 treefmt.toml）；
-- treefmt 失败或不认这个文件时才用下面这张两行的兜底表。

local fallback = {
  lua = { 'stylua', '--search-parent-directories', '-' },
  nix = { 'nixfmt' },
}

-- treefmt.toml 由 treefmt-nix 生成，不再落盘，所以还要认 default.nix
local markers = { 'treefmt.toml', '.treefmt.toml', 'default.nix' }

local function find_root(dir)
  while dir ~= '' and dir ~= '/' do
    for _, name in ipairs(markers) do
      if vim.uv.fs_stat(dir .. '/' .. name) then
        return dir
      end
    end
    local parent = vim.fn.fnamemodify(dir, ':h')
    if parent == dir then
      break
    end
    dir = parent
  end
end

local function run(cmd, input, cwd)
  local opts = { stdin = input }
  if cwd then
    opts.cwd = cwd
  end
  return vim.system(cmd, opts):wait()
end

local function apply(out)
  local lines = vim.split(out, '\n', { plain = true })
  if lines[#lines] == '' then
    table.remove(lines)
  end
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
end

local function format()
  if vim.bo.buftype ~= '' then
    return
  end

  local view = vim.fn.winsaveview()
  local input = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), '\n')
  local abs = vim.api.nvim_buf_get_name(0)
  local root
  if abs ~= '' then
    abs = vim.fn.fnamemodify(abs, ':p')
    root = find_root(vim.fn.fnamemodify(abs, ':h'))
  end

  local out
  if root and vim.fn.executable 'treefmt' == 1 then
    local result = run({ 'treefmt', '--stdin', abs }, input, root)
    if result.code == 0 and result.stdout ~= '' then
      out = result.stdout
    end
  end

  if not out then
    local spec = fallback[vim.bo.filetype]
    if spec and vim.fn.executable(spec[1]) == 1 then
      local result = run({ spec[1], unpack(spec, 2) }, input)
      if result.code == 0 then
        out = result.stdout
      end
    end
  end

  if out then
    apply(out)
  end
  vim.fn.winrestview(view)
end

vim.api.nvim_create_autocmd('BufWritePre', {
  pattern = '*',
  callback = format,
})

vim.keymap.set({ 'n', 'x' }, '<Leader>F', format, { desc = 'Format buffer' })
