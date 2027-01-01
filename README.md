# Waza

Waza is a collection of [Agent Skills](https://agentskills.io/) for working in software repositories. Each skill works
on its own.

| Skill                        | When to use it                                                                                                              | Example request                                                           |
| ---------------------------- | --------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------- |
| [Cast](skills/cast/SKILL.md) | Send a one-way, context-backed message or file pointer to another open agent in the same Rex session.                       | Ask Antigravity why this test fails.                                      |
| [Ishu](skills/ishu/SKILL.md) | Check a project's reporting rules and prepare a GitHub issue for your approval.                                             | Use Ishu to report this crash to the upstream repository.                 |
| [LFHS](skills/lfhs/SKILL.md) | Choose where to put local tools, build output, caches, and working files under `.local/`.                                   | Use LFHS to separate disposable test output from the logs I want to keep. |
| [Mint](skills/mint/SKILL.md) | Replace Git history with one commit or squash the commits after a release tag.                                              | Use Mint to plan a release that keeps the history through `v0.42.0`.      |
| [Quad](skills/quad/SKILL.md) | Find and maintain early ideas, review findings, plans, handoffs, specifications, and other project records across sessions. | Use Quad to check the open review findings against the current revision.  |

Ishu checks for duplicates and reads how maintainers handled similar reports. It uses the project's template when
available and shows you the draft in chat. It submits the issue with the [GitHub CLI](https://cli.github.com/) only
after you approve it. If you request a file or want to edit the draft by hand, Ishu creates `ISHU.md` and deletes it
when the task ends.

Mint requires an explicit request and your approval of the plan before it rewrites history or deletes releases. The
[git-mint](skills/mint/scripts/git-mint) script uses Git and Bash. A full reset requires Bash with `mapfile`.

Quad uses four-letter codes for project records. For example, `IDEA` captures an unsettled concept before it is ready
for `SPEC`. `XRAY` tracks review findings, and its performance variant `PERF` records benchmark results and performance
findings. `PLAN` orders implementation steps, and `HOFF` helps another agent resume work.

`VIEW` records visual decisions for the user interface. Like `DICT` (project terms) and `MEMO` (dated notes), it is a
permanent record with its own file by default. For a compact layout, use headings such as `## VIEW`, `## DICT`, or
`## MEMO` in `SPEC`. Quad uses a matching section only if the corresponding file does not exist.

## Send a one-way message with Cast

Cast sends a one-way message to another coding agent that is already open in your
[Rex](https://www.superlogical.com/rex/docs) session, on the same host, under the same account, and in the same working
directory. It never starts an agent, waits for a reply, keeps state or temporary files, runs Perl, or scrapes terminal
prompts. The receiving agent does not need Cast installed.

Cast recognizes `codex`, `claude`, `antigravity` (`agy`), `gemini`, and `opencode`. When a question or request depends
on the current session, the sending agent distills the relevant context and places it before the request as multi-line
input (up to 32768 bytes). When the request refers to a file or project record, including a Quad record, pass its path
instead of copying the file into the message. Write `cast ?` to list open agent panes and show usage examples without
sending anything.

| Example                                                      | Effect                                                                     |
| ------------------------------------------------------------ | -------------------------------------------------------------------------- |
| `cast ?`                                                     | List open agent panes and show examples.                                   |
| `cast agy Why does cache invalidation race here?`            | Distill relevant session context and send the question to Antigravity CLI. |
| `cast Review HEAD and record findings in .local/doc/xray.md` | Send the request to the sole open agent pane.                              |
| `cast codex .local/doc/hoff.md Continue from step 3.`        | Point Codex to a file with a short instruction.                            |
| `cast block:00000000-... Short question.`                    | Target a specific pane by full Rex block ID when several panes match.      |

The [Lua helper](skills/cast/scripts/cast.lua) runs with `rex do`. Run `rex do tests/cast.lua` from the repository root
to test it. The other skills do not require Rex.

## Install

Waza uses the [Agent Plugins](https://agent-plugins.org/) format. In a client that supports version 1.1, use
`https://github.com/elifba/waza` as the plugin source. The [manifest](plugin.json) is at the repository root.

### Ask an agent

> Install all skills from https://github.com/elifba/waza for Codex in the current project. Inspect the skills first. If
> any skill is already installed, stop before replacing it. Use the installation commands in the README. Make sure that
> Codex can discover all skills and report their paths. Leave my global configuration unchanged.

For a single skill, name it in the request and ask the agent to report only its path.

### Use the Skills CLI

With Node.js and npm available, run one of the following commands from your project root. The examples use the
[Skills CLI](https://github.com/vercel-labs/skills) and target Codex.

Install all Waza skills for this project.

```sh
npx skills add elifba/waza --agent codex --project --skill '*' --yes
```

To install one skill, run the command for that skill.

```sh
npx skills add elifba/waza --agent codex --project --skill cast --yes
npx skills add elifba/waza --agent codex --project --skill ishu --yes
npx skills add elifba/waza --agent codex --project --skill lfhs --yes
npx skills add elifba/waza --agent codex --project --skill mint --yes
npx skills add elifba/waza --agent codex --project --skill quad --yes
```

Replace `--project` with `--global` for a user-wide installation. To use another supported agent, replace `codex` with
its CLI identifier. Omit `--yes` to review the selection before installation.

Check the installed skills and their paths.

```sh
npx skills list --agent codex --project
```

For a global installation, use `--global` here too. Start a new agent session if the client loads skills at startup.

## License

[GNU Affero General Public License v3.0](LICENSE)
