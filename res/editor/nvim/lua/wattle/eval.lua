-- Evaluates Wattle code with `wattle serve` and shows the results in the
-- buffer. One server runs per Neovim instance and is started on the first
-- evaluation. Each request is a JSON line with an id, and each reply is
-- routed to the buffer that sent the request by that id. `wattle-serve(1)`
-- describes the protocol.

local M = {}

local ns = vim.api.nvim_create_namespace("wattle_eval")

vim.api.nvim_set_hl(0, "WattleResult", { default = true, link = "Comment" })
vim.api.nvim_set_hl(0, "WattleError", { default = true, link = "DiagnosticError" })
vim.api.nvim_set_hl(0, "WattleWarn", { default = true, link = "DiagnosticWarn" })
vim.api.nvim_set_hl(0, "WattleOut", { default = true, link = "String" })
vim.api.nvim_set_hl(0, "WattleErr", { default = true, link = "WarningMsg" })
vim.api.nvim_set_hl(0, "WattleServer", { default = true, link = "Title" })
vim.api.nvim_set_hl(0, "WattleHeader", { default = true, link = "Comment" })

-- The running server, the id of the last request, the requests without a
-- `done` reply, the unfinished line of standard output, and the section of
-- the log written last.
local state = { proc = nil, last_id = 0, pending = {}, partial = "" }

-- The kind of each extmark, by buffer and extmark id: "ret", "err" or "warn".
local kinds = {}

-- The server gives each evaluated form a key. An extmark in form_ns marks
-- the start of each form with a key, so that a reply about the form is shown
-- where the form is now rather than at the line it had when it was sent.
-- forms maps a key to its buffer and extmark id, and form_keys maps a buffer
-- and extmark id to the key.
local form_ns = vim.api.nvim_create_namespace("wattle_forms")
local forms = {}
local form_keys = {}

-- The node types that hold other forms, and the prefixes that wrap a form.
local collections = {
  call = true, vector = true, map = true, set = true,
  short_fn = true, array = true, table = true,
}
local prefixes = { quote = true, quasiquote = true, unquote = true, splice = true }

---------------------------------------------------------------------------
-- The log

-- The log is divided into sections, as Grapple's was: a header naming the
-- section is written when the kind of text changes, and a section's lines
-- are highlighted with its group. Input and results are highlighted as
-- Wattle. Each request starts with an input section, or a load section for
-- a load, whose header gives the request's file and line.
local sections = {
  server = { hl = "WattleServer" },
  input = {},
  load = {},
  result = {},
  stdout = { hl = "WattleOut" },
  stderr = { hl = "WattleErr" },
  warn = { hl = "WattleWarn" },
  error = { hl = "WattleError" },
}

local log_ns = vim.api.nvim_create_namespace("wattle_log")
local log_buf = nil

local function log_buffer()
  if log_buf and vim.api.nvim_buf_is_valid(log_buf) then
    return log_buf
  end
  log_buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(log_buf, "wattle://log")
  vim.bo[log_buf].bufhidden = "hide"
  vim.bo[log_buf].swapfile = false
  state.section = nil
  return log_buf
end

