-- LSP 空闲释放：关闭最后一个使用该 client 的 buffer 后，宽限一段时间再停止，
-- 回收常驻内存。重新打开对应文件时 vim.lsp.enable 的 FileType 钩子会再次启动。
--
-- release_ms = 0 表示关闭 buffer 后立即停止（每次重开都要重新索引，不推荐）。
local M = {
  release_ms = 5 * 60 * 1000,
  notify = true,
}

local timers = {}

local function attached_elsewhere(client_id)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) then
      for _, c in ipairs(vim.lsp.get_clients({ bufnr = buf })) do
        if c.id == client_id then
          return true
        end
      end
    end
  end
  return false
end

local function cancel(client_id)
  local timer = timers[client_id]
  if not timer then
    return
  end
  timers[client_id] = nil
  timer:stop()
  if not timer:is_closing() then
    timer:close()
  end
end

local function schedule(client)
  if timers[client.id] or client:is_stopped() then
    return
  end

  local timer = vim.uv.new_timer()
  timers[client.id] = timer
  timer:start(M.release_ms, 0, function()
    vim.schedule(function()
      if timers[client.id] == timer then
        timers[client.id] = nil
      end
      if not timer:is_closing() then
        timer:close()
      end

      if client:is_stopped() or attached_elsewhere(client.id) then
        return
      end

      client:stop()
      if M.notify then
        vim.notify(("释放空闲 LSP: %s"):format(client.name), vim.log.levels.INFO)
      end
    end)
  end)
end

local group = vim.api.nvim_create_augroup("LspIdleRelease", { clear = true })

vim.api.nvim_create_autocmd({ "BufDelete", "BufWipeout" }, {
  group = group,
  callback = function()
    for _, client in ipairs(vim.lsp.get_clients()) do
      schedule(client)
    end
  end,
})

vim.api.nvim_create_autocmd("LspAttach", {
  group = group,
  callback = function(args)
    local client_id = args.data and args.data.client_id
    if client_id then
      cancel(client_id)
    end
  end,
})

return M
