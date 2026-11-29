---@diagnostic disable: unused-local, redundant-parameter
local gh = function(x)
  return 'https://github.com/' .. x
end
--=============================================================================
-- LSP — lspconfig
--=============================================================================
vim.pack.add {
  gh 'neovim/nvim-lspconfig',
}
vim.lsp.enable 'lua_ls'
vim.lsp.enable 'astro'
vim.lsp.enable 'zls'
vim.lsp.enable 'clangd'
vim.lsp.enable 'gopls'
vim.lsp.enable 'rust_analyzer'
vim.lsp.enable 'dockerls'
vim.lsp.enable 'nushell'
vim.lsp.enable 'tinymist'
vim.lsp.enable 'jsonls'
vim.lsp.enable 'ts_ls'

-- nixd: packages from the tack pins (there is no channel), options from
-- default.nix — `hosts.desktop.options` for the NixOS modules and
-- `maidOptions` for the nix-maid submodules in modules/maidModule/.
-- Evaluating default.nix rather than a channel keeps completion from drifting
-- from what `just rebuild` builds.
-- NOTE: nixd resolves option paths only after a `config.` / `options.` prefix,
-- so top-level `file.home` / `packages` in nix-maid modules stay uncompleted.
vim.lsp.config('nixd', {
  settings = {
    nixd = {
      formatting = { command = { 'nixfmt' } },
      nixpkgs = { expr = '(import /home/qwerhyy/nixos-config/default.nix { }).pkgs' },
      options = {
        nixos = { expr = '(import /home/qwerhyy/nixos-config/default.nix { }).hosts.desktop.options' },
        maid = { expr = '(import /home/qwerhyy/nixos-config/default.nix { }).maidOptions' },
      },
    },
  },
})
vim.lsp.enable 'nixd'
vim.lsp.enable 'superhtml'
vim.lsp.enable 'ziggy'
vim.lsp.enable 'ziggy_schema'
vim.lsp.enable 'gleam'

--=============================================================================
-- LSP UX
--=============================================================================
vim.api.nvim_create_autocmd('LspAttach', {
  callback = function(args)
    vim.lsp.inlay_hint.enable(true, { bufnr = args.buf })
  end,
})

vim.diagnostic.config {
  signs = {
    text = {
      [vim.diagnostic.severity.ERROR] = '●',
      [vim.diagnostic.severity.WARN] = '●',
      [vim.diagnostic.severity.INFO] = '●',
      [vim.diagnostic.severity.HINT] = '●',
    },
  },
  underline = false,
  virtual_text = true,
  update_in_insert = false,
  severity_sort = true,
}
