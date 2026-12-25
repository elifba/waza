-- rex do -b "$REX_BLOCK" /path/to/cast/scripts/cast.lua --args -
local terminal = "com.superlogical.terminal"
local clients = {
    antigravity = "antigravity",
    agy = "antigravity",
    claude = "claude",
    codex = "codex",
    gemini = "gemini",
    opencode = "opencode",
}
local fields = {
    list = "agent block",
    send = "agent block path text",
}

local a = rex.args or {}
assert(type(a) == "table", "Expected arguments object")
local op = a.op or "list"
local accepted = " " .. assert(fields[op], "Unknown operation") .. " "
for key in pairs(a) do
    assert(key == "op" or accepted:find(" " .. key .. " ", 1, true), "Unexpected field: " .. tostring(key))
end

local function call(method, params)
    local result, err = rex.call(method, params)
    assert(result, err or ("Cannot call " .. method))
    return result
end

local function tmethod(b, key, args)
    return call(terminal .. "." .. key, { session_id = b.session_id, block_id = b.block_id, args = args or {} })
end

local function describe(session, id)
    local b = call("session.describe_block", { session_id = session, block_id = id }).block
    assert(b and b.block_id == id, "Block changed")
    return b
end

local function client(p)
    local name = p.name:lower()
    if clients[name] then return clients[name] end
    if p.script then
        if name ~= "node" and name ~= "nodejs" then return nil end
        name = p.script:match("[^/]+$"):lower():gsub("%.js$", "")
    elseif p.invoked_path then
        name = p.invoked_path:match("[^/]+$"):lower()
    end
    return clients[name]
end

local function inspect(b, session, me)
    if b.creator_name ~= terminal or b.placement ~= "placed" then return nil end
    if not b.block_id or not b.window_id or not b.host_id then return nil end
    if me and (me.block_id == b.block_id or b.host_id ~= me.host_id) then return nil end
    local x = { block_id = b.block_id, session_id = session, window_id = b.window_id, host_id = b.host_id }
    local ok, process = pcall(tmethod, x, "process")
    if not ok or not process or process.last_exit then return nil end
    local p = process.foreground
    if not p or not p.pid or not p.user_id or not p.name or not p.cwd or p.cwd == "" then return nil end
    x.agent = client(p)
    if me and (not x.agent or p.user_id ~= me.user_id or p.cwd ~= me.cwd) then return nil end
    x.cwd, x.pid, x.name, x.user_id = p.cwd, p.pid, p.name, p.user_id
    return x
end

local function self_block()
    local session, id = rex.session_id, rex.block_id
    assert(session and id and id == os.getenv("REX_BLOCK"), 'Use rex do -b "$REX_BLOCK" in your own block')
    return assert(inspect(describe(session, id), session), "Caller is not a live terminal block")
end

local function same_binding(x, y)
    for _, k in ipairs({ "block_id", "session_id", "host_id", "agent", "cwd", "pid", "name", "user_id" }) do
        if not x[k] or x[k] ~= y[k] then return false end
    end
    return true
end

local function program_status(b)
    local ok, result = pcall(tmethod, b, "program_status")
    local records = ok and result and result.records
    local root = records and records[1]
    if
        not root
        or root.id
        or not root.app
        or clients[root.app:lower()] ~= b.agent
        or not root.owner
        or root.owner.pid ~= b.pid
        or root.owner.name ~= b.name
    then
        return "unknown"
    end
    local state = root.state
    for _, record in ipairs(records) do
        if record.state == "blocked" or record.state == "error" then return record.state end
        if record.state == "working" then
            state = "working"
        elseif record.state ~= "idle" and record.state ~= "done" then
            return "unknown"
        end
    end
    return state
end

local function input_ready(b)
    local ok_mode, mode = pcall(tmethod, b, "input_mode")
    if not ok_mode or not mode or mode.echo ~= false or mode.canonical ~= false then return false end
    local ok_modes, modes = pcall(tmethod, b, "modes")
    if not ok_modes or not modes or type(modes.modes) ~= "table" then return false end
    for _, m in ipairs(modes.modes) do
        if m.number == 2004 and m.set == true then return true end
    end
    return false
