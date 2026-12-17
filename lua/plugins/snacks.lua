-- snacks.nvim: dashboard, picker, notifier, indent guides, zen, and the small
-- utility modules (bufdelete, rename, lazygit, git) used across the config.
-- Not lazy: dashboard/bigfile/notifier must be active at startup.

-- Skip decorations on invalid or very large buffers.
local function not_large(bufnr)
  if not (vim.api.nvim_buf_is_valid(bufnr) and vim.bo[bufnr].buftype == '') then
    return false
  end
  local ok, stats = pcall(vim.uv.fs_stat, vim.api.nvim_buf_get_name(bufnr))
  return not (ok and stats and stats.size > 1024 * 256)
end

local edit_config = function()
  local init_dir = vim.fn.stdpath('config')
  vim.cmd.cd(init_dir)
  require('snacks.picker').files({ cwd = init_dir })
end

-- The picker prompt force-enters insert mode on every BufEnter
-- (snacks/picker/core/input.lua), so anything that returns focus to it must
-- stopinsert afterwards to keep us in normal mode.
---@param picker snacks.Picker
---@param win "input"|"list"|"preview"
local function focus_normal(picker, win)
  picker:focus(win, { show = true }) -- show = un-hide preview in dropdown/select layouts
  vim.schedule(function()
    if vim.api.nvim_get_mode().mode:find('^i') then
      vim.cmd.stopinsert()
    end
  end)
end

-- input -> list -> preview -> input, always landing in normal mode.
local NEXT_WIN = { input = 'list', list = 'preview', preview = 'input' }
local function cycle_focus(picker)
  focus_normal(picker, NEXT_WIN[picker:current_win()] or 'list')
end

local function add_workspace_folder(p, item)
  p:close()
  if item and item.path then
    vim.lsp.buf.add_workspace_folder(item.path)
    require('snacks.notify').info('Added workspace folder: ' .. item.path, { title = 'LSP Workspace' })
  end
end

-- Show outgoing calls in source order, using each call's `fromRanges` instead
-- of the callee definition returned by Snacks' default call-hierarchy picker.
-- This is lexical/source order, not runtime execution order.
local function lsp_outgoing_call_sites()
  local bufnr = vim.api.nvim_get_current_buf()
  local win = vim.api.nvim_get_current_win()
  local client = vim.lsp.get_clients({ bufnr = bufnr, method = 'callHierarchy/outgoingCalls' })[1]

  if not client then
    vim.notify('No LSP client supports outgoing calls', vim.log.levels.WARN)
    return
  end

  local params = vim.lsp.util.make_position_params(win, client.offset_encoding)
  client.request('textDocument/prepareCallHierarchy', params, function(err, result)
    if err or not result or #result == 0 then
      vim.notify('No call hierarchy found at the cursor', vim.log.levels.INFO)
      return
    end

    local hierarchy_item = result[1]
    client.request('callHierarchy/outgoingCalls', { item = hierarchy_item }, function(call_err, calls)
      if call_err or not calls or #calls == 0 then
        vim.notify('No outgoing calls found', vim.log.levels.INFO)
        return
      end

      local file = vim.uri_to_fname(hierarchy_item.uri)
      local display_file = vim.fn.fnamemodify(file, ':t')
      local items = {}

      for _, call in ipairs(calls) do
        for _, range in ipairs(call.fromRanges or {}) do
          local line = range.start.line + 1
          local column = range.start.character
          local target = call.to
          local detail = target.detail and (' — ' .. target.detail) or ''

          table.insert(items, {
            line = range.start.line,
            column = column,
            name = target.name,
            display_file = display_file,
            display_line = line,
            display_column = column + 1,
            detail = detail,
            text = string.format('%s  %s:%d:%d%s', target.name, display_file, line, column + 1, detail),
            file = file,
            pos = { line, column },
            buf = bufnr,
          })
        end
      end

      table.sort(items, function(a, b)
        if a.line == b.line then
          return a.column < b.column
        end
        return a.line < b.line
      end)

      for index, item in ipairs(items) do
        item.index = index
        item.text = string.format('%02d  %s', index, item.text)
      end

      if #items == 0 then
        vim.notify('No outgoing call sites found', vim.log.levels.INFO)
        return
      end

      require('snacks').picker.pick({
        title = 'Outgoing Calls (source order)',
        items = items,
        format = function(item)
          return {
            { string.format('%02d ', item.index), 'Number' },
            { '→ ', 'Special' },
            { item.name, 'Function' },
            { '  ', 'Normal' },
            { item.display_file, 'Directory' },
            { string.format(':%d:%d', item.display_line, item.display_column), 'LineNr' },
            { item.detail, 'Comment' },
          }
        end,
        preview = 'file',
        focus = 'list',
      })
    end)
  end)
