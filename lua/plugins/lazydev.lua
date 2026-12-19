-- Lua LS enrichment for Neovim config editing. The blink source is registered
-- in plugins/blink.lua.

return {
  'folke/lazydev.nvim',
  ft = 'lua',
  cmd = 'LazyDev',
  --- @module lazydev
  ---@type lazydev.Config
  opts = {
    library = {
      { path = '${3rd}/luv/library', words = { 'vim%.uv' } },
      { path = 'lazy.nvim', words = { 'Lazy' } },
      { path = 'snacks.nvim', words = { 'Snacks' } },
      { path = 'lazydev.nvim', words = { 'LazyDev' } },
      { path = 'powershell.nvim', words = { 'powershell' } },
      { path = 'rustaceanvim', words = { 'rustaceanvim' } },
      { path = 'rustowl', words = { 'rustowl' } },
    },
  },
}
