-- OMP（oh-my-pi）完整 TUI
-- <leader>ao：打开/聚焦/关闭（半屏宽）
-- <leader>af：只聚焦 OMP 输入框
-- 上下文桥（omp.nvim）已禁用：不自动注入当前文件，需要时直接把文件/内容给 omp

local function omp_term()
  local Terminal = require("toggleterm.terminal").Terminal
  if not _G.__omp_term then
    _G.__omp_term = Terminal:new({
      cmd = "omp",
      direction = "vertical",
      close_on_exit = false,
    })
  end
  return _G.__omp_term
end

local function omp_width()
  return math.max(60, math.floor(vim.o.columns * 0.5))
end

local function omp_focus()
  local t = omp_term()
  if t:is_open() then
    t:focus()
  else
    t:open(omp_width())
  end
  vim.cmd("startinsert")
end

return {
  {
    "akinsho/toggleterm.nvim",
    version = "*",
    keys = {
      {
        "<leader>ao",
        function()
          local t = omp_term()
          if t:is_open() and t:is_focused() then
            t:close()
            return
          end
          omp_focus()
        end,
        desc = "OMP 完整 TUI（打开/聚焦/关闭）",
      },
      {
        "<leader>af",
        function()
          omp_focus()
        end,
        desc = "聚焦 OMP 输入框",
      },
    },
    opts = {
      shade_terminals = false,
      start_in_insert = true,
    },
  },
}
