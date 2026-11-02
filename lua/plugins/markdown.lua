return {
  -- ── 客户端内渲染：markview ────────────────────────
  -- 纯 Neovim 内渲染（extmark/conceal），不启浏览器；
  -- splitToggle 打开侧边预览窗口（类似 lazygit 的独立面板）。
  -- 插件自带懒加载机制，按上游要求不要在外面再 lazy 加载。
  {
    "OXY2DEV/markview.nvim",
    lazy = false,
    dependencies = {
      "nvim-treesitter/nvim-treesitter",
      "echasnovski/mini.icons",
    },
    keys = {
      { "<leader>mr", "<cmd>Markview toggle<cr>", desc = "Markdown 渲染 开/关" },
      { "<leader>mv", "<cmd>Markview splitToggle<cr>", desc = "Markdown 侧边预览 开/关" },
    },
    config = function()
      require("markview").setup({
        preview = { icon_provider = "mini" },
      })
    end,
  },

  -- ── 浏览器实时预览：live-preview ─────────────────
  -- 纯 Lua 服务端，无 Node/Python 依赖；支持 KaTeX、mermaid、代码高亮、滚动同步。
  {
    "brianhuster/live-preview.nvim",
    cmd = { "LivePreview" },
    keys = {
      { "<leader>mp", "<cmd>LivePreview start<cr>", desc = "浏览器预览 Markdown（实时刷新）" },
      { "<leader>ms", "<cmd>LivePreview close<cr>", desc = "关闭 Markdown 预览服务器" },
      { "<leader>mf", "<cmd>LivePreview pick<cr>", desc = "选择文件预览" },
    },
    config = function()
      require("livepreview.config").set({
        port = 8765,
        dynamic_root = false, -- 相对链接以 nvim 的 cwd 为根，和项目结构一致
        sync_scroll = true, -- 编辑器滚动时同步浏览器滚动
        picker = "telescope",
      })
    end,
  },
}
