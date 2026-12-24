-- From the repository root, run rex do tests/cast.lua.
-- Substitute only Rex terminal calls. Exercise the real cast.lua script.
local getenv = os.getenv
local script = assert(loadfile("skills/cast/scripts/cast.lua"))

local function pane(n, name, window)
    local process = { pid = n, name = name, user_id = 501, cwd = "/project" }
    return {
        block_id = ("block:00000000-0000-0000-0000-%012d"):format(n),
        creator_name = "com.superlogical.terminal",
        placement = "placed",
        host_id = "local",
        window_id = window or "here",
        process = { foreground = process },
        records = { { app = name, state = "idle", owner = { pid = n, name = name } } },
        input_mode = { echo = false, canonical = false },
        modes = { modes = { { number = 2004, set = true } } },
    }
end

local me, blocks, writes, on_describe_count

os.getenv = function(key)
    if key == "REX_BLOCK" then return rex.block_id end
    return getenv(key)
end

local function reset(list)
    blocks = list
    writes = {}
    on_describe_count = 0
    rex = { session_id = "session:local", block_id = me.block_id }
    function rex.call(method, args)
        if method == "session.list_blocks" then return { blocks = blocks } end
        for _, b in ipairs(blocks) do
            if b.block_id == args.block_id then
                if method == "session.describe_block" then
                    on_describe_count = on_describe_count + 1
                    if b.on_describe then b.on_describe(on_describe_count) end
                    return { block = b }
                end
                if method == "com.superlogical.terminal.process" then return b.process end
                if method == "com.superlogical.terminal.program_status" then return { records = b.records } end
                if method == "com.superlogical.terminal.input_mode" then return b.input_mode end
                if method == "com.superlogical.terminal.modes" then return b.modes end
                if method == "com.superlogical.terminal.write" then
                    local data = args.args.data
                    writes[#writes + 1] = { block_id = b.block_id, data = data }
                    return { bytes_written = b.partial_write and (#data - 1) or #data }
                end
            end
        end
        error("Unexpected Rex call: " .. method)
    end
end

local function run(args)
    rex.args = args
    return script()
end

local function fails(args, pattern)
    local ok, err = pcall(run, args)
    assert(not ok, "Expected failure for op=" .. tostring(args and args.op))
    if pattern then assert(tostring(err):find(pattern, 1, true), "Unexpected error: " .. tostring(err)) end
end

local function suite()
    -- 1. Discovery filtering and ordering.
    me = pane(1, "codex")
    local far = pane(2, "codex", "there")
    local near = pane(3, "claude", "here")
    local shell = pane(4, "sh")
    shell.records = near.records
    local detached = pane(5, "claude")
    detached.placement = "detached"
    local exited = pane(6, "claude")
    exited.process.last_exit = 0
    local remote = pane(7, "claude")
    remote.host_id = "remote"
    local other_user = pane(8, "claude")
    other_user.process.foreground.user_id = 502
    local other_cwd = pane(9, "claude")
    other_cwd.process.foreground.cwd = "/other"
    local node = pane(10, "node", "there")
    node.process.foreground.script = "/opt/bin/gemini.js"
    node.records[1].app = "gemini"
    local invoked = pane(11, "wrapper", "there")
    invoked.process.foreground.invoked_path = "/usr/local/bin/opencode"
    invoked.records[1].app = "opencode"
    local agy = pane(12, "agy", "there")
    agy.records[1].app = "antigravity"

    reset({ me, far, near, shell, detached, exited, remote, other_user, other_cwd, node, invoked, agy })
    local listed = run({ op = "list" })
    assert(listed.sender.block_id == me.block_id)
    assert(#listed.candidates == 5)
    assert(listed.candidates[1].block_id == near.block_id)
    assert(listed.candidates[2].block_id == far.block_id)
    assert(listed.candidates[3].block_id == node.block_id and listed.candidates[3].agent == "gemini")
    assert(listed.candidates[4].block_id == invoked.block_id and listed.candidates[4].agent == "opencode")
    assert(listed.candidates[5].block_id == agy.block_id and listed.candidates[5].agent == "antigravity")
    assert(#writes == 0)

    -- Default op is list.
    assert(#run({}).candidates == 5)

    -- 2. Send formatting and targeting.
    local note = run({ op = "send", agent = "claude", text = "Check lock file." })
    assert(note.status == "sent" and note.kind == "note" and note.path == nil)
    assert(note.line == "[cast] Check lock file.")
    assert(writes[#writes].block_id == near.block_id)
    assert(writes[#writes].data == "\27[200~[cast] Check lock file.\27[201~\r")

    local note_path = run({ op = "send", agent = "claude", path = ".local/doc/memo.md", text = "Updated." })
    assert(note_path.status == "sent" and note_path.line == "[cast .local/doc/memo.md] Updated.")
    assert(writes[#writes].data == "\27[200~[cast .local/doc/memo.md] Updated.\27[201~\r")

    for _, kind in ipairs({ "xray", "perf", "plan", "hoff", "spec", "todo", "memo" }) do
        local res_no_path = run({ op = "send", agent = "codex", kind = kind, text = "Ready." })
        assert(res_no_path.status == "sent" and res_no_path.line == "[cast:" .. kind .. "] Ready.")
        local p = ".local/doc/" .. kind .. ".md"
        local res_path = run({ op = "send", agent = "codex", kind = kind, path = p, text = "Ready." })
        assert(res_path.status == "sent" and res_path.line == "[cast:" .. kind .. " " .. p .. "] Ready.")
        assert(writes[#writes].data == "\27[200~[cast:" .. kind .. " " .. p .. "] Ready.\27[201~\r")
    end

    -- gemini matches gemini and antigravity; agy matches only antigravity.
    local before = #writes
    local gem_choose = run({ op = "send", agent = "gemini", text = "Hi." })
    assert(gem_choose.status == "choose" and #gem_choose.candidates == 2 and #writes == before)
    local agy_sent = run({ op = "send", agent = "agy", text = "Hi agy." })
    assert(agy_sent.status == "sent" and agy_sent.target.block_id == agy.block_id)

    -- Explicit block disambiguates multiple candidates.
    local picked = run({ op = "send", agent = "gemini", block = node.block_id, text = "Only gemini." })
    assert(picked.status == "sent" and picked.target.block_id == node.block_id)

    -- Sole candidate is auto-selected when neither agent nor block is given, and done state is accepted.
    local sole = pane(20, "claude")
    sole.records[1].state = "done"
    reset({ me, sole })
    local sole_sent = run({ op = "send", text = "Sole target." })
    assert(sole_sent.status == "sent" and sole_sent.target.block_id == sole.block_id)

    -- 3. Refusal and ambiguity paths (zero writes).
    local second = pane(21, "claude")
    reset({ me, sole, second })
    assert(run({ op = "send", agent = "claude", text = "Ambiguous." }).status == "choose")
    assert(#writes == 0)

    assert(run({ op = "send", agent = "opencode", text = "Missing." }).status == "not_found")
    assert(run({ op = "send", block = me.block_id, text = "Self." }).status == "unavailable")
    assert(run({ op = "send", block = pane(99, "claude").block_id, text = "Absent." }).status == "unavailable")
    assert(run({ op = "send", block = sole.block_id, agent = "codex", text = "Mismatch." }).status == "unavailable")

    local wrong_cwd = pane(22, "opencode")
    wrong_cwd.process.foreground.cwd = "/other"
    reset({ me, wrong_cwd })
    assert(run({ op = "send", block = wrong_cwd.block_id, text = "Wrong cwd." }).status == "unavailable")
    assert(#writes == 0)

    local target = pane(30, "claude")
    reset({ me, target })
    target.records[1].state = "working"
    local busy = run({ op = "send", agent = "claude", text = "Wait." })
    assert(busy.status == "busy" and busy.state == "working" and #writes == 0)

    target.records[1].state = "blocked"
    local blocked = run({ op = "send", agent = "claude", text = "No." })
    assert(blocked.status == "not_ready" and blocked.reason == "status_blocked" and #writes == 0)

    target.records[1].state = "error"
    local errored = run({ op = "send", agent = "claude", text = "No." })
    assert(errored.status == "not_ready" and errored.reason == "status_error" and #writes == 0)

    target.records[1].state = "idle"
    target.records[2] = { id = "child", state = "blocked" }
    local child_blocked = run({ op = "send", agent = "claude", text = "No." })
    assert(child_blocked.status == "not_ready" and child_blocked.reason == "status_blocked" and #writes == 0)
    target.records[2] = nil

    target.records[1].owner.pid = 999
    local mismatched = run({ op = "send", agent = "claude", text = "No." })
    assert(mismatched.status == "not_ready" and mismatched.reason == "status_unknown" and #writes == 0)
    target.records[1].owner.pid = 30

    target.input_mode = { echo = true, canonical = false }
    local echo_on = run({ op = "send", agent = "claude", text = "No." })
    assert(echo_on.status == "not_ready" and echo_on.reason == "prompt_not_ready" and #writes == 0)

    target.input_mode = { echo = false, canonical = true }
    local canon_on = run({ op = "send", agent = "claude", text = "No." })
    assert(canon_on.status == "not_ready" and canon_on.reason == "prompt_not_ready" and #writes == 0)

    target.input_mode = { echo = false, canonical = false }
    target.modes = { modes = { { number = 2004, set = false } } }
    local no_paste = run({ op = "send", agent = "claude", text = "No." })
    assert(no_paste.status == "not_ready" and no_paste.reason == "prompt_not_ready" and #writes == 0)

    target.modes = { modes = { { number = 2004, set = true } } }
    target.partial_write = true
    local partial = run({ op = "send", agent = "claude", text = "Partial." })
    assert(partial.status == "uncertain" and #writes == 1)
    target.partial_write = false

    -- Binding change before final write.
    reset({ me, target })
    target.on_describe = function() target.process.foreground.pid = 31 end
    local changed = run({ op = "send", agent = "claude", text = "Race." })
    assert(changed.status == "not_ready" and changed.reason == "target_changed" and #writes == 0)

    -- 4. Validation and injection guards.
    reset({ me, pane(40, "claude") })
    fails({ op = "status" }, "Unknown operation")
    fails({ op = "list", extra = true }, "Unexpected field")
    fails({ op = "send", agent = "sh", text = "Hi." }, "Unrecognized client")
    fails({ op = "send", kind = "bogus", text = "Hi." }, "Unknown message kind")
    fails({ op = "send", block = "short", text = "Hi." }, "Expected a full block ID")
    fails({ op = "send", text = "" }, "must not be empty")
    fails({ op = "send", text = "   " }, "must not be empty")
    fails({ op = "send", text = "line1\nline2" }, "single line")
    fails({ op = "send", text = "line1\rline2" }, "single line")
    fails({ op = "send", text = "bad\27seq" }, "single line")
    fails({ op = "send", path = "a\nb.md", text = "Hi." }, "single line")
    fails({ op = "send", path = "bad\27.md", text = "Hi." }, "single line")
    fails({ op = "send", text = ("x"):rep(1001) }, "exceeds 1000 bytes")
    assert(#writes == 0)
end

suite()
return "Cast tests passed"
