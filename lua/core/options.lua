local opt = vim.opt

vim.g.mapleader = " "

-- 行号
opt.relativenumber = true
opt.number = true

-- 缩进

opt.tabstop = 2
opt.shiftwidth = 0
opt.expandtab = true
opt.autoindent = true
opt.autoread = true
-- 防止包裹
opt.wrap = true
opt.linebreak= true
opt.breakindent = true


-- 光标行
opt.cursorline = true

-- 启用鼠标
opt.mouse:append("a")
opt.mousemodel = "extend"

-- 系统剪切板
-- opt.clipboard:append("unnamedplus")
vim.g.clipboard = "osc52"
opt.clipboard = "unnamedplus"

-- 默认新窗口右边和下面
opt.splitright = true
opt.splitbelow = true

-- 搜索不区分大小写
opt.ignorecase = true
opt.smartcase = true

-- 外观
opt.termguicolors = true
opt.signcolumn = "yes"

-- gitsigns / 诊断更新更快（默认 4000ms 太慢）
opt.updatetime = 250

-- omp 等外部进程改文件后自动刷新（配合 autoread）
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold" }, {
  callback = function()
    if vim.bo.buftype == "" then
      vim.cmd("checktime")
    end
  end,
})


-- vim.g.clipboard = {
--   name = "OSC52",
--   copy = {
--     ["+"] = require("vim.ui.clipboard.osc52").copy("+"),
--     ["*"] = require("vim.ui.clipboard.osc52").copy("*"),
--   },
--   paste = {
--     ["+"] = require("vim.ui.clipboard.osc52").paste,  -- ← 不传参
--     ["*"] = require("vim.ui.clipboard.osc52").paste,  -- ← 不传参
--   },
-- }
