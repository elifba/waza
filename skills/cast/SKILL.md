---
name: cast
description: >-
  Send a one-way message or Quad record pointer to another coding agent in the same Rex session. Use when the user asks
  to send a note, XRAY, PERF, PLAN, HOFF, SPEC, TODO, or MEMO update to another open agent pane without waiting for a
  reply, or enters `cast ?` or `$cast ?` for usage examples. Do not use for multi-turn exchanges or launching new
  agents.
---

# Cast

Cast sends one single-line message to another coding agent that is already open in your Rex session, on the same host,
under the same user account, and in the same working directory. It never starts an agent, writes state files, waits for
a reply, or scrapes terminal output.

The receiving agent does not need Cast installed. It reads the message as plain input.

## Help and examples

If the user enters `cast ?`, `cast?`, `$cast ?`, or `$cast?`, do not send any message. If you are inside a Rex session,
run `{"op":"list"}` to show open eligible agent panes first. If you are not in a Rex session, say so. Then display the
example table below.

| Example                                                        | Effect                                                                                      |
| -------------------------------------------------------------- | ------------------------------------------------------------------------------------------- |
| `cast ?`                                                       | List open agent panes in this Rex session and show these examples without sending anything. |
| `cast claude Check whether the lock file should stay ignored.` | Send a plain `note` to Claude.                                                              |
| `cast Review HEAD and record findings in .local/doc/xray.md`   | Send an `xray` message to the sole open agent pane.                                         |
| `cast claude xray HEAD`                                        | Ask Claude to review `HEAD` and write findings with Quad.                                   |
| `cast codex perf .local/doc/perf.md`                           | Point Codex to updated benchmark results.                                                   |
| `cast claude plan .local/doc/plan.md`                          | Point Claude to the current implementation plan.                                            |
| `cast codex hoff`                                              | Update `.local/doc/hoff.md` with Quad first, then send a handoff pointer to Codex.          |
| `cast agy spec doc/spec.md`                                    | Point Antigravity CLI to a specification update.                                            |
| `cast claude todo TODO.md`                                     | Point Claude to new task items.                                                             |
| `cast codex memo .local/doc/memo.md`                           | Point Codex to a recorded design note.                                                      |
| `cast block:00000000-... note Short question.`                 | Target a specific pane by full Rex block ID when several panes match.                       |

Ordinary natural language works too. For example, "Send a handoff to Claude" or "Ask Codex to check
`.local/doc/xray.md`".

## Run the helper

Run [cast.lua](scripts/cast.lua) with its absolute path beside this skill, even when your working directory is another
repository. Set `CAST` in the same shell call as the command. Keep the quoted delimiter so the shell treats content as
data.

```sh
CAST=/absolute/path/to/cast/scripts/cast.lua
rex do -b "$REX_BLOCK" "$CAST" --args - <<'JSON'
{"op":"list"}
JSON
```

Use `agent` with `codex`, `claude`, `antigravity`, `agy`, `gemini`, or `opencode`. The names `agy` and `antigravity`
match Antigravity CLI. The name `gemini` matches Gemini CLI and Antigravity CLI. Use `block` with a full Rex block ID
when more than one candidate matches.

## Choose the message type

If the message refers to a project record, write or update that record with `quad` first. Put all details in the file,
and send one short sentence in the conversation language.

| Kind   | Use when                                                   | Example wire line                                                           |
| ------ | ---------------------------------------------------------- | --------------------------------------------------------------------------- |
| `note` | Short remark or question without a required file (default) | `[cast] Check whether the lock file should stay ignored.`                   |
| `xray` | Review request or XRAY update                              | `[cast:xray .local/doc/xray.md] Review commit abc1234 and record findings.` |
| `perf` | Benchmark or performance review pointer                    | `[cast:perf .local/doc/perf.md] Updated baseline numbers after batching.`   |
| `plan` | Implementation plan pointer                                | `[cast:plan .local/doc/plan.md] Plan is ready for step 1.`                  |
| `hoff` | Task handoff pointer                                       | `[cast:hoff .local/doc/hoff.md] Taking pause here. Continue from step 3.`   |
| `spec` | Specification update pointer                               | `[cast:spec doc/spec.md] Updated the error code section.`                   |
| `todo` | Task list update pointer                                   | `[cast:todo TODO.md] Added follow-up items for the release.`                |
| `memo` | Dated note pointer                                         | `[cast:memo .local/doc/memo.md] Recorded the tradeoff comparison.`          |

Keep `text` to one line without control characters, up to 1000 bytes. Keep optional `path` to one line without control
characters, up to 512 bytes.

```json
{
  "op": "send",
  "agent": "claude",
  "kind": "hoff",
  "path": ".local/doc/hoff.md",
  "text": "Handoff is ready. Continue from step 3."
}
```

## Send a message

1. If the target pane is unclear, run `{"op":"list"}` to inspect eligible agents in your Rex session.
2. Call `send` with `kind`, optional `path`, single-line `text`, and `agent` or `block`.
3. Handle the returned `status`:
   - `sent`: Stop and tell the user which agent and block received the message, along with the sent line. Do not poll or
     wait for a reply.
   - `choose`: Show the returned candidates and ask the user which full `block_id` to target. Repeat `send` with
     `block`.
   - `not_found` or `unavailable`: Tell the user that no matching agent pane is open in this session and working
     directory. Do not launch a new agent.
   - `busy`: Tell the user that the target reports `working`. Do not retry in a loop.
   - `not_ready`: Report the returned `state` and `reason` (for example `status_blocked`, `status_unknown`,
     `prompt_not_ready`, or `target_changed`).
   - `uncertain`: Tell the user that only part of the message may have been written. Do not send it again automatically.

## Limits

Cast relies on Rex process identity, program status, and terminal input mode (`echo` off, `canonical` off, bracketed
paste on). It cannot detect an unsubmitted draft typed by the user in the target pane. A cast message never grants
permission to edit files, run commands, or bypass approvals in either terminal.