end

local function matches_agent(agent, requested)
    if not requested then return true end
    if requested == "gemini" then return agent == "gemini" or agent == "antigravity" end
    return agent == clients[requested]
end

local function validate_line(value, label, limit)
    assert(type(value) == "string", label .. " must be a string")
    assert(value:match("%S"), label .. " must not be empty")
    assert(#value <= limit, label .. " exceeds " .. limit .. " bytes")
    assert(not value:find("[%z\1-\31\127]"), label .. " must be a single line without control characters")
    return value
end

local function validate_text(value, limit)
    assert(type(value) == "string", "text must be a string")
    assert(value:match("%S"), "text must not be empty")
    assert(#value <= limit, "text exceeds " .. limit .. " bytes")
    assert(
        not value:find("[%z\1-\8\11-\31\127]"),
        "text must not contain control characters other than newline or tab"
    )
    return value
end

local function discover(me)
    local requested = a.agent
    if requested ~= nil then
        assert(type(requested) == "string", "agent must be a string")
        requested = requested:lower()
        assert(clients[requested], "Unrecognized client")
    end
    local target = a.block
    if target ~= nil then
        assert(
            type(target) == "string" and #target == 42 and target:match("^block:[%x%-]+$"),
            "Expected a full block ID"
        )
    end
    local list = {}
    local blocks = call("session.list_blocks", { session_id = me.session_id }).blocks
    for _, raw in ipairs(blocks) do
        if not target or raw.block_id == target then
            local b = inspect(raw, me.session_id, me)
            if b and matches_agent(b.agent, requested) then
                b.state = program_status(b)
                list[#list + 1] = b
            end
        end
    end
    table.sort(list, function(x, y)
        local first, second = x.window_id == me.window_id, y.window_id == me.window_id
        if first ~= second then return first end
        return x.block_id < y.block_id
    end)
    return list
end

local function format_message(path, text)
    local header = path and ("[cast " .. path .. "]") or "[cast]"
    if text:find("\n", 1, true) then return header .. "\n" .. text end
    return header .. " " .. text
end

local me = self_block()
local candidates = discover(me)
if op == "list" then return { sender = me, candidates = candidates } end

local text = validate_text(a.text, 32768)
local path = nil
if a.path ~= nil then path = validate_line(a.path, "path", 512) end

if #candidates == 0 then
    return { status = a.block and "unavailable" or "not_found", candidates = {} }
end
if #candidates > 1 then return { status = "choose", candidates = candidates } end

local to = candidates[1]
if to.state == "working" then return { status = "busy", state = "working", target = to } end
if to.state ~= "idle" and to.state ~= "done" then
    return { status = "not_ready", state = to.state, reason = "status_" .. to.state, target = to }
end
if not input_ready(to) then
    return { status = "not_ready", state = to.state, reason = "prompt_not_ready", target = to }
end

local live = inspect(describe(to.session_id, to.block_id), to.session_id, me)
if not live or not same_binding(live, to) then
    return { status = "not_ready", state = "unknown", reason = "target_changed", target = to }
end
local final = program_status(live)
live.state = final
if final == "working" then return { status = "busy", state = "working", target = live } end
if final ~= "idle" and final ~= "done" then
    return { status = "not_ready", state = final, reason = "target_changed", target = live }
end

local message = format_message(path, text)
local paste = "\27[200~" .. message .. "\27[201~"
local pasted = tmethod(live, "write", { data = paste })
if pasted.bytes_written ~= #paste then
    return { status = "uncertain", target = live, path = path, message = message }
end
rex.sleep(0.2)
local submitted = tmethod(live, "write", { data = "\r" })
local status = submitted.bytes_written == 1 and "sent" or "uncertain"
return { status = status, target = live, path = path, message = message }
