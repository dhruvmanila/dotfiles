-- Use `dm.log` for general messages or a named logger for a module's own log.
-- Named loggers default to `WARN` and keep their own level when the root level changes.
--
--   dm.log.warn('Could not open %s', 'main.py')
--   local logger = dm.log.get_logger 'dm.linter'
--   logger.set_level 'DEBUG'
--   logger.debug('Running %s', { 'ruff', 'check', 'main.py' })
local M = {}

---@alias LoggingLevelName 'TRACE'|'DEBUG'|'INFO'|'WARN'|'ERROR'
---@alias LogWriter fun(message: string, ...: any): boolean?

-- :SetLogLevel needs the names and DAP uses the reverse lookup. DAP doesn't accept OFF.
M.levels = {}
for name, level in pairs(vim.log.levels) do
  if level ~= vim.log.levels.OFF then
    M.levels[name] = level
    M.levels[level] = name
  end
end

-- Return `number` rounded to `ndigits` precision after the decimal point.
---@param number number
---@param ndigits integer
---@return number
local function round(number, ndigits)
  local precision = 1 / math.pow(10, ndigits)
  number = number / precision
  return (number > 0 and math.floor(number + 0.5) or math.ceil(number - 0.5)) * precision
end

-- Use tostring for values other than numbers and tables. Iterate by position to preserve nils.
---@vararg any
---@return string[]
local function convert_to_string(...)
  local result = {}
  for i = 1, select('#', ...) do
    local item = select(i, ...)
    if type(item) == 'number' then
      item = tostring(round(item, 2))
    elseif type(item) == 'table' then
      item = vim.inspect(item)
    else
      item = tostring(item)
    end
    result[#result + 1] = item
  end
  return result
end

---@param level LoggingLevelName
---@param message string
local function format_entry(level, message)
  return ('%s [%s] %s'):format(os.date '%F %H:%M:%S', level, message)
end

-- Use echomsg to retain the full first line in the message history.
local function console_output(name, entry, level)
  vim.schedule(function()
    local first_line = entry:match '^[^\n]*'
    local text = ("[%s] %s (refer to '%s.log' for full message)"):format(
      name,
      first_line,
      name:lower()
    )
    vim.cmd.echohl(level == vim.log.levels.ERROR and 'ErrorMsg' or 'WarningMsg')
    vim.cmd.echomsg(vim.fn.string(text))
    vim.cmd.echohl 'NONE'
  end)
end

---Format entries for `vim.lsp.log.set_format_func`. The LSP client passes separate values,
---including protocol tables, and uses its own minimum level.
---@param level LoggingLevelName
---@vararg any
---@return string? # A newline-terminated entry, or nil if the LSP level filters it out.
function M.lsp_log_format_func(level, ...)
  if M.levels[level] < vim.lsp.log.get_level() then
    return nil
  end

  return format_entry(level, table.concat(convert_to_string(...), ' ')) .. '\n'
end

---@param name string
---@return Logger
local function create_logger(name)
  local log = vim.log.new {
    name = name,
    format_func = function(min_level, level, message, ...)
      -- A custom formatter is responsible for filtering entries.
      if level < min_level then
        return nil
      end

      -- A server message can contain literal percent signs.
      if select('#', ...) > 0 then
        message = string.format(message, unpack(convert_to_string(...)))
      end

      local entry = format_entry(M.levels[level], message)
      if level >= vim.log.levels.WARN then
        console_output(name, entry, level)
      end
      return vim.trim(entry) .. '\n'
    end,
  }

  ---@class Logger
  ---@field trace LogWriter
  ---@field debug LogWriter
  ---@field info LogWriter
  ---@field warn LogWriter
  ---@field error LogWriter
  local logger = {
    trace = log.trace,
    debug = log.debug,
    info = log.info,
    warn = log.warn,
    error = log.error,
  }

  ---Check the level before preparing an expensive log message.
  ---@param level vim.log.levels
  ---@return boolean
  function logger.should_log(level)
    return level >= vim.log.get_level(log)
  end

  ---@return vim.log.levels # Numeric minimum level for this logger.
  function logger.get_level()
    return vim.log.get_level(log)
  end

  ---@return LoggingLevelName # Uppercase name of the minimum level.
  function logger.get_level_name()
    return M.levels[logger.get_level()]
  end

  ---@return string # Absolute path, even before the first entry creates the file.
  function logger.get_filename()
    local dir = vim.fn.stdpath 'log'
    ---@cast dir string
    return vim.fs.joinpath(dir, name:lower() .. '.log')
  end

  ---Set this logger's minimum level by name or number, e.g. `'INFO'` or `dm.log.levels.INFO`.
  ---@param level vim.log.levels|LoggingLevelName
  function logger.set_level(level)
    vim.validate('level', level, function(value)
      return M.levels[value] ~= nil, 'Use `dm.log.levels`'
    end)

    vim.log.set_level(log, type(level) == 'string' and M.levels[level] or level)
  end

  return logger
end

---@type table<string, Logger>
local loggers = {}

---Return the cached logger for this name, creating it on first use.
---@param name string # Use a lowercase name without the .log suffix, e.g. `dm.session`.
---@return Logger
function M.get_logger(name)
  if loggers[name] == nil then
    loggers[name] = create_logger(name)
  end
  return loggers[name]
end

local root_logger = M.get_logger 'dm'

M.should_log = root_logger.should_log
M.get_level = root_logger.get_level
M.get_level_name = root_logger.get_level_name
M.set_level = root_logger.set_level

M.trace = root_logger.trace
M.debug = root_logger.debug
M.info = root_logger.info
M.warn = root_logger.warn
M.error = root_logger.error

if vim.env.NVIM_LOG_LEVEL ~= nil then
  M.set_level(vim.env.NVIM_LOG_LEVEL:upper())
end

return M
