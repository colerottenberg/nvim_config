-- Task runner.

return {
  'stevearc/overseer.nvim',
  cmd = { 'OverseerOpen', 'OverseerClose', 'OverseerToggle', 'OverseerShell', 'OverseerRun', 'OverseerTaskAction' },
  keys = {
    { '<Leader>mt', '<Cmd>OverseerToggle right<CR>', desc = 'Toggle Overseer' },
    { '<Leader>mc', '<Cmd>OverseerShell<CR>', desc = 'Run command' },
    { '<Leader>mr', '<Cmd>OverseerRun<CR>', desc = 'Run task' },
    { '<Leader>M', '<Cmd>OverseerRun<CR>', desc = 'Run task' },
    { '<Leader>ma', '<Cmd>OverseerTaskAction<CR>', desc = 'Task action' },
    {
      '<Leader>mi',
      function()
        vim.cmd.checkhealth('overseer')
      end,
      desc = 'Overseer info',
    },
  },
  ---@module "overseer"
  ---@type overseer.SetupOpts
  opts = {
    dap = true,
    strategy = 'toggleterm',
    task_list = {
      keymaps = {
        ['d'] = { 'keymap.run_action', opts = { action = 'dispose' }, desc = 'Dispose task' },
        ['q'] = '<Cmd>close<CR>',
        ['K'] = 'IncreaseDetail',
        ['J'] = 'DecreaseDetail',
        ['<C-p>'] = 'ScrollOutputUp',
        ['<C-n>'] = 'ScrollOutputDown',
      },
    },
  },
}
