-- Client side extensions for `pyright` language server.
local M = {}

local utils = require 'dm.utils'

-- Available debug info kinds.
local DEBUG_INFO_KINDS = {
  'tokens',
  'nodes',
  'types',
  'cachedtypes',
  'codeflowgraph',
}

-- See: https://github.com/microsoft/pyright/blob/556608dffddd8026f109aa1739b3c4dcaf2757f6/packages/pyright-internal/src/commands/dumpFileDebugInfoCommand.ts
---@param kind string
local function dump_file_debug_info(kind)
  local client = utils.get_client 'pyright'
  local params = {
    command = 'pyright.dumpFileDebugInfo',
    arguments = { vim.uri.from_buf(0), kind },
  }

  -- Pyright sends the dump via window/logMessage at INFO level.
  local previous = vim.lsp.log.get_level()
  vim.lsp.log.set_level(math.min(previous, vim.log.levels.INFO))

  -- Pyright does not advertise this command, so Client:exec_cmd skips it.
  local sent = client:request('workspace/executeCommand', params, function(err)
    vim.lsp.log.set_level(previous)
    if err then
      dm.notify('Pyright', err.message, vim.log.levels.ERROR)
      return
    end

    -- Let the scheduled log writes finish before opening the file.
    vim.schedule(function()
      ---@diagnostic disable-next-line: param-type-mismatch
      vim.cmd.tabedit(vim.fs.joinpath(vim.fn.stdpath 'log', 'lsp.pyright.log'))
      vim.keymap.set('n', 'q', '<Cmd>quit<CR>', { buf = 0 })
    end)
  end, 0)
  if not sent then
    vim.lsp.log.set_level(previous)
    dm.notify('Pyright', 'Could not request debug information', vim.log.levels.ERROR)
  end
end

-- Setup the buffer local commands for the `pyright` extension features.
---@param _ vim.lsp.Client
---@param bufnr number
function M.on_attach(_, bufnr)
  vim.api.nvim_buf_create_user_command(bufnr, 'PyrightDumpFileDebugInfo', function(data)
    dump_file_debug_info(data.fargs[1])
  end, {
    nargs = 1,
    complete = function(arglead)
      return vim
        .iter(DEBUG_INFO_KINDS)
        :filter(function(kind)
          return kind:match(arglead)
        end)
        :totable()
    end,
    desc = 'Pyright: Dump debug info for the current buffer',
  })
end

return M
