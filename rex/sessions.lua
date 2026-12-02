local function run_toggle_recent_session(ctx)
  if not ctx.session_id then return end

  -- Start from the latest focus each time. Reversing also records the new focus.
  local target = assert(rex.call("focus_history.reverse", {
    not_session_id = ctx.session_id,
  }))
  if not target.reversed then return end

  rex.client.queue("session.select", {
    session_id = target.session_id,
    window_id = target.window_id,
  })
end

rex.action {
  name = "toggle_recent_session",
  title = "Toggle Recent Session",
  description = "Switch to the last session you used. Run again to return.",
  args = {},
  run = run_toggle_recent_session,
}

-- Return a tab that holds only the pane. A pane alone in its tab keeps that
-- tab, with its label. Otherwise, Rex can only move a pane beside another
-- pane, so open a tab with a placeholder, move the pane, then close it.
local function pane_own_tab(ctx)
  local blocks = assert(rex.session.list_blocks {}).blocks or {}
  local window_id, count = nil, 0
  for _, block in ipairs(blocks) do
    if block.block_id == ctx.block_id then window_id = block.window_id end
  end
  for _, block in ipairs(blocks) do
    if block.window_id == window_id then count = count + 1 end
  end
  if window_id and count == 1 then return window_id end

  local tab = assert(rex.session.new_window {
    focus = false,
    layout = rex.layout.block {
      flavor = "com.superlogical.terminal.shell",
      options = { shell = "none", command = { "/bin/sleep", "30" } },
    },
  })
  local placeholder = tab.block_ids[1]
  local moved, err = rex.session.move_block {
    block_id = ctx.block_id,
    anchor_block_id = placeholder,
  }
  -- Closing the placeholder also closes the new tab if the move failed.
  rex.call("block.close", { session_id = ctx.session_id, block_id = placeholder })
  assert(moved, err)
  return tab.window_id
end

local function run_move_pane_to_session(ctx)
  if not ctx.session_id or not ctx.block_id then return end

  local items = {}
  for _, session in ipairs(assert(rex.call("session.list")).sessions or {}) do
    if session.session_id ~= ctx.session_id then
      items[#items + 1] = { id = session.session_id, title = session.label }
    end
  end
  if #items == 0 then error("There is no other session on this server.", 0) end

  local target = rex.ui.pick { title = "Move Pane to Session", items = items }
  if not target then return end

  local window_id = pane_own_tab(ctx)
  assert(rex.call("session.transfer_window", {
    session_id = ctx.session_id,
    window_id = window_id,
    to_session_id = target,
  }))
  rex.client.queue("session.select", { session_id = target, window_id = window_id })
end

rex.action {
  name = "move_pane_to_session",
  title = "Move Pane to Session…",
  description = "Move the focused pane to its own tab in another session.",
  args = {},
  run = run_move_pane_to_session,
}
