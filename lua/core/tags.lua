-- 基于 universal-ctags 的标签跳转：无常驻进程，按需生成/刷新。
--
-- 设计约束：
--   1. 代码可能被外部进程（OMP / AI 助手）改写，编辑器收不到 BufWritePost，
--      所以每次查标签前用 `find -newer` 检查是否过期，过期就同步重建。
--   2. 标签文件放在 Neovim cache 目录，不往项目里写 `tags` 文件。
--   3. macOS 自带 /usr/bin/ctags 是 BSD ctags，不支持 --languages 等参数，
--      必须显式选 universal-ctags（Homebrew 安装在 /opt/homebrew/bin/ctags）。

local M = {}

local uv = vim.uv or vim.loop

local CACHE_DIR = vim.fs.joinpath(vim.fn.stdpath("cache"), "tags")

local SPECS = {
  php = {
    key = "php",
    label = "PHP",
    languages = "PHP",
    kinds = { "--PHP-kinds=-a" }, -- 排除 use 别名，减少同名干扰
    exts = { "*.php" },
    excludes = {
      ".git",
      "node_modules",
      "vendor",
      "storage",
      "public",
      "dist",
      "build",
      "assets",
      "coverage",
      "bootstrap/cache",
    },
  },
  go = {
    key = "go",
    label = "Go",
    languages = "Go",
    kinds = { "--Go-kinds=-p-P" }, -- 排除 package/import 名
    exts = { "*.go" },
    excludes = { ".git", "node_modules", "vendor", "public", "dist", "assets", "coverage" },
  },
  lua = {
    key = "lua",
    label = "Lua",
    languages = "Lua",
    exts = { "*.lua" },
    excludes = { ".git", "node_modules", "vendor", "dist", "build", "coverage" },
  },
  ts = {
    key = "ts",
    label = "JS/TS",
    languages = "JavaScript,TypeScript",
    exts = { "*.js", "*.jsx", "*.mjs", "*.cjs", "*.ts", "*.tsx" },
    excludes = { ".git", "node_modules", "vendor", "public", "dist", "build", "assets", "static", "coverage" },
  },
}

local FT_SPEC = {
  php = SPECS.php,
  blade = SPECS.php,
  go = SPECS.go,
  lua = SPECS.lua,
  javascript = SPECS.ts,
  javascriptreact = SPECS.ts,
  mjs = SPECS.ts,
  typescript = SPECS.ts,
  typescriptreact = SPECS.ts,
  vue = SPECS.ts,
}

local ctags_bin
local warned_ctags = false

local function find_ctags()
  if ctags_bin ~= nil then
    return ctags_bin or nil
  end
  local candidates = { "/opt/homebrew/bin/ctags", "/usr/local/bin/ctags" }
  local on_path = vim.fn.exepath("ctags")
  if on_path ~= "" then
    table.insert(candidates, on_path)
  end
  for _, bin in ipairs(candidates) do
    if vim.fn.executable(bin) == 1 then
      local res = vim.system({ bin, "--version" }, { text = true }):wait()
      if res.code == 0 and res.stdout and res.stdout:find("Universal Ctags", 1, true) then
        ctags_bin = bin
        return bin
      end
    end
  end
  ctags_bin = false
  return nil
end

local function require_ctags()
  local bin = find_ctags()
  if not bin and not warned_ctags then
    warned_ctags = true
    vim.notify(
      "未找到 universal-ctags（需要 Homebrew 安装的 ctags，不是系统自带的 BSD ctags）",
      vim.log.levels.ERROR
    )
  end
  return bin
end

local function find_root(bufnr)
  local name = vim.api.nvim_buf_get_name(bufnr)
  if name == "" or name:match("^%w+://") then
    return nil
  end
  local dir = vim.fs.dirname(name)
  local git = vim.fs.find(".git", { upward = true, path = dir, limit = 1 })[1]
  if git then
    return vim.fs.dirname(git)
  end
  return vim.fs.root(bufnr, { "go.mod", "composer.json", "package.json" })
end

local function context(bufnr)
  bufnr = bufnr or 0
  local spec = FT_SPEC[vim.bo[bufnr].filetype]
  if not spec then
    return nil
  end
  local root = find_root(bufnr)
  if not root then
    return nil
  end
  root = vim.fs.normalize(root)
  local hash = vim.fn.sha256(root):sub(1, 16)
  local tagsfile = vim.fs.joinpath(CACHE_DIR, ("%s-%s.tags"):format(hash, spec.key))
  return { root = root, spec = spec, tagsfile = tagsfile }
end

local function exclude_for_find(pat)
  if pat:find("/", 1, true) then
    return { "-path", "*/" .. pat }
  end
  return { "-name", pat }
end

local function exclude_for_ctags(pat)
  if pat:find("/", 1, true) then
    return "*/" .. pat .. "/*"
  end
  return pat
end

