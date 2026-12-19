-- Toggle between the current and the previous session, like cmd+tab for apps.
-- Needs a server with focus_history.reverse (API revision 19+).
rex.action{
  name = "last_session",
  title = "Last Session",
  run = function(ctx)
    local r = rex.call("focus_history.reverse", { not_session_id = ctx.session_id })
    if r and r.reversed then
      rex.client.queue("session.select", { session_id = r.session_id, window_id = r.window_id })
    end
  end,
}
rex.bind("alt+tab", "last_session")

-- cmd+shift+o: pick a file or directory path shown in the focused pane and open it with `e`
-- (fresh plus its file tree, ~/.zshrc) in a split to the right. Rex has no hook for clicking
-- a link: cmd+click hands the path to macOS, which opens the file's default app.
local terminal = "com.superlogical.terminal"
rex.action{
  name = "open_path_in_fresh",
  title = "Open Path in fresh",
  run = function(ctx)
    local screen = rex.block.call(terminal, "format", { trim = true, unwrap = true })
    local proc = rex.block.call(terminal, "process", {})
    if not (screen and proc and proc.foreground) then return end
    local cwd, home = proc.foreground.cwd, proc.home
    -- Newest first: walk the words bottom-up and keep each existing path once.
    local words, seen, items = {}, {}, {}
    for w in screen.content:gmatch("[%w._~/%-]+") do words[#words + 1] = w end
    for i = #words, 1, -1 do
      local w = words[i]:gsub("%.+$", "") -- a sentence's full stop
      if w:find("%w") and w:find("[/.]") then
        local path = w:gsub("^~", home)
        if path:sub(1, 1) ~= "/" then path = cwd .. "/" .. path end
        local f = not seen[path] and io.open(path)
        if f then
          f:close()
          seen[path] = true
          items[#items + 1] = { id = path, title = w }
          if #items == 30 then break end
        end
      end
    end
    if #items == 0 then return "no paths on screen" end
    local choice = rex.ui.pick{ title = "Open in fresh", items = items }
    if type(choice) == "table" then choice = (choice.ids or choice)[1] end
    if not choice then return end
    rex.session.new_split{
      anchor_id = ctx.block_id, direction = "horizontal", side = "after", focus = true,
      layout = { block = { flavor = "com.superlogical.terminal.shell", options = {
        shell = "none", cwd = cwd, command = { "zsh", "-ic", 'e "$1"', "e", choice },
      } } },
    }
  end,
}
rex.bind("cmd+shift+o", "open_path_in_fresh")

-- plannotator-tui review actions (palette category "Annotate"). Only one key: ctrl+cmd+o
-- reviews the focused agent's last reply and sends feedback back. File written by
-- `plannotator-tui rex install`. bin is the mise shim, so version upgrades don't break the
-- versioned path baked into that file; rerun install only when the plugin itself changes.
require("plannotator.annotate").setup{
  keys = false,
  bin = os.getenv("HOME") .. "/.local/share/mise/shims/plannotator-tui",
}
rex.bind("ctrl+cmd+o", "annotate_last")

-- rexmd draws its page as images, so Rex's font zoom doesn't reach it, and Rex keeps cmd+= / cmd+- /
-- cmd+0 for itself. In a pane whose foreground program is rexmd these send rexmd the key as it
-- reads it (kitty keyboard protocol, super modifier), so its own zoom works; anywhere else
-- they run Rex's usual action. The key part of the block `rexmd setup` writes (MIT, see
-- github.com/jesusoterogomez/rexmd Sources/RexmdSetup/RexKeyBlock.swift), without setup's other
-- change: making rexmd the Mac's default app for Markdown files.
local function foreground(block)
  local proc = rex.block.call(terminal, "process", block and { block_id = block } or {})
  return proc and proc.foreground
end
-- In md's preview pane (label md-preview, ~/.config/zsh/functions/md) the zoom is also kept in
-- ~/.local/state/md-zoom, as steps from 100 % (rexmd's levels: 4 below, 7 above), for md to replay.
local md_zoom_file = os.getenv("HOME") .. "/.local/state/md-zoom"
local function remember_md_zoom(block, step)
  local d = rex.session.describe_block{ block_id = block }
  if not (d and d.block and d.block.label == "md-preview") then return end
  local f = io.open(md_zoom_file)
  local n = f and tonumber(f:read("*a")) or 0
  if f then f:close() end
  n = step == 0 and 0 or math.max(-4, math.min(7, n + step))
  f = io.open(md_zoom_file, "w")
  if f then f:write(n) f:close() end
end
local function rexmd_key(name, title, key, sequence, fallback, step)
  rex.action{
    name = name,
    title = title,
    run = function(ctx)
      local fg = foreground(ctx.block_id)
      if fg and fg.name == "rexmd" then
        local _, err = rex.block.call(terminal, "write", { block_id = ctx.block_id, data = sequence })
        if err == nil then remember_md_zoom(ctx.block_id, step) return end
      end
      rex.client.queue(fallback)
    end,
  }
  rex.bind(key, name)
end
rexmd_key("rexmd_zoom_in", "Zoom In (rexmd aware)", "cmd+=", "\27[61;9u", "client.font.increase", 1)
rexmd_key("rexmd_zoom_out", "Zoom Out (rexmd aware)", "cmd+-", "\27[45;9u", "client.font.decrease", -1)
rexmd_key("rexmd_zoom_reset", "Actual Size (rexmd aware)", "cmd+0", "\27[48;9u", "client.font.reset", 0)
-- Keys in md's preview pane (label md-preview, ~/.config/zsh/functions/md), which keeps focus so
-- the preview isn't drawn faded. While it shares the tab with the list: up / down move the list, Enter
-- fills the tab with the preview, / focuses the list to type a search, Esc closes md. While it fills
-- the tab, keys go to rexmd (up / down scroll) and Esc shrinks it back. q closes md from either, by
-- sending Esc to the list so md cleans up. In any other rexmd, q quits it like ctrl+c (rexmd ignores q).
-- Returning false lets the key through as usual everywhere else.
-- ponytail: Esc no longer clears a selection in md's preview; q quits even while rexmd's find is open.
local function md_preview(block)  -- md's list pane and whether the preview fills the tab, or nil
  local d = block and rex.session.describe_block{ block_id = block }
  if not (d and d.block and d.block.label == "md-preview") then return nil end
  for _, w in ipairs(rex.session.view{}.windows or {}) do
    if w.window_id == d.block.window_id then
      for _, b in ipairs(w.layers[1].blocks) do
        if b.block_id ~= block then return b.block_id, w.zoomed_block_id == block end
      end
    end
  end
end
local function send(block, data)
  local _, err = rex.block.call(terminal, "write", { block_id = block, data = data })
  return err == nil
end
local function preview_key(key, run)  -- run(ctx, list) while the preview shares the tab
  rex.bind(key, function(ctx)
    local list, zoomed = md_preview(ctx.block_id)
    if not list or zoomed then return false end
    return run(ctx, list) ~= false
  end)
end
preview_key("up", function(_, list) return send(list, "\27[A") end)
preview_key("down", function(_, list) return send(list, "\27[B") end)
preview_key("enter", function(ctx) rex.session.zoom_block{ block_id = ctx.block_id, zoom = true } end)
preview_key("/", function(_, list) rex.session.focus_block{ block_id = list } end)
rex.bind("escape", function(ctx)
  local list, zoomed = md_preview(ctx.block_id)
  if not list then return false end
  if zoomed then rex.session.zoom_block{ block_id = ctx.block_id, zoom = false } return true end
  return send(list, "\27")
end)
rex.bind("q", function(ctx)
  local list = md_preview(ctx.block_id)
  if list then return send(list, "\27") end
  local fg = foreground(ctx.block_id)
  return fg ~= nil and fg.name == "rexmd" and send(ctx.block_id, "\3")
end)

-- cmd+shift+m: open `md` (~/.config/zsh/functions/md) in a new tab titled md, in the pane's folder.
-- The app ignores a request to show a tab it hasn't heard of yet, so md asks it (MD_CLIENT) once running.
rex.action{
  name = "markdown_browser",
  title = "Markdown Browser",
  run = function(ctx)
    local fg = foreground(ctx.block_id)
    rex.session.new_window{
      window_label = "md",
      layout = { block = { flavor = "com.superlogical.terminal.shell", options = {
        shell = "none", cwd = fg and fg.cwd,
        command = { "env", "MD_CLIENT=" .. (ctx.client_id or ""), "zsh", "-ic", "md" },
      } } },
    }
  end,
}
rex.bind("cmd+shift+m", "markdown_browser")
