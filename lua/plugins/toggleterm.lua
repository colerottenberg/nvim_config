-- Terminal management

-- Cached tool terminals so each toggles the same instance.
local terms = {}
local pane_direction = 'vertical'

local function toggle_terminal()
  local count = vim.v.count
  if count > 1 then
    require('toggleterm').toggle(count, nil, nil, pane_direction)
  else
    require('toggleterm').toggle()
  end
end

local function toggle_pane(direction)
  pane_direction = direction
  require('toggleterm').toggle(nil, nil, nil, direction)
end

---@type LazySpec
return {
  'akinsho/toggleterm.nvim',
  cmd = { 'ToggleTerm', 'TermExec' },
  keys = {
    {
      '<F7>',
      '<Cmd>ToggleTerm<CR>',
      mode = { 'n', 't', 'i' },
      desc = 'Toggle terminal',
    },
    {
      [[<C-\>]],
      toggle_terminal,
      -- Keep the native terminal escape sequence <C-\><C-n> available by
      -- intentionally omitting terminal mode.
      mode = { 'n', 'i' },
      desc = 'Toggle terminal',
    },
    {
      [[<C-'>]],
      '<Cmd>ToggleTerm<CR>',
      mode = { 'n', 't', 'i' },
      desc = 'Toggle terminal',
    },
    {
      '<C-h>',
      '<Cmd>wincmd h<CR>',
      mode = { 't', 'i' },
      desc = 'Move to left window',
    },
    {
      '<C-j>',
      '<Cmd>wincmd j<CR>',
      mode = { 't', 'i' },
      desc = 'Move to lower window',
    },
    {
      '<C-k>',
      '<Cmd>wincmd k<CR>',
      mode = { 't', 'i' },
      desc = 'Move to upper window',
    },
    {
      '<C-l>',
      '<Cmd>wincmd l<CR>',
      mode = { 't', 'i' },
      desc = 'Move to right window',
    },
    { '<Leader>tf', '<Cmd>ToggleTerm direction=float<CR>', desc = 'Float terminal' },
    {
      '<Leader>th',
      function()
        toggle_pane('horizontal')
      end,
      desc = 'Horizontal terminal',
    },
    {
      '<Leader>tv',
      function()
        toggle_pane('vertical')
      end,
      desc = 'Vertical terminal',
    },
    { '<Leader>ts', '<Cmd>TermSelect<CR>', desc = 'Select terminal' },
    {
      '<Leader>tt',
      function()
        require('toggleterm').toggle(nil, nil, nil, 'tab')
      end,
      desc = 'Tab terminal',
    },
  },
  ---@module "toggleterm"
  ---@type ToggleTermConfig
  opts = {
    -- Keep these as ToggleTerm's universal "last terminal" mappings.
    -- The lazy.nvim key entries above ensure the plugin loads on demand.
    -- A count selects a terminal: 2<C-\> opens terminal 2 in a split.
    -- The custom <C-\> mapping chooses a split only when a count is used.
    open_mapping = { [[<c-'>]], 'F7' },
    direction = 'float',
    size = function(term)
      if term.direction == 'horizontal' then
        return vim.o.lines * 0.3
      elseif term.direction == 'vertical' then
        return vim.o.columns * 0.4
      else
        return 20
      end
    end,
    shading_factor = 2,
    on_create = function(t)
      vim.opt_local.foldcolumn = '0'
      vim.opt_local.signcolumn = 'no'
    end,
    insert_mappings = true,
    -- Do not map <C-\> inside terminal buffers; otherwise the first key in
    -- <C-\><C-n> toggles (closes) the terminal instead of leaving terminal mode.
    terminal_mappings = false,
    start_in_insert = true,
  },

  config = function(self, opts)
    local toggleterm = require('toggleterm')
    toggleterm.setup(opts)
  end,
}
