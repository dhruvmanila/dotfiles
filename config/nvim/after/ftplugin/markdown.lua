vim.opt_local.wrap = true

--- Highlight fenced and indented code blocks in markdown using extmarks.
---
--- Uses treesitter to find code blocks and applies the 'ColorColumn' highlight group as a
--- background highlight spanning the full width of each block.
local function highlight_code_blocks()
  local ns = vim.api.nvim_create_namespace 'md_code_hl'
  vim.api.nvim_buf_clear_namespace(0, ns, 0, -1)
  local tree = vim.treesitter.get_parser(0, 'markdown'):parse()[1]
  local query = vim.treesitter.query.parse(
    'markdown',
    [[
((fenced_code_block) @_)
((indented_code_block) @indented)
    ]]
  )
  local root = tree:root()
  local start_row, _, end_row, _ = root:range()
  for id, node in query:iter_captures(root, 0, start_row, end_row) do
    if not node:has_error() then
      local first, _, last, end_col = node:range()
      if end_col > 0 then
        last = last + 1
      end
      if query.captures[id] == 'indented' then
        -- A single-line block may have no children. Exclude trailing blank lines.
        while last > first + 1 do
          local line = vim.api.nvim_buf_get_lines(0, last - 1, last, false)[1]
          if line and line:find '%S' then
            break
          end
          last = last - 1
        end
      end
      vim.api.nvim_buf_set_extmark(0, ns, first, 0, {
        end_row = last,
        hl_eol = true,
        hl_group = 'ColorColumn',
      })
    end
  end
end

-- Avoid highlighting markdown blocks for hover windows. Neovim adds this variable to the floating
-- window it creates for hover.
if vim.w[vim.lsp.protocol.Methods.textDocument_hover] == nil then
  vim.api.nvim_create_autocmd({ 'TextChanged', 'TextChangedI' }, {
    buf = 0,
    callback = highlight_code_blocks,
  })

  highlight_code_blocks()
end
