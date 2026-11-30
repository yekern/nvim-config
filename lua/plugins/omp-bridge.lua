-- Neovim → Zellij 中已运行的 OMP TUI 上下文桥
-- 首次使用：:OmpSelectPane 选择目标 Pane（也可以在这里填 target_pane.id）
-- 试用期默认 append：只把内容放进 OMP 输入框，不自动按 Enter。
-- 本地开发时可临时改回 dir = "/Users/maple/Code/nvim-plugin"
return {
  "yekern/nvim-omp-bridge",
  lazy = false,
  config = function()
    require("omp-bridge").setup({
      transport = "zellij",
      target_pane = {
        id = nil,
        title = nil,
      },
      -- 自动发现/无参选择器只看当前激活 Zellij Tab；跨 Tab 用 :OmpSelectPane all
      pane_scope = "tab",
      focus_after_send = true,
      send_mode = "append",
      notifications = {
        enabled = true,
        level = "info",
      },
    })
  end,
}
