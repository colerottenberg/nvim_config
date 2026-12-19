-- Java: nvim-java sets up and drives jdtls. Must run before jdtls attaches,
-- so it loads on ft=java and enables the server itself.

---@type LazySpec
return {
  'nvim-java/nvim-java',
  ft = 'java',
  dependencies = {
    'MunifTanjim/nui.nvim',
    'mfussenegger/nvim-dap',
    'JavaHello/spring-boot.nvim',
  },
  ---@module "java"
  ---@type java.PartialConfig
  opts = {},
  config = function(_, opts)
    require('java').setup(opts)
    vim.lsp.enable('jdtls')
  end,
}
