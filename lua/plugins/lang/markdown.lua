---@type LazySpec[]
return {
  {
    'bullets-vim/bullets.nvim',
    ft = { 'markdown', 'text', 'gitcommit' },
    ---@module "bullets"
    ---@type bullets.Config
    opts = {
      enabled_file_types = { 'markdown', 'text', 'gitcommit' },
    },
  },
  --- Rendering Markdown
  {
    'MeanderingProgrammer/render-markdown.nvim',
    ft = { 'markdown', 'Avante' },
    cmd = 'RenderMarkdown',
    dependencies = { 'nvim-treesitter/nvim-treesitter' },
    ---@type LazyKeys[]
    keys = {
      {
        '<Leader>um',
        '<Cmd>RenderMarkdown toggle<CR>',
        desc = 'Toggle markdown rendering',
      },
      {
        '<LocalLeader>t',
        function()
          require('render-markdown').buf_toggle()
        end,
        desc = 'Toggle rendering',
        ft = { 'markdown' },
      },
      {
        '<localleader>p',
        function()
          require('render-markdown').preview()
        end,
        desc = 'Preview rendering',
        ft = { 'markdown' },
      },
    },
    ---@module "render-markdown"
    ---@type render.md.Config
    opts = {
      file_types = { 'markdown' },
      completions = {
        blink = { enabled = true },
        lsp = { enabled = true },
      },
    },
  },
}
