-- Split navigation + resizing (seamless with tmux/wezterm/kitty).

---@type LazySpec
return {
  'mrjones2014/smart-splits.nvim',
  keys = {
    {
      '<C-w><C-H>',
      function()
        require('smart-splits').move_cursor_left()
      end,
      desc = 'Move to left split',
    },
    {
      '<C-w><C-J>',
      function()
        require('smart-splits').move_cursor_down()
      end,
      desc = 'Move to below split',
    },
    {
      '<C-w><C-K>',
      function()
        require('smart-splits').move_cursor_up()
      end,
      desc = 'Move to above split',
    },
    {
      '<C-w><C-L>',
      function()
        require('smart-splits').move_cursor_right()
      end,
      desc = 'Move to right split',
    },
    {
      '<C-Up>',
      function()
        require('smart-splits').resize_up()
      end,
      desc = 'Resize split up',
    },
    {
      '<C-Down>',
      function()
        require('smart-splits').resize_down()
      end,
      desc = 'Resize split down',
    },
    {
      '<C-Left>',
      function()
        require('smart-splits').resize_left()
      end,
      desc = 'Resize split left',
    },
    {
      '<C-Right>',
      function()
        require('smart-splits').resize_right()
      end,
      desc = 'Resize split right',
    },
    {
      '<leader><leader>h',
      function()
        require('smart-splits').swap_buf_left()
      end,
      desc = 'Swap Buffer Left',
    },
    {
      '<leader><leader>l',
      function()
        require('smart-splits').swap_buf_right()
      end,
      desc = 'Swap Buffer Right',
    },
    {
      '<leader><leader>j',
      function()
        require('smart-splits').swap_buf_down()
      end,
      desc = 'Swap Buffer Down',
    },
    {
      '<leader><leader>k',
      function()
        require('smart-splits').swap_buf_up()
      end,
      desc = 'Swap Buffer Up',
    },
  },
  ---@module "smart-splits"
  ---@type SmartSplitsSetupOpts
  opts = {
    ignored_filetypes = { 'nofile', 'quickfix', 'qf', 'prompt' },
    ignored_buftypes = { 'nofile' },
  },
}
