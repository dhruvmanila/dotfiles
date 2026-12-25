# Neovim Configuration

This is my personal Neovim configuration. It is not recommended to use this
configuration as is. Instead, you can use it as a reference to build your own
configuration.

## Troubleshooting

### Find a log

The [logging module](lua/dm/log.lua) uses Neovim's `vim.log`. Run `:log` to
browse `vim.fn.stdpath('log')` or open an existing log by name, omitting the
`.log` suffix.

| Command | What it opens |
| --- | --- |
| `:log dm` | Messages from the root logger in `dm.log` |
| `:log dm.linter` | Linter commands and errors in `dm.linter.log` |
| `:LspLog` | Neovim's LSP protocol log in `lsp.log` |
| `:LspLog pyright` | Messages from Pyright in `lsp.pyright.log` |

Both forms of `:LspLog` open a new tab. Press `q` to return to the previous
tab. The built-in equivalents are `:log lsp` and `:log lsp.pyright`.

If a log is missing, reproduce the problem after setting its level. A logger
opens its file on the first message that meets the minimum level. Warnings
and errors from `dm.log` also show their first line in `:messages`.

### Set the log level

The root logger defaults to `WARN`. The supported levels, from most to least
verbose, are `TRACE`, `DEBUG`, `INFO`, `WARN` and `ERROR`.

| Scope | At startup | During a session |
| --- | --- | --- |
| Root logger | `NVIM_LOG_LEVEL=DEBUG nvim` | `:SetLogLevel DEBUG` |
| LSP client | `NVIM_LSP_LOG_LEVEL=DEBUG nvim` | `:LspSetLogLevel DEBUG` |

At startup the LSP client uses `NVIM_LSP_LOG_LEVEL` if set, otherwise it
copies the root level. The two commands change their levels independently.
The [LSP handler](plugin/lsp/handlers.lua) routes `window/logMessage` events
to `lsp.<client_name>.log` using the current LSP level. Ruff and ty also
write directly to their respective files using their own server settings.

Other named loggers start at `WARN` and keep their own levels. To see the
commands run by the linter, run the following in Neovim, trigger the linter
and open `:log dm.linter`.

```vim
:lua dm.log.get_logger('dm.linter').set_level('INFO')
```

For autocommand tracing, start with `NVIM_LOG_AUTOCMDS=1 nvim` or run
`:ToggleAutocmdsLogging`. Read the events with `:log dm.autocmds` and run
`:ToggleAutocmdsLogging` again to stop tracing.
