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
