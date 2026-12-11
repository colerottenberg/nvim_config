-- Rust: rustaceanvim (owns rust_analyzer; loads on ft=rust) + crates.nvim.
-- All rust keymaps live in this file's `keys` table below (cpp.lua style;
-- lazy binds them buffer-locally for ft=rust). Cargo.toml keymaps are set by
-- an autocmd in the crates.nvim spec, gated by filename because Cargo.toml is
-- ft=toml and `ft`-gated keys would leak into every toml buffer.
--
-- rustaceanvim does not support rust-analyzer's Run/Debug CodeLens, so the
-- built-in `grx` (vim.lsp.codelens.run) crashes for Rust. Those lenses are
-- disabled in the server settings below and the working `:RustLsp` commands
-- are mapped instead. `:RustLsp` is buffer-local and only exists after
-- rust-analyzer attaches; these bodies run lazily on keypress.

-- Run a :RustLsp subcommand (string or table, e.g. { 'run', bang = true }).
local function rustlsp(cmd)
  return function()
    vim.cmd.RustLsp(cmd)
  end
end

-- Prompt for extra executable args, then run the given :RustLsp subcommand.
-- Args must be passed as a list so each token becomes a separate argument;
-- a single "subcmd args" string is read by :RustLsp as one (unknown) subcommand.
local function with_args(subcmd)
  return function()
    vim.ui.input({ prompt = subcmd .. ' args: ' }, function(input)
      if input == nil then
        return
      end -- cancelled
      local cmd = vim.split(input, '%s+', { trimempty = true })
      table.insert(cmd, 1, subcmd)
      vim.cmd.RustLsp(cmd)
    end)
  end
end

-- Run a cargo task from overseer's built-in cargo template.
-- Task names are 'cargo <args>' (see :OverseerRun inside a cargo project).
local function cargo(name)
  return function()
    require('overseer').run_task({ name = name })
  end
end

-- LLDB init commands that load rustc's pretty-printers (String, Vec, HashMap...).
-- Replaces rustaceanvim's `load_rust_types`, which forwards lldb_commands
-- verbatim; a blank line there makes LLDB fail the launch with
-- "error: empty command". Newer toolchains ship only lldb_lookup.py (which
-- registers everything on import); older ones also ship lldb_commands.
-- Runs per debug launch, so a project's rust-toolchain.toml is respected.
local function rust_lldb_init_commands(cwd)
  local res = vim.system({ 'rustc', '--print', 'sysroot' }, { text = true, cwd = cwd or vim.fn.getcwd() }):wait()
  if res.code ~= 0 then
    return {}
  end
  local etc = vim.fs.joinpath(vim.trim(res.stdout), 'lib', 'rustlib', 'etc')
  local lookup = vim.fs.joinpath(etc, 'lldb_lookup.py')
  if not vim.uv.fs_stat(lookup) then
    return {}
  end
  local cmds = { ('command script import "%s"'):format(lookup) }
  local f = io.open(vim.fs.joinpath(etc, 'lldb_commands'), 'r')
  if f then
    for line in f:lines() do
      line = vim.trim(line)
      if line ~= '' and not vim.startswith(line, '#') then
        table.insert(cmds, line)
      end
    end
    f:close()
  end
  return cmds
end

-- ── Named nvim-dap configurations ────────────────────────────────────────
--
-- rustaceanvim owns the configurations generated from Cargo/rust-analyzer.
-- These entries are separate, session-only configurations for executables
-- that the user wants to launch repeatedly without answering the prompts
-- again.
local named_rust_configs = {}
local named_rust_config_order = {}

local function setup_rust_dap()
  local dap = require('dap')
  dap.configurations.rust = dap.configurations.rust or {}
  return dap
end

-- Prefer the adapter already configured by Mason/nvim-dap. If it has not
-- been registered yet, reuse rustaceanvim's resolved adapter so custom
-- configurations work before :RustLsp debuggables has been invoked.
local function rust_adapter_name()
  local dap = setup_rust_dap()

  if dap.adapters.codelldb then
    return 'codelldb'
  end

  local ok, rust_config = pcall(require, 'rustaceanvim.config')
  if ok and rust_config.dap then
    local adapter = rust_config.dap.adapter
    if type(adapter) == 'function' then
      local adapter_ok
      adapter_ok, adapter = pcall(adapter)
      if not adapter_ok then
        adapter = nil
      end
    end

    if type(adapter) == 'table' then
      local name = adapter.type == 'server' and 'codelldb' or 'lldb'
      dap.adapters[name] = dap.adapters[name] or adapter
      return name
    end
  end

  if dap.adapters.lldb then
    return 'lldb'
  end

  vim.notify('Rust DAP requires codelldb or lldb-dap', vim.log.levels.ERROR)
  return nil
