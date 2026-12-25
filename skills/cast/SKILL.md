---
name: cast
description: >-
  Send a one-way, context-backed message or file pointer to another coding agent in the same Rex session. Use when the
  user asks to send a question, request, or file pointer to another open agent pane without waiting for a reply, or
  enters `cast ?` or `$cast ?` for usage examples. Do not use for multi-turn exchanges or launching new agents.
---

# Cast

Cast sends one single-line or multi-line message to another coding agent that is already open in your Rex session, on
the same host, under the same user account, and in the same working directory. It never starts an agent, writes state or
temporary files, waits for a reply, or scrapes terminal output.

The receiving agent does not need Cast installed. It reads the message as plain input.

## Help and examples

If the user enters `cast ?`, `cast?`, `$cast ?`, or `$cast?`, do not send any message. If you are inside a Rex session,
run `{"op":"list"}` to show open eligible agent panes first. If you are not in a Rex session, say so. Then display the
example table below.

| Example                                                      | Effect                                                                                      |
| ------------------------------------------------------------ | ------------------------------------------------------------------------------------------- |
| `cast ?`                                                     | List open agent panes in this Rex session and show these examples without sending anything. |
| `cast agy Why does cache invalidation race here?`            | Distill relevant session context and send the question to Antigravity CLI.                  |
| `cast Review HEAD and record findings in .local/doc/xray.md` | Send the request to the sole open agent pane.                                               |
| `cast codex .local/doc/hoff.md Continue from step 3.`        | Point Codex to a file with a short instruction.                                             |
| `cast block:00000000-... Short question.`                    | Target a specific pane by full Rex block ID when several panes match.                       |

Ordinary natural language works too. For example, "Ask Antigravity why this test fails" or "Tell Codex to continue from
`.local/doc/hoff.md`".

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

## Prepare the message

Write `text` in the user's conversation language, up to 32768 bytes. Newlines and tabs are allowed in `text`. Carriage
returns (`\r`), escape (`\x1b`), and other control characters are not allowed. Keep optional `path` to one line without
control characters, up to 512 bytes.

If the user's question or request depends on the current session, distill only the context that the receiving agent
needs and place it before the user's request. Separate observed facts from hypotheses using these sections:

1. Observed facts: include relevant file paths and line numbers, current Git or diff state, and exact error text or
   command output.
2. Approaches tried: state what you tried and what happened.
3. Open assumptions: note anything that is uncertain or not verified.
4. Request: keep the user's question or instruction intact without narrowing its scope.

If the request is self-contained, or if the user asks for fresh eyes without prior context, send the request directly
without adding session context.

If the request refers to a file or asks to create or update a project record, handle that file first and pass its path
in `path`. Use `quad` when the file is a Quad record. Do not copy a long file into `text`.

For single-line `text`, the helper formats the message as `[cast] <text>` or `[cast <path>] <text>`. For multi-line
`text`, it formats the message as `[cast]\n<text>` or `[cast <path>]\n<text>`.

```json
{
  "op": "send",
  "agent": "agy",
  "text": "Observed facts:\n- src/cache.ts:42 deletes keys before the async write completes.\n- Test output: AssertionError: expected \"fresh\" to equal \"stale\".\n\nApproaches tried:\n- Added a mutex around delete, but the read path still saw stale values.\n\nOpen assumptions:\n- The reader may cache a promise from before delete.\n\nRequest:\nWhy does cache invalidation race here?"
}
```

Pass optional `"path"` when you want to point the receiving agent to a file, for example `"path": ".local/doc/hoff.md"`.

## Send a message

1. If the target pane is unclear, run `{"op":"list"}` to inspect eligible agents in your Rex session.
2. Call `send` with `text`, optional `path`, and `agent` or `block`.
3. Handle the returned `status`:
   - `sent`: Stop and tell the user which agent and block received the message, along with the sent header or a brief
     summary. Include the full message when it is short. Do not poll or wait for a reply.
   - `choose`: Show the returned candidates and ask the user which full `block_id` to target. Repeat `send` with
     `block`.
   - `not_found` or `unavailable`: Tell the user that no matching agent pane is open in this session and working
     directory. Do not launch a new agent.
   - `busy`: Tell the user that the target reports `working`. Do not retry in a loop.
   - `not_ready`: Report the returned `state` and `reason` (for example `status_blocked`, `status_unknown`,
     `prompt_not_ready`, or `target_changed`).
   - `uncertain`: Tell the user that only part of the message may have been written, or that the message may remain
     unsubmitted. Do not send it again automatically.

## Limits

Cast relies on Rex process identity, program status, and terminal input mode (`echo` off, `canonical` off, bracketed
paste on). It writes the bracketed paste block first, pauses for 200 ms, and then writes Enter (`\r`) so terminal UI
composers finish processing multi-line input before submission. It cannot detect an unsubmitted draft typed by the user
in the target pane. A cast message never grants permission to edit files, run commands, or bypass approvals in either
terminal.