-- Appends lines to the log, each highlighted with hl if it is given, and
-- returns the 0-based row of the first.
local function write(lines, hl)
  local buf = log_buffer()
  local count = vim.api.nvim_buf_line_count(buf)
  local empty = count == 1 and vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == ""
  local first = empty and 0 or count
  vim.api.nvim_buf_set_lines(buf, first, empty and 1 or first, false, lines)
  if hl then
    for i, line in ipairs(lines) do
      if line ~= "" then
        vim.api.nvim_buf_set_extmark(buf, log_ns, first + i - 1, 0,
          { end_col = #line, hl_group = hl })
      end
    end
  end
  local last_row = vim.api.nvim_buf_line_count(buf)
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    vim.api.nvim_win_set_cursor(win, { last_row, 0 })
  end
  return first
end

-- Highlights text, Wattle written to the log from row, with the captures of
-- the wattle highlights query. The rest of the log is not Wattle, so the
-- text is parsed on its own.
local function highlight_wattle(row, text)
  local ok, parser = pcall(vim.treesitter.get_string_parser, text, "wattle")
  if not ok then return end
  local query = vim.treesitter.query.get("wattle", "highlights")
  if not query then return end
  local root = parser:parse()[1]:root()
  for id, node in query:iter_captures(root, text, 0, -1) do
    local srow, scol, erow, ecol = node:range()
    vim.api.nvim_buf_set_extmark(log_buffer(), log_ns, row + srow, scol, {
      end_row = row + erow, end_col = ecol,
      hl_group = "@" .. query.captures[id] .. ".wattle", priority = 100,
    })
  end
end

-- Appends a header for section with label, and returns its row. The header
-- is a rule, continued to the edge of the window by text drawn after the end
-- of the line, which does not wrap.
local function header(section, label)
  local text = "── " .. label .. " ──"
  local row = write({ text }, "WattleHeader")
  vim.api.nvim_buf_set_extmark(log_buffer(), log_ns, row, 0, {
    virt_text = { { string.rep("─", 200), "WattleHeader" } },
    virt_text_win_col = vim.fn.strdisplaywidth(text),
  })
  state.section = section
  return row
end

-- Appends lines, a list or a string, to section of the log, after the
-- section's header if the lines before were of another section. Returns the
-- 0-based row of the first line.
local function log(section, lines)
  if type(lines) == "string" then lines = vim.split(lines, "\n", { plain = true }) end
  if state.section ~= section then header(section, section) end
  local row = write(lines, sections[section].hl)
  if section == "input" then
    highlight_wattle(row, table.concat(lines, "\n"))
  elseif section == "result" then
    for i, line in ipairs(lines) do highlight_wattle(row + i - 1, line) end
  end
  return row
end

-- Returns the lines of output text, each that ended in a newline marked
-- with ↵, as Grapple marked them.
local function output_lines(text)
  local lines = vim.split(text, "\n", { plain = true })
  for i = 1, #lines - 1 do lines[i] = lines[i] .. "↵" end
  if #lines > 1 and lines[#lines] == "" then table.remove(lines) end
  return lines
end

---------------------------------------------------------------------------
-- The floating window

-- The window, the id of the latest evaluation, the 0-based row of the log
-- where it starts, and the window and cursor position when it was sent.
local hud = { win = nil, id = nil, start = nil, from = nil }

local function hud_close()
  if hud.win and vim.api.nvim_win_is_valid(hud.win) then
    vim.api.nvim_win_close(hud.win, true)
  end
  hud.win = nil
end

-- Opens or resizes the window to show the log from the latest request.
local function hud_update()
  if vim.g.wattle_hud == false or not hud.start then return end
  local buf = log_buffer()
  -- The log open in a window of the current tab page shows the same lines.
  local tab = vim.api.nvim_get_current_tabpage()
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    if win ~= hud.win and vim.api.nvim_win_get_tabpage(win) == tab then
      hud_close()
      return
    end
  end
  local lines = vim.api.nvim_buf_get_lines(buf, hud.start, -1, false)
  if #lines > 1 and lines[#lines] == "" then table.remove(lines) end
  local max_width = math.max(20, math.floor(vim.o.columns * 0.42))
  local width = 1
  for _, line in ipairs(lines) do
    width = math.max(width, vim.fn.strdisplaywidth(line))
  end
  width = math.min(width, max_width)
  local rows = 0
  for _, line in ipairs(lines) do
    rows = rows + math.max(1, math.ceil(vim.fn.strdisplaywidth(line) / width))
  end
  local height = math.min(rows, vim.g.wattle_hud_height or 15)
  local config = {
    relative = "editor", anchor = "NE", row = 0, col = vim.o.columns,
    width = width, height = height, focusable = false, zindex = 50,
  }
  local border = vim.g.wattle_hud_border
  if border == nil and vim.o.winborder == "" then border = "rounded" end
  config.border = border
  if hud.win and vim.api.nvim_win_is_valid(hud.win) then
    vim.api.nvim_win_set_config(hud.win, config)
  else
    config.style = "minimal"
    hud.win = vim.api.nvim_open_win(buf, false, config)
    vim.wo[hud.win].wrap = true
  end
  vim.api.nvim_win_set_cursor(hud.win, { hud.start + #lines, 0 })
  vim.fn.win_execute(hud.win, "normal! zb")
end

-- Closes the window when the cursor moves from where it was when the
-- request was sent.
vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "InsertEnter" }, {
  group = vim.api.nvim_create_augroup("WattleHud", { clear = true }),
  callback = function()
    if not hud.win then return end
    local win = vim.api.nvim_get_current_win()
    local pos = vim.api.nvim_win_get_cursor(win)
    local from = hud.from
    if not from or from.win ~= win or from.pos[1] ~= pos[1] or from.pos[2] ~= pos[2] then
      hud_close()
    end
  end,
})

-- The windows of the current tab page that show the log, other than the
-- floating window.
local function log_windows()
  local tab = vim.api.nvim_get_current_tabpage()
  local wins = {}
  for _, win in ipairs(vim.fn.win_findbuf(log_buffer())) do
    if win ~= hud.win and vim.api.nvim_win_get_tabpage(win) == tab then
      table.insert(wins, win)
    end
  end
  return wins
end

local log_layouts = {
  split = "botright split",
  vsplit = "botright vsplit",
  tab = "tab split",
}

-- Opens the log in a horizontal split, a vertical split or a new tab page,
-- as layout names, or in a horizontal split if layout is nil. Nothing is
-- opened if a window of the current tab page shows the log. The floating
-- window is closed first. After a split, the cursor returns to the window
-- it was in.
function M.log(layout)
  layout = layout or "split"
  local cmd = log_layouts[layout]
  if not cmd then
    vim.notify("wattle: unknown log layout: " .. layout, vim.log.levels.ERROR)
    return
  end
  hud_close()
  if #log_windows() > 0 then return end
  local buf = log_buffer()
  vim.cmd(cmd)
  vim.api.nvim_win_set_buf(0, buf)
  vim.api.nvim_win_set_cursor(0, { vim.api.nvim_buf_line_count(buf), 0 })
  if layout ~= "tab" then vim.cmd("wincmd p") end
end

-- Closes the windows of the current tab page that show the log. A window
-- that is the last of its tab page stays open.
function M.log_close()
  for _, win in ipairs(log_windows()) do
    pcall(vim.api.nvim_win_close, win, false)
  end
end

---------------------------------------------------------------------------
-- Results in the buffer

local function first_line(text)
  return (text:match("^[^\n]*"))
end

-- Deletes the marks in buf from row first to row last, 0-based and
-- inclusive, or only those of kind if it is given.
local function clear(buf, first, last, kind)
  local marks = vim.api.nvim_buf_get_extmarks(buf, ns, { first, 0 }, { last, -1 }, {})
  local buf_kinds = kinds[buf] or {}
  for _, mark in ipairs(marks) do
    if not kind or buf_kinds[mark[1]] == kind then
      vim.api.nvim_buf_del_extmark(buf, ns, mark[1])
      buf_kinds[mark[1]] = nil
    end
  end
end

-- Shows text at the end of line, 1-based, in buf.
local function show(buf, line, kind, text, hl)
  if vim.g.wattle_inline == false then return end
  if not vim.api.nvim_buf_is_valid(buf) then return end
  local row = line - 1
  if row < 0 or row >= vim.api.nvim_buf_line_count(buf) then return end
  local id = vim.api.nvim_buf_set_extmark(buf, ns, row, 0, {
    virt_text = { { text, hl } },
    virt_text_pos = "eol",
    -- A mark whose line is deleted is hidden rather than moved to the next.
    invalidate = true,
    undo_restore = false,
  })
  kinds[buf] = kinds[buf] or {}
  kinds[buf][id] = kind
end

-- Returns the 1-based line where the form of msg, a reply, starts in buf, or
-- nil if the form's line was deleted. A key seen for the first time is
-- marked at the reply's position, which is where the form was sent from.
local function locate(buf, msg)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return nil end
  if msg.key == nil then return msg.line end
  local form = forms[msg.key]
  if form and form.buf == buf then
    local pos = vim.api.nvim_buf_get_extmark_by_id(buf, form_ns, form.id, { details = true })
    if pos[1] == nil or (pos[3] and pos[3].invalid) then return nil end
    return pos[1] + 1
  end
  if not msg.line then return nil end
  local row = msg.line - 1
  if row < 0 or row >= vim.api.nvim_buf_line_count(buf) then return nil end
  local text = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1]
  local col = math.min(math.max((msg.col or 1) - 1, 0), #text)
  local id = vim.api.nvim_buf_set_extmark(buf, form_ns, row, col, { invalidate = true })
  forms[msg.key] = { buf = buf, id = id }
  form_keys[buf] = form_keys[buf] or {}
  form_keys[buf][id] = msg.key
  return msg.line
end

-- Returns the key of the form that starts at row and col, both 0-based, in
-- buf, or nil if there is none. The most recent mark there gives the key.
local function form_key(buf, row, col)
  local marks = vim.api.nvim_buf_get_extmarks(buf, form_ns, { row, col }, { row, col },
    { details = true })
  local key, latest = nil, -1
  for _, mark in ipairs(marks) do
    local k = form_keys[buf] and form_keys[buf][mark[1]]
    if k ~= nil and not mark[4].invalid and mark[1] > latest then
      key, latest = k, mark[1]
    end
  end
  return key
end

-- Removes the keys of the forms in buf, or in every buffer if buf is nil.
local function forget_forms(buf)
  for key, form in pairs(forms) do
    if buf == nil or form.buf == buf then
      if vim.api.nvim_buf_is_valid(form.buf) then
        vim.api.nvim_buf_del_extmark(form.buf, form_ns, form.id)
      end
      forms[key] = nil
    end
  end
  if buf == nil then form_keys = {} else form_keys[buf] = nil end
end

local function find_buffer(path)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.api.nvim_buf_get_name(buf) == path then
      return buf
    end
  end
end

local function short(path)
  return path and vim.fn.fnamemodify(path, ":~:.") or "scratch"
end

-- Returns the position of msg for the log: its line if it is not the line
-- where req starts, and its file if that is not req's, or nil.
local function where(req, msg)
  if msg.path and msg.path ~= req.path then
    return short(msg.path) .. (msg.line and (":" .. msg.line) or "")
  end
  if msg.line and msg.line ~= req.line then
    return "line " .. msg.line
  end
end

-- Returns the lines of text, the first preceded by the position of msg if
-- it has one for the log.
local function positioned(req, msg, text)
  local pos = where(req, msg)
  local lines = vim.split(text, "\n", { plain = true })
  if pos then lines[1] = pos .. ": " .. lines[1] end
  return lines
end

---------------------------------------------------------------------------
-- Replies

local show_doc

local function on_reply(msg)
  local req = msg.id ~= nil and state.pending[msg.id] or nil
  if not req then
    if msg.tag == "err" then log("error", msg.text) end
    return
  end
  if req.doc then
    if msg.tag == "doc" then
      show_doc(msg.text)
    elseif msg.tag == "err" then
      vim.notify("wattle: " .. msg.text, vim.log.levels.WARN)
    elseif msg.tag == "done" then
      state.pending[msg.id] = nil
    end
    return
  end
  if msg.tag == "out" then
    log(msg.stream == "err" and "stderr" or "stdout", output_lines(msg.text))
  elseif msg.tag == "ret" then
    local line = locate(req.buf, msg)
    msg.line = line or msg.line
    local text = msg.text .. (msg.truncated and " ..." or "")
    if line then
      -- A form evaluated again replaces the results on its line.
      if msg.reeval then clear(req.buf, line - 1, line - 1) end
      show(req.buf, line, "ret", "=> " .. first_line(text), "WattleResult")
    end
    local pos = where(req, msg)
    log("result", text .. (pos and (" ; " .. pos) or ""))
  elseif msg.tag == "err" then
    local line = locate(req.buf, msg)
    msg.line = line or msg.line
    if line then
      show(req.buf, line, "err", "!! " .. first_line(msg.text), "WattleError")
    end
    local lines = positioned(req, msg, msg.text)
    for _, frame in ipairs(msg.stack or {}) do
      table.insert(lines, string.format(" in %s [%s] on line %s at col %s", frame.name,
        short(frame.path), frame.line or "?", frame.col or "?"))
    end
    log("error", lines)
  elseif msg.tag == "warn" then
    local buf = req.buf
    if msg.path then buf = find_buffer(msg.path) end
    local line = locate(buf, msg)
    msg.line = line or msg.line
    if line then
      clear(buf, line - 1, line - 1, "warn")
      show(buf, line, "warn", "?? " .. first_line(msg.text), "WattleWarn")
    end
    log("warn", positioned(req, msg, msg.text))
  elseif msg.tag == "done" then
    state.pending[msg.id] = nil
  end
end

local function on_stdout(_, data)
  if not data then return end
  state.partial = state.partial .. data
  local lines = {}
  while true do
    local i = state.partial:find("\n", 1, true)
    if not i then break end
    table.insert(lines, state.partial:sub(1, i - 1))
    state.partial = state.partial:sub(i + 1)
  end
  if #lines == 0 then return end
  vim.schedule(function()
    -- The window shows the latest evaluation, so only its replies or a
    -- reply that is not to a request change it.
    local changed = false
    for _, line in ipairs(lines) do
      local ok, msg = pcall(vim.json.decode, line, { luanil = { object = true, array = true } })
      if ok and type(msg) == "table" then
        on_reply(msg)
        if msg.id == nil or msg.id == hud.id then changed = true end
      else
        log("error", "unreadable reply: " .. line)
        changed = true
      end
    end
    if changed then hud_update() end
  end)
end

---------------------------------------------------------------------------
-- The server

local function start()
  if state.proc then return state.proc end
  local cmd = vim.g.wattle_command or "wattle"
  local proc
  local function on_exit(result)
    vim.schedule(function()
      -- A server that stop ended was logged when it was stopped.
      if state.proc == proc then
        state.proc = nil
        forget_forms()
        log("server", "exited with status " .. result.code)
        hud_update()
      end
    end)
  end
  local ok, err = pcall(function()
    proc = vim.system({ cmd, "serve" }, {
      stdin = true,
      stdout = on_stdout,
      stderr = function(_, data)
        if data then
          vim.schedule(function()
            log("stderr", output_lines(data))
            hud_update()
          end)
        end
      end,
    }, on_exit)
  end)
  if not ok then
    vim.notify("wattle: could not start " .. cmd .. ": " .. tostring(err), vim.log.levels.ERROR)
    return nil
  end
  state.proc = proc
  state.partial = ""
  state.pending = {}
  -- The log records which program is running and the directory that a
  -- relative path is resolved against.
  local program = vim.fn.exepath(cmd)
  if program == "" then program = cmd end
  local version = vim.system({ cmd, "--version" }, { text = true }):wait(1000)
  -- Each start has a header of its own, after a stop under the last.
  state.section = nil
  log("server", {
    "version   " .. vim.trim(version.stdout or "unknown"),
    "program   " .. vim.fn.fnamemodify(program, ":~"),
    "directory " .. vim.fn.fnamemodify(vim.fn.getcwd(), ":~"),
    "pid       " .. proc.pid,
  })
  return proc
end

local function stop()
  if state.proc then
    local proc = state.proc
    state.proc = nil
    proc:kill(15)
    forget_forms()
    log("server", "stopped")
  end
end

-- Stops the server and closes the floating window.
function M.stop()
  hud_close()
  stop()
end

function M.restart()
  stop()
  start()
end

function M.interrupt()
  if not state.proc then return end
  if vim.fn.has("win32") == 1 then
    log("server", "restarting, because Windows has no interrupt")
    M.restart()
  else
    vim.uv.kill(state.proc.pid, "sigint")
  end
end

local function buffer_path(buf)
  local name = vim.api.nvim_buf_get_name(buf)
  if name == "" or name:match("^%a[%w+.-]*://") then return nil end
  return vim.fn.fnamemodify(name, ":p")
end

-- Sends a request with op for code in buf, starting at line and col, both
-- 1-based. key, if it is non-nil, is the key of the form that code replaces.
local function send(op, buf, code, line, col, key)
  local proc = start()
  if not proc then return end
  state.last_id = state.last_id + 1
  local id = state.last_id
  local path = buffer_path(buf)
  -- A load reports every form with its line.
  state.pending[id] = { buf = buf, path = path, line = op == "eval" and line or nil }
  hud.id = id
  if op == "load" then
    hud.start = header("load", "load (" .. short(path) .. ")")
  else
    hud.start = header("input", "input (" .. short(path) .. ":" .. line .. ")")
    -- A form that starts after col 1 has that much more indentation on its
    -- later lines, which is removed so the lines align.
    local lines = vim.split(code, "\n", { plain = true })
    for i = 2, #lines do
      local spaces = #lines[i]:match("^ *")
      lines[i] = lines[i]:sub(math.min(spaces, col - 1) + 1)
    end
    log("input", lines)
  end
  local win = vim.api.nvim_get_current_win()
  hud.from = { win = win, pos = vim.api.nvim_win_get_cursor(win) }
  local req = { id = id, op = op, path = path, code = code, line = line, col = col }
  -- The key field, even null, tells the server that forms are located by key.
  if op == "eval" then
    if key == nil then req.key = vim.NIL else req.key = key end
  end
  if vim.g.wattle_limit ~= nil then req.limit = vim.g.wattle_limit end
  proc:write(vim.json.encode(req) .. "\n")
end

---------------------------------------------------------------------------
-- What to evaluate

local function cursor_node(buf)
  local ok, parser = pcall(vim.treesitter.get_parser, buf, "wattle")
  if not ok or not parser then
    vim.notify("wattle: finding a form needs the wattle Tree-sitter parser",
      vim.log.levels.ERROR)
    return nil
  end
  parser:parse()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  return vim.treesitter.get_node({ bufnr = buf, pos = { row - 1, col } })
end

local function root_of(node)
  while node and node:parent() and node:parent():type() ~= "source_file" do
    node = node:parent()
  end
  if not node or node:type() == "source_file" or node:type() == "comment" then
    return nil
  end
  return node
end

local function current_of(node)
  local found = node
  while found and not collections[found:type()] do
    found = found:parent()
  end
  if not found or found:type() == "source_file" then return root_of(node) end
  while found:parent() and prefixes[found:parent():type()] do
    found = found:parent()
  end
  return found
end

local function eval_node(buf, node)
  if not node then
    vim.notify("wattle: no form at the cursor", vim.log.levels.WARN)
    return
  end
  local srow, scol, erow = node:range()
  clear(buf, srow, erow)
  send("eval", buf, vim.treesitter.get_node_text(node, buf), srow + 1, scol + 1,
    form_key(buf, srow, scol))
end

function M.eval_root()
  local buf = vim.api.nvim_get_current_buf()
  local node = cursor_node(buf)
  if node then eval_node(buf, root_of(node)) end
end

function M.eval_current()
  local buf = vim.api.nvim_get_current_buf()
  local node = cursor_node(buf)
  if node then eval_node(buf, current_of(node)) end
end

-- Evaluates the Visual selection. Called from Visual mode.
function M.eval_selection()
  local buf = vim.api.nvim_get_current_buf()
  local mode = vim.fn.mode()
  local a, b = vim.fn.getpos("v"), vim.fn.getpos(".")
  local lines = vim.fn.getregion(a, b, { type = mode })
  if a[2] > b[2] or (a[2] == b[2] and a[3] > b[3]) then a, b = b, a end
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
  local col = mode == "v" and a[3] or 1
  clear(buf, a[2] - 1, b[2] - 1)
  send("eval", buf, table.concat(lines, "\n"), a[2], col)
end

-- Evaluates lines first to last, 1-based and inclusive.
function M.eval_lines(first, last)
  local buf = vim.api.nvim_get_current_buf()
  local lines = vim.api.nvim_buf_get_lines(buf, first - 1, last, false)
  clear(buf, first - 1, last - 1)
  send("eval", buf, table.concat(lines, "\n"), first, 1)
end

function M.load()
  local buf = vim.api.nvim_get_current_buf()
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  clear(buf, 0, -1)
  -- A load replaces the file's environment, and with it the forms' keys.
  forget_forms(buf)
  send("load", buf, table.concat(lines, "\n"), 1, 1)
end

function M.clear()
  local buf = vim.api.nvim_get_current_buf()
  clear(buf, 0, -1)
end

-- Shows text, the documentation from a doc reply, in a floating window by
-- the cursor. The text's blank lines at either end and the indentation of
-- four that ^doc gives it are removed.
show_doc = function(text)
  local lines = vim.split(text, "\n", { plain = true })
  while #lines > 0 and vim.trim(lines[1]) == "" do table.remove(lines, 1) end
  while #lines > 0 and vim.trim(lines[#lines]) == "" do table.remove(lines) end
  for i, line in ipairs(lines) do
    lines[i] = (line:gsub("^    ", ""):gsub("%s+$", ""))
  end
  if #lines == 0 then return end
  -- The line after the kind of binding gives its file, which is shortened
  -- as the log's paths are.
  if lines[2] then
    local path, rest = lines[2]:match("^(/.-)( on line .*)$")
    if path then lines[2] = short(path) .. rest end
  end
  local border = vim.g.wattle_hud_border
  if border == nil and vim.o.winborder == "" then border = "rounded" end
  vim.lsp.util.open_floating_preview(lines, "", { border = border, focus_id = "wattle_doc" })
end

-- Returns the symbol at the cursor in buf: the Tree-sitter symbol node if
-- the parser is available, else the word at the cursor.
local function symbol_at_cursor(buf)
  local ok, parser = pcall(vim.treesitter.get_parser, buf, "wattle")
  if ok and parser then
    parser:parse()
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    local node = vim.treesitter.get_node({ bufnr = buf, pos = { row - 1, col } })
    if node and node:type() == "symbol" then
      return vim.treesitter.get_node_text(node, buf)
    end
  end
  local word = vim.fn.expand("<cword>")
  if word ~= "" then return word end
end

-- Shows the documentation of the symbol at the cursor, as the binding is
-- defined in the buffer's environment.
function M.doc()
  local buf = vim.api.nvim_get_current_buf()
  local sym = symbol_at_cursor(buf)
  if not sym then
    vim.notify("wattle: no symbol at the cursor", vim.log.levels.WARN)
    return
  end
  local proc = start()
  if not proc then return end
  state.last_id = state.last_id + 1
  local id = state.last_id
  state.pending[id] = { buf = buf, doc = true }
  local path = buffer_path(buf)
  proc:write(vim.json.encode({ id = id, op = "doc", path = path, sym = sym }) .. "\n")
end

-- Sets the buffer-local mappings for buf.
function M.attach(buf)
  local function map(mode, lhs, rhs, desc)
    vim.keymap.set(mode, "<localleader>" .. lhs, rhs, { buffer = buf, desc = desc })
  end
  map("n", "er", M.eval_root, "Evaluate the root form")
  map("n", "ee", M.eval_current, "Evaluate the current form")
  map("x", "e", M.eval_selection, "Evaluate the selection")
  map("n", "eb", M.load, "Load the buffer")
  map("n", "ei", M.interrupt, "Interrupt the evaluation")
  map("n", "ls", function() M.log("split") end, "Open the log in a horizontal split")
  map("n", "lv", function() M.log("vsplit") end, "Open the log in a vertical split")
  map("n", "lt", function() M.log("tab") end, "Open the log in a new tab page")
  map("n", "lq", M.log_close, "Close the log windows")
  map("n", "ec", M.clear, "Clear the results in the buffer")
  vim.keymap.set("n", "K", M.doc, { buffer = buf, desc = "Show the documentation of the symbol" })
end

return M