end

local function resolve_path(path, base)
  path = vim.trim(path or '')
  if path == '' then
    return nil
  end

  path = vim.fn.expand(path)
  if vim.fn.isabsolutepath(path) == 1 then
    return vim.fs.normalize(path)
  end

  return vim.fs.normalize(vim.fs.joinpath(base or vim.fn.getcwd(), path))
end

local function parse_dap_args(input)
  if input == '' then
    return {}
  end
  return vim.split(input, '%s+', { trimempty = true })
end

local function add_named_rust_config(config)
  local dap = setup_rust_dap()
  local previous = named_rust_configs[config.name]

  if previous then
    for index, entry in ipairs(dap.configurations.rust) do
      if entry == previous then
        table.remove(dap.configurations.rust, index)
        break
      end
    end
  else
    table.insert(named_rust_config_order, config.name)
  end

  named_rust_configs[config.name] = config
  table.insert(dap.configurations.rust, config)
  return dap
end

local function run_named_rust_config(config)
  local dap = setup_rust_dap()
  dap.run(vim.deepcopy(config))
end

-- Create a concrete configuration once. Do not store prompt functions in the
-- DAP table: subsequent launches should reuse exactly what the user entered.
local function create_named_rust_config()
  local adapter = rust_adapter_name()
  if not adapter then
    return
  end

  vim.ui.input({ prompt = 'Rust DAP configuration name: ' }, function(name)
    if name == nil then
      return
    end
    name = vim.trim(name)
    if name == '' then
      vim.notify('Rust DAP configuration name cannot be empty', vim.log.levels.WARN)
      return
    end

    vim.ui.input({
      prompt = 'Working directory: ',
      default = vim.fn.getcwd(),
      completion = 'dir',
    }, function(input_cwd)
      local cwd = resolve_path(input_cwd)
      if not cwd then
        return
      end

      local cwd_stat = vim.uv.fs_stat(cwd)
      if not cwd_stat or cwd_stat.type ~= 'directory' then
        vim.notify('Rust DAP working directory does not exist: ' .. cwd, vim.log.levels.ERROR)
        return
      end

      vim.ui.input({
        prompt = 'Executable: ',
        default = vim.fs.joinpath(vim.fn.getcwd(), 'target', 'debug'),
        completion = 'file',
      }, function(input_program)
        local program = resolve_path(input_program, cwd)
        if not program then
          return
        end

        local program_stat = vim.uv.fs_stat(program)
        if not program_stat or program_stat.type ~= 'file' then
          vim.notify('Rust DAP executable does not exist: ' .. program, vim.log.levels.ERROR)
          return
        end

        vim.ui.input({ prompt = 'Arguments: ', completion = 'file' }, function(input_args)
          if input_args == nil then
            return
          end

          local config = {
            name = name,
            type = adapter,
            request = 'launch',
            program = program,
            cwd = cwd,
            args = parse_dap_args(input_args),
            stopOnEntry = false,
            sourceLanguages = { 'rust' },
            initCommands = rust_lldb_init_commands(cwd),
          }

          if adapter == 'lldb' then
            config.console = 'integratedTerminal'
          end

          local dap = add_named_rust_config(config)
          vim.notify('Saved Rust DAP configuration: ' .. name, vim.log.levels.INFO)
          dap.run(vim.deepcopy(config))
        end)
      end)
    end)
  end)
end

local function pick_named_rust_config()
  if #named_rust_config_order == 0 then
    vim.notify('No named Rust DAP configurations', vim.log.levels.INFO)
    return
  end

  vim.ui.select(named_rust_config_order, { prompt = 'Rust DAP configuration:' }, function(name)
    local config = name and named_rust_configs[name]
    if config then
      run_named_rust_config(config)
    end
  end)
end