end

local function set_lsp_call_hierarchy_keys()
  local keys = require('snacks.keymap')
  keys.set(
    { 'n' },
    'gao',
    lsp_outgoing_call_sites,
    { desc = 'Outgoing calls (source order)', lsp = { method = 'callHierarchy/outgoingCalls' } }
  )
end

---@type LazySpec
return {
  'folke/snacks.nvim',
  lazy = false,
  priority = 900,
  keys = {
    {
      '<Leader>N',
      function()
        Snacks.win({
          file = vim.api.nvim_get_runtime_file('doc/news.txt', false)[1],
          width = 0.6,
          height = 0.6,
          wo = {
            spell = false,
            wrap = false,
            signcolumn = 'yes',
            statuscolumn = ' ',
            conceallevel = 3,
          },
        })
      end,
      desc = 'Neovim News',
    },
    -- find
    {
      '<Leader>ft',
      function()
        require('snacks.picker').colorschemes({ focus = 'input', layout = 'ivy' })
      end,
      desc = 'Find themes',
    },

    {
      '<Leader>fB',
      function()
        Snacks.picker.grep({ buffers = true })
      end,
      desc = 'Find word in buffers',
    },
    {
      '<Leader>ff',
      function()
        Snacks.picker.files()
      end,
      desc = 'Find files',
    },
    {
      '<Leader>fF',
      function()
        Snacks.picker.files({ hidden = true, ignored = true })
      end,
      desc = 'Find all files',
    },
    {
      '<Leader>fg',
      function()
        Snacks.picker.git_files()
      end,
      desc = 'Find git files',
    },
    {
      '<Leader>fs',
      function()
        Snacks.picker.git_status()
      end,
      desc = 'Find git status',
    },
    {
      '<Leader>fw',
      function()
        Snacks.picker.grep()
      end,
      desc = 'Find words',
    },
    {
      '<Leader>fW',
      function()
        Snacks.picker.grep({ hidden = true, ignored = true })
      end,
      desc = 'Find all words',
    },
    {
      '<Leader>fl',
      function()
        Snacks.picker.lines({ layout = 'dropdown' })
      end,
      desc = 'Find lines',
    },
    {
      '<Leader>fl',
      function()
        require('snacks.picker').grep_word({ buffers = true })
      end,
      mode = 'x',
      desc = 'Find selection in buffer',
    },
    {
      '<Leader>fc',
      function()
        require('snacks.picker').grep_word({
          hidden = true,
          ignored = true,
          show_empty = true,
        })
      end,
      mode = { 'n', 'x' },
      desc = 'Find word under cursor',
    },
    {
      '<Leader>fo',
      function()
        Snacks.picker.recent()
      end,
      desc = 'Find recent files',
    },
    {
      '<Leader>fh',
      function()
        Snacks.picker.help()
      end,
      desc = 'Find help',
    },
    {
      '<Leader>fk',
      function()
        Snacks.picker.keymaps()
      end,
      desc = 'Find keymaps',
    },
    {
      '<Leader>fm',
      function()
        Snacks.picker.man()
      end,
      desc = 'Find man pages',
    },
    {
      '<Leader>fr',
      function()
        Snacks.picker.registers()
      end,
      desc = 'Find registers',
    },
    {
      '<Leader>fC',
      function()
        Snacks.picker.commands()
      end,
      desc = 'Find commands',
    },
    {
      '<Leader>fn',
      function()
        Snacks.picker.notifications()
      end,
      desc = 'Find notifications',
    },
    {
      '<Leader>f<CR>',
      function()
        Snacks.picker.resume()
      end,
      desc = 'Resume last picker',
    },
    {
      '<Leader>fp',
      function()
        Snacks.picker.lazy()
      end,
      desc = 'Lazy plugins',
    },
    -- lists
    {
      '<Leader>x',
      function()
        Snacks.picker.qflist({ focus = 'list' })
      end,
      desc = 'Quickfix/Lists',
    },
    {
      '<C-q>',
      function()
        Snacks.picker.qflist({ focus = 'list' })
      end,
      desc = 'Quickfix/Lists',
    },
    -- LSP pickers / hierarchy
    {
      'gai',
      function()
        Snacks.picker.lsp_incoming_calls()
      end,
      desc = 'Incoming calls',
    },
    {
      'gaI',
      function()
        vim.lsp.buf.typehierarchy('subtypes')
      end,
      desc = 'Subtypes',
    },
    {
      'gaO',
      function()
        vim.lsp.buf.typehierarchy('supertypes')
      end,
      desc = 'Supertypes',
    },
    {
      'gw',
      function()
        Snacks.picker.projects({ confirm = add_workspace_folder })
      end,
      desc = 'Add workspace folder',
    },
    {
      'gR',
      function()
        Snacks.picker.lsp_references()
      end,
      desc = 'LSP references',
    },

    {
      '<Leader>lR',
      function()
        Snacks.picker.lsp_references()
      end,
      desc = 'LSP references',
    },
    {
      '<Leader>lW',
      function()
        Snacks.picker.projects({ confirm = add_workspace_folder })
      end,
      desc = 'Add workspace folder',
    },
    {
      '<Leader>lc',
      function()
        Snacks.picker.lsp_config()
      end,
      desc = 'LSP config',
    },
    {
      '<Leader>lg',
      function()
        Snacks.picker.lsp_workspace_symbols()
      end,
      desc = 'Search workspace symbols',
    },
    {
      '<Leader>ld',
      function()
        Snacks.picker.diagnostics_buffer()
      end,
      desc = 'Search diagnostics',
    },
    {
      '<Leader>lD',
      function()
        Snacks.picker.diagnostics()
      end,
      desc = 'Search diagnostics',
    },
    {
      '<Leader>ls',
      function()
        Snacks.picker.lsp_symbols({ filter = { default = true, lua = true } })
      end,
      desc = 'Get Symbols',
    },
    {
      '<Leader>lt',
      function()
        Snacks.picker.treesitter({ focus = 'list', layout = 'right', filter = { lua = true } })
      end,
      desc = 'Treesitter Symbols',
    },
    -- Github Keybindings
    {
      '<Leader>ghi',
      function()
        Snacks.gh.issue({ state = 'open' })
      end,
      desc = 'Open Issues',
    },
    {
      '<Leader>ghI',
      function()
        Snacks.gh.issue({ state = 'all' })
      end,
      desc = 'All Issues',
    },
    {
      '<Leader>ghp',
      function()
        Snacks.gh.pr({ state = 'open' })
      end,
      desc = 'Pull Requests (Open)',
    },
    {
      '<Leader>ghP',
      function()
        Snacks.gh.pr({ state = 'all' })
      end,
      desc = 'Pull Requests (All)',
    },

    -- buffers
    {
      '<Leader>c',
      function()
        Snacks.bufdelete()
      end,
      desc = 'Close buffer',
    },
    {
      '<Leader>C',
      function()
        Snacks.bufdelete({ force = true })
      end,
      desc = 'Force close buffer',
    },
    {
      '<Leader>bC',
      function()
        Snacks.bufdelete.all()
      end,
      desc = 'Close all buffers',
    },
    -- misc
    {
      '<Leader>R',
      function()
        Snacks.rename.rename_file()
      end,
      desc = 'Rename file',
    },
    {
      '<Leader>h',
      function()
        Snacks.dashboard.open()
      end,
      desc = 'Dashboard',
    },
    {
      '<Leader>uD',
      function()
        Snacks.notifier.hide()
      end,
      desc = 'Dismiss notifications',
    },
    {
      '<Leader>u|',
      function()
        Snacks.toggle.indent():toggle()
      end,
      desc = 'Toggle indent guides',
    },
    {
      '<Leader>uh',
      function()
        Snacks.toggle.inlay_hints():toggle()
      end,
      desc = 'Toggle indent guides',
    },
    {
      '<Leader>gg',
      function()
        Snacks.lazygit.open()
      end,
      desc = 'Lazygit',
    },
    {
      '<Leader>gH',
      function()
        Snacks.lazygit.log_file()
      end,
      desc = 'Log (file)',
    },
    {
      '<Leader>uz',
      function()
        Snacks.zen.zen()
      end,
      desc = 'Zen mode (centered)',
    },
    {
      '<Leader>uN',
      function()
        Snacks.notifier.hide()
      end,
      desc = 'Dismiss All Notifications',
    },
  },
  ---@module "snacks"
  ---@type snacks.Config
  opts = {
    ---@type snacks.bigfile.Config
    bigfile = { enabled = false },
    quickfile = { enabled = true },
    ---@type snacks.input.Config
    input = { enabled = true },
    ---@type snacks.image.Config
    image = { enabled = true, doc = { enabled = false } },
    styles = {
      input = {
        b = {
          completion = true,
        },
      },
    },
    picker = {
      sources = {
        help = {
          confirm = {
            action = 'help',
            cmd = 'tab',
          },
        },
        notifications = {
          win = {
            list = {
              keys = {
                ['y'] = { 'yank_notification', mode = 'n' },
                ['<C-y>'] = { 'yank_notification', mode = 'i' },
              },
            },
            input = {
              keys = {
                ['y'] = { 'yank_notification', mode = 'n' },
                ['<C-y>'] = { 'yank_notification', mode = 'i' },
              },
            },
          },
        },
        lsp_references = {
          focus = 'list',
          formatters = {
            file = {
              filename_only = true,
            },
          },
        },
        lsp_incoming_calls = {
          focus = 'list',
        },
        diagnostics = {
          focus = 'list',
        },
        diagnostics_buffer = {
          focus = 'list',
        },
      },
      enabled = true,
      ui_select = true,
      actions = {
        cycle_focus = cycle_focus,
        yank_notification = function(_, item)
          local notification = item and item.item
          if not notification or not notification.msg then
            vim.notify('No notification selected', vim.log.levels.WARN)
            return
          end
          vim.fn.setreg('+', notification.msg)
          vim.notify('Notification copied to clipboard')
        end,
        focus_preview_normal = function(p)
          focus_normal(p, 'preview')
        end,
        focus_list_normal = function(p)
          focus_normal(p, 'list')
        end,
      },
      win = {
        input = {
          keys = {
            ['<C-c>'] = false,
            -- normal mode only: <c-w> is already delete-word in insert mode
            ['<c-w>w'] = 'cycle_focus',
            ['<c-w>p'] = 'focus_preview_normal',
          },
        },
        list = {
          keys = {
            ['<c-w>w'] = 'cycle_focus',
            ['<c-w>p'] = 'focus_preview_normal',
          },
        },
        preview = {
          keys = {
            ['<c-w>w'] = 'cycle_focus',
            ['<c-w>p'] = 'focus_list_normal',
          },
        },
      },
    },
    notifier = {
      enabled = true,
      icons = { debug = '', error = '', info = '', trace = '', warn = '' },
    },
    dashboard = {
      enabled = true,
      preset = {
        keys = {
          { icon = '', key = 'n', desc = 'New File', action = '<Leader>n' },
          {
            icon = '󰱼',
            key = 'f',
            desc = 'Find File',
            -- smart = buffers + recent files (instant) plus fd results streamed
            -- in; avoids waiting on a cold full-directory scan (slow on Windows).
            action = function()
              Snacks.picker.smart({ layout = 'dropdown', filter = { cwd = true } })
            end,
          },
          { icon = '󱎸', key = 'w', desc = 'Find Word', action = '<Leader>fw' },
          { icon = '󰱼', key = 'e', desc = 'Open Explorer', action = '<Leader>e' },
          {
            icon = '',
            key = 'g',
            desc = 'Git Status',
            action = '<Cmd>Neotree focus git_status<CR>',
          },
          {
            icon = '',
            key = 's',
            desc = 'Load Session',
            action = function()
              require('resession').load()
            end,
          },
          { icon = '', key = 'c', desc = 'Config', action = edit_config },
          {
            icon = '',
            key = 't',
            desc = 'Themes',
            action = function()
              Snacks.picker.colorschemes()
            end,
          },
          { icon = '󰙨', key = 'l', desc = 'Leetcode', action = '<Cmd>Leet<CR>' },
          { icon = '', key = 'q', desc = 'Quit', action = '<Cmd>qa<CR>' },
        },
        -- Lines are padded to equal width so per-line centering keeps them aligned.
        header = table.concat({
          '                                                                   ',
          '      ████ ██████           █████      ██                    ',
          '     ███████████             █████                            ',
          '     █████████ ███████████████████ ███   ███████████  ',
          '    █████████  ███    █████████████ █████ ██████████████  ',
          '   █████████ ██████████ █████████ █████ █████ ████ █████  ',
          ' ███████████ ███    ███ █████████ █████ █████ ████ █████ ',
          '██████  █████████████████████ ████ █████ █████ ████ ██████',
        }, '\n'),
      },
      sections = {
        { section = 'header', padding = 1 },
        { icon = ' ', title = 'Recent Files', section = 'recent_files', cwd = true, indent = 2, padding = 1 },
        { icon = ' ', title = 'Projects', section = 'projects', indent = 2, padding = 1 },
        { icon = ' ', section = 'keys', title = 'Keymaps', indent = 2, padding = 1 },
        -- The built-in startup section works again under lazy.nvim.
        { section = 'startup' },
      },
    },
    indent = {
      enabled = true,
      indent = { char = '▏' },
      scope = { char = '▏' },
      filter = not_large,
    },
    scope = { enabled = true, filter = not_large },
    -- LSP document-highlight: Python servers return kind=Write for the whole
    -- def/class node, so the cursor paints a background over the entire block.
    words = { enabled = false },
    ---@type snacks.zen.Config
    zen = {
      toggles = {
        dim = true,
        git_signs = false,
        mini_diff_signs = false,
        diagnostics = true, -- optional
        inlay_hints = true, -- optional
      },
      center = true,
      show = { statusline = true, tabline = true },
      -- Override the "zen" style's backdrop: it defaults to a semi-transparent
      -- blend (see snacks/zen.lua) that lets the original buffer show through.
      -- blend=99 (not 100: snacks special-cases 100 as "no backdrop at all")
      -- resolves to ~99% Normal bg / 1% black, i.e. matches the colorscheme.
      win = { style = 'zen', width = 120, backdrop = { transparent = false, blend = 99 } },
    },
    gh = {},
  },
  config = function(_, opts)
    local snacks = require('snacks')
    snacks.setup(opts)
    set_lsp_call_hierarchy_keys()
    snacks.toggle.dim():map('<Leader>uD')
    snacks.toggle.animate():map('<Leader>uA')
    snacks.toggle.diagnostics():map('<Leader>ud')
    local background_toggle = snacks.toggle.new({
      name = 'Toggle background',
      get = function()
        return vim.o.background == 'dark'
      end,
      set = function(state)
        vim.o.background = vim.o.background == 'dark' and 'light' or 'dark'
      end,
      wk_desc = 'Toggle background',
    })
    background_toggle:map('<Leader>ub')

    snacks.toggle
      .new({
        name = 'Sign Column',
        get = function()
          return vim.wo.signcolumn == 'yes'
        end,
        set = function(_)
          vim.wo.signcolumn = vim.wo.signcolumn == 'no' and 'yes' or 'no'
        end,
      })
      :map('<leader>ug')

    local function backdrop_hl()
      vim.api.nvim_set_hl(0, 'SnacksBackdrop', { bg = Snacks.util.color('Normal', 'bg') })
    end
    backdrop_hl()
    vim.api.nvim_create_autocmd('ColorScheme', {
      group = vim.api.nvim_create_augroup('snacks_backdrop_hl', { clear = true }),
      callback = backdrop_hl,
    })

    -- The dashboard hides the tabline/statusline, but bufferline and lualine
    -- load on VeryLazy (after the dashboard opened) and turn them back on.
    -- Re-hide once VeryLazy plugins are done; snacks restores them on close.
    vim.api.nvim_create_autocmd('User', {
      pattern = 'VeryLazy',
      once = true,
      callback = function()
        if vim.bo.filetype == 'snacks_dashboard' then
          vim.o.showtabline = 0
          vim.o.laststatus = 0
        end
      end,
    })
  end,
}
