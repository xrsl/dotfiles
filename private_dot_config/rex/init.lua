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
-- cmd+0 / cmd+f for itself. In a pane whose foreground program is rexmd these send rexmd the key as
-- it reads it (kitty keyboard protocol, super modifier), so its own zoom and find work; anywhere else
-- they run Rex's usual action. The key part of the block `rexmd setup` writes (MIT, see
-- github.com/jesusoterogomez/rexmd Sources/RexmdSetup/RexKeyBlock.swift), without setup's other
-- change: making rexmd the Mac's default app for Markdown files.
local function foreground(block)
  local proc = rex.block.call(terminal, "process", block and { block_id = block } or {})
  return proc and proc.foreground
end
local function rexmd_key(name, title, key, sequence, fallback)
  rex.action{
    name = name,
    title = title,
    run = function(ctx)
      local fg = foreground(ctx.block_id)
      if fg and fg.name == "rexmd" then
        local _, err = rex.block.call(terminal, "write", { block_id = ctx.block_id, data = sequence })
        if err == nil then return end
      end
      rex.client.queue(fallback)
    end,
  }
  rex.bind(key, name)
end
rexmd_key("rexmd_zoom_in", "Zoom In (rexmd aware)", "cmd+=", "\27[61;9u", "client.font.increase")
rexmd_key("rexmd_zoom_out", "Zoom Out (rexmd aware)", "cmd+-", "\27[45;9u", "client.font.decrease")
rexmd_key("rexmd_zoom_reset", "Actual Size (rexmd aware)", "cmd+0", "\27[48;9u", "client.font.reset")
rexmd_key("rexmd_find", "Find (rexmd aware)", "cmd+f", "\27[102;9u", "client.find.open")

-- cmd+shift+m: open `mdb` (~/.config/zsh/functions/mdb) in a new tab titled mdb, in the pane's folder.
rex.action{
  name = "markdown_browser",
  title = "Markdown Browser",
  run = function(ctx)
    local fg = foreground(ctx.block_id)
    local r = rex.session.new_window{
      window_label = "mdb",
      layout = { block = { flavor = "com.superlogical.terminal.shell", options = {
        shell = "none", cwd = fg and fg.cwd, command = { "zsh", "-ic", "mdb" },
      } } },
    }
    -- Rex for Mac keeps its own selected tab: show the new one.
    if r and r.window_id and rex.client and rex.client.queue then
      pcall(rex.client.queue, "session.select", { session_id = ctx.session_id, window_id = r.window_id })
    end
  end,
}
rex.bind("cmd+shift+m", "markdown_browser")