---@type LazySpec[]
return {
  {
    'mrcjkb/rustaceanvim',
    version = '^9',
    lazy = false,
    init = function()
      -- rustaceanvim reads this global; must exist before the rust ftplugin runs.
      ---@type rustaceanvim.Opts
      vim.g.rustaceanvim = {
        server = {
          default_settings = {
            ['rust-analyzer'] = {
              files = { exclude = { '.direnv', '.git', 'target' } },
              check = { command = 'clippy', extraArgs = { '--no-deps' } },
              cargo = { features = 'all' },
              -- Only visible via the inlay-hint toggle in config/lsp.lua.
              inlayHints = {
                lifetimeElisionHints = { enable = 'skip_trivial' },
                closureReturnTypeHints = { enable = 'with_block' },
              },
              -- Run/Debug lenses would surface the broken `grx` path (see header).
              lens = {
                run = { enable = false },
                debug = { enable = false },
              },
            },
          },
        },
        -- The adapter is left to rustaceanvim's auto-detection (Mason codelldb,
        -- correct liblldb per OS). Rust type formatters are loaded by
        -- rust_lldb_init_commands() instead of `load_rust_types` (see above).
        dap = {
          load_rust_types = function()
            return false
          end,
          -- configuration = function()
          --   return {
          --     name = 'Rust debug client',
          --     type = 'codelldb',
          --     request = 'launch',
          --     stopOnEntry = false,
          --     sourceLanguages = { 'rust' },
          --     initCommands = rust_lldb_init_commands(),
          --   }
          -- end,
        },
        tools = {
          enable_clippy = false,
          executor = 'toggleterm', -- runnables/debuggables output in toggleterm
        },
      }

      -- Keep the Rust configuration table available when nvim-dap is loaded
      -- by another DAP key before a Rust buffer has attached.
      vim.api.nvim_create_autocmd('User', {
        pattern = 'DapConfigured',
        group = vim.api.nvim_create_augroup('rust_dap_setup', { clear = true }),
        once = true,
        callback = setup_rust_dap,
      })
    end,
    keys = {
      -- Run / debug / test
      { '<LocalLeader>r', rustlsp('runnables'), desc = 'Rust: pick a runnable', ft = 'rust' },
      { '<LocalLeader>d', rustlsp('debuggables'), desc = 'Rust: pick a debuggable', ft = 'rust' },
      { '<LocalLeader>t', rustlsp('testables'), desc = 'Rust: pick a testable', ft = 'rust' },
      { '<LocalLeader>l', rustlsp({ 'run', bang = true }), desc = 'Rust: re-run last target', ft = 'rust' },
      { '<LocalLeader>j', rustlsp({ 'debug', bang = true }), desc = 'Rust: re-debug last target', ft = 'rust' },
      { '<LocalLeader>R', with_args('run'), desc = 'Rust: run with args', ft = 'rust' },
      { '<LocalLeader>D', with_args('debug'), desc = 'Rust: debug with args', ft = 'rust' },
      {
        '<LocalLeader>dn',
        create_named_rust_config,
        desc = 'Rust: create named DAP config',
        ft = 'rust',
      },
      {
        '<LocalLeader>dp',
        pick_named_rust_config,
        desc = 'Rust: pick named DAP config',
        ft = 'rust',
      },

      -- Diagnostics / docs / navigation
      { '<LocalLeader>k', rustlsp({ 'hover', 'actions' }), desc = 'Rust: hover actions', ft = 'rust' },
      { '<LocalLeader>e', rustlsp('explainError'), desc = 'Rust: explain next error', ft = 'rust' },
      { '<LocalLeader>x', rustlsp('renderDiagnostic'), desc = 'Rust: render next diagnostic', ft = 'rust' },
      { '<LocalLeader>X', rustlsp('relatedDiagnostics'), desc = 'Rust: related diagnostics', ft = 'rust' },
      { '<LocalLeader>o', rustlsp('openDocs'), desc = 'Rust: open docs.rs', ft = 'rust' },
      { '<LocalLeader>p', rustlsp('parentModule'), desc = 'Rust: parent module', ft = 'rust' },
      { '<LocalLeader>f', rustlsp('flyCheck'), desc = 'Rust: fly check (clippy)', ft = 'rust' },

      -- Refactoring. Visual variants go through the cmdline so :RustLsp
      -- receives the '<,'> range (its dispatcher picks the visual impl).
      { '<LocalLeader>m', rustlsp('expandMacro'), desc = 'Rust: expand macro', ft = 'rust' },
      { '<LocalLeader>J', rustlsp('joinLines'), desc = 'Rust: join lines', ft = 'rust' },
      {
        '<LocalLeader>J',
        ':RustLsp joinLines<CR>',
        mode = 'x',
        silent = true,
        desc = 'Rust: join lines',
        ft = 'rust',
      },
      { '<LocalLeader>s', rustlsp('ssr'), desc = 'Rust: structural replace', ft = 'rust' },
      {
        '<LocalLeader>s',
        ':RustLsp ssr<CR>',
        mode = 'x',
        silent = true,
        desc = 'Rust: structural replace',
        ft = 'rust',
      },

      -- Views (parallels clangd's AST viewer)
      { '<LocalLeader>vh', rustlsp({ 'view', 'hir' }), desc = 'Rust: view HIR', ft = 'rust' },
      { '<LocalLeader>vm', rustlsp({ 'view', 'mir' }), desc = 'Rust: view MIR', ft = 'rust' },
      { '<LocalLeader>vs', rustlsp('syntaxTree'), desc = 'Rust: syntax tree', ft = 'rust' },

      -- Cargo tasks (overseer built-in cargo template)
      { '<LocalLeader>cb', cargo('cargo build'), desc = 'Cargo build', ft = 'rust' },
      { '<LocalLeader>cc', cargo('cargo check'), desc = 'Cargo check', ft = 'rust' },
      { '<LocalLeader>cC', cargo('cargo clean'), desc = 'Cargo clean', ft = 'rust' },
      { '<LocalLeader>cd', cargo('cargo doc --open'), desc = 'Cargo doc (open)', ft = 'rust' },
      { '<LocalLeader>cu', cargo('cargo update'), desc = 'Cargo update', ft = 'rust' },
      { '<LocalLeader>co', rustlsp('openCargo'), desc = 'Rust: open Cargo.toml', ft = 'rust' },
    },
  },
  ---@type LazySpec
  {
    'Saecki/crates.nvim',
    event = { 'BufRead Cargo.toml' },
    --- @module crates
    --- @type crates.UserConfig
    opts = {
      completion = { crates = { enabled = true } },
      lsp = {
        enabled = true,
        actions = true,
        completion = true,
        hover = true,
      },
    },
    config = function(_, opts)
      local crates = require('crates')
      crates.setup(opts)
      -- lazy.nvim re-fires BufRead after loading, so this also catches the
      -- Cargo.toml buffer that triggered the load.
      vim.api.nvim_create_autocmd('BufRead', {
        group = vim.api.nvim_create_augroup('crates_keymaps', { clear = true }),
        pattern = 'Cargo.toml',
        callback = function(ev)
          local function map(mode, lhs, rhs, desc)
            vim.keymap.set(mode, lhs, rhs, { buffer = ev.buf, silent = true, desc = desc })
          end
          map('n', '<LocalLeader>v', crates.show_versions_popup, 'Crates: versions popup')
          map('n', '<LocalLeader>f', crates.show_features_popup, 'Crates: features popup')
          map('n', '<LocalLeader>d', crates.show_dependencies_popup, 'Crates: dependencies popup')
          map('n', '<LocalLeader>u', crates.update_crate, 'Crates: update crate')
          map('x', '<LocalLeader>u', crates.update_crates, 'Crates: update selected')
          map('n', '<LocalLeader>U', crates.upgrade_crate, 'Crates: upgrade crate')
          map('x', '<LocalLeader>U', crates.upgrade_crates, 'Crates: upgrade selected')
          map('n', '<LocalLeader>a', crates.update_all_crates, 'Crates: update all')
          map('n', '<LocalLeader>A', crates.upgrade_all_crates, 'Crates: upgrade all')
          map('n', '<LocalLeader>h', crates.toggle, 'Crates: toggle virtual text')
          map('n', '<LocalLeader>oc', crates.open_crates_io, 'Crates: open crates.io')
          map('n', '<LocalLeader>od', crates.open_documentation, 'Crates: open docs.rs')
          map('n', '<LocalLeader>or', crates.open_repository, 'Crates: open repository')
          map('n', '<LocalLeader>oh', crates.open_homepage, 'Crates: open homepage')
        end,
      })
    end,
  },
}