local function is_fresh(ctx)
  if uv.fs_stat(ctx.tagsfile) == nil then
    return false
  end
  local cmd = { "find", ctx.root, "(" }
  for i, pat in ipairs(ctx.spec.excludes) do
    if i > 1 then
      table.insert(cmd, "-o")
    end
    vim.list_extend(cmd, exclude_for_find(pat))
  end
  vim.list_extend(cmd, { ")", "-prune", "-o", "-type", "f", "(" })
  for i, ext in ipairs(ctx.spec.exts) do
    if i > 1 then
      table.insert(cmd, "-o")
    end
    vim.list_extend(cmd, { "-name", ext })
  end
  vim.list_extend(cmd, { ")", "-newer", ctx.tagsfile, "-print", "-quit" })

  local res = vim.system(cmd, { text = true }):wait()
  if res.code ~= 0 then
    return false
  end
  return (res.stdout or "") == ""
end

local function build(ctx)
  local bin = require_ctags()
  if not bin then
    return false
  end
  vim.fn.mkdir(CACHE_DIR, "p")
  local tmp = ("%s.tmp.%d"):format(ctx.tagsfile, uv.os_getpid())
  local cmd = { bin, "-f", tmp, "--languages=" .. ctx.spec.languages, "--quiet=yes" }
  for _, pat in ipairs(ctx.spec.excludes) do
    table.insert(cmd, "--exclude=" .. exclude_for_ctags(pat))
  end
  for _, kind in ipairs(ctx.spec.kinds or {}) do
    table.insert(cmd, kind)
  end
  table.insert(cmd, "-R")
  table.insert(cmd, ctx.root)

  local t0 = uv.hrtime()
  local res = vim.system(cmd, { text = true }):wait()
  if res.code ~= 0 then
    pcall(uv.fs_unlink, tmp)
    local err = (res.stderr or ""):gsub("%s+$", "")
    vim.notify(("ctags 生成失败（%s）: %s"):format(ctx.spec.label, err), vim.log.levels.ERROR)
    return false
  end
  local ok, err = uv.fs_rename(tmp, ctx.tagsfile)
  if not ok then
    pcall(uv.fs_unlink, tmp)
    vim.notify(("ctags 标签写入失败: %s"):format(tostring(err)), vim.log.levels.ERROR)
    return false
  end
  local ms = (uv.hrtime() - t0) / 1e6
  vim.notify(
    ("ctags 已更新 %s 标签（%s，%.0f ms）"):format(
      ctx.spec.label,
      vim.fn.fnamemodify(ctx.root, ":t"),
      ms
    ),
    vim.log.levels.INFO
  )
  return true
end

local function ensure(ctx)
  vim.opt_local.tags = ctx.tagsfile
  if not is_fresh(ctx) then
    build(ctx)
  end
end

-- 'tagfunc' 入口：:tag / :tjump / <C-]> / g] 都会走这里。
function M.tagfunc(pattern, flags, info)
  local ctx = context(0)
  if not ctx then
    return vim.NIL
  end
  ensure(ctx)

  local expr = pattern
  if not (flags or ""):find("r", 1, true) then
    expr = "^" .. vim.fn.escape(pattern, "\\^$.*[]~") .. "$"
  end
  local filename = info and info.buf_ffname or nil
  local function lookup()
    if filename and filename ~= "" then
      return vim.fn.taglist(expr, filename)
    end
    return vim.fn.taglist(expr)
  end
  local tags = lookup()

  -- 目标文件被删掉时 tags 仍指向旧路径：重建一次再查（处理外部删除）
  for _, tag in ipairs(tags) do
    if not uv.fs_stat(tag.filename) then
      build(ctx)
      tags = lookup()
      break
    end
  end

  return tags
end

function M.ensure_current()
  local ctx = context(0)
  if not ctx then
    vim.notify("ctags: 当前文件类型或项目未配置标签", vim.log.levels.WARN)
    return false
  end
  ensure(ctx)
  return true
end

function M.jump_definition()
  if #vim.lsp.get_clients({ bufnr = 0 }) > 0 then
    vim.lsp.buf.definition()
    return
  end
  local word = vim.fn.expand("<cword>")
  if word == "" then
    vim.notify("光标下没有可跳转的符号", vim.log.levels.WARN)
    return
  end
  if not context(0) then
    vim.notify("ctags: 当前文件类型或项目未配置标签", vim.log.levels.WARN)
    return
  end
  -- 和 <C-]> 一样直接跳到优先级最高的匹配；想看同名候选列表用 g]
  local ok = pcall(vim.cmd, "tag " .. vim.fn.fnameescape(word))
  if not ok then
    vim.notify(("ctags: 没找到 %s 的定义"):format(word), vim.log.levels.WARN)
  end
end

-- 每个 buffer 绑定到所属项目的标签文件；真正需要时才生成。
local group = vim.api.nvim_create_augroup("CtagsTags", { clear = true })
vim.api.nvim_create_autocmd("BufEnter", {
  group = group,
  callback = function(args)
    local ctx = context(args.buf)
    if ctx then
      vim.opt_local.tags = ctx.tagsfile
    end
  end,
})

_G.__nvim_ctags_tagfunc = M.tagfunc
vim.o.tagfunc = "v:lua.__nvim_ctags_tagfunc"

return M
