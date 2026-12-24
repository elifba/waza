# Waza

Waza is a collection of [Agent Skills](https://agentskills.io/) for working in software repositories. Each skill works
on its own.

| Skill                        | When to use it                                                                                                 | Example request                                                           |
| ---------------------------- | -------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------- |
| [Cast](skills/cast/SKILL.md) | Send a one-way message or Quad record pointer to another open agent in the same Rex session.                   | Send a handoff pointer to Claude.                                         |
| [LFHS](skills/lfhs/SKILL.md) | Choose where to put local tools, build output, caches, and working files under `.local/`.                      | Use LFHS to separate disposable test output from the logs I want to keep. |
| [Mint](skills/mint/SKILL.md) | Replace Git history with one commit or squash the commits after a release tag.                                 | Use Mint to plan a release that keeps the history through `v0.42.0`.      |
| [Quad](skills/quad/SKILL.md) | Find and maintain review findings, plans, handoffs, specifications, and other project records across sessions. | Use Quad to check the open review findings against the current revision.  |

Mint requires an explicit request and your approval of the plan before it rewrites history or deletes releases. The
[git-mint](skills/mint/scripts/git-mint) script uses Git and Bash. A full reset requires Bash with `mapfile`.

Quad uses four-letter codes for project records. For example, `XRAY` tracks review findings. Its performance variant
`PERF` records benchmark results and performance findings. `PLAN` orders implementation steps, and `HOFF` helps another
agent resume work.

## Send a one-way message with Cast

Cast sends one single-line message to another coding agent that is already open in your
[Rex](https://www.superlogical.com/rex/docs) session, on the same host, under the same account, and in the same working
directory. It never starts an agent, waits for a reply, keeps state files, runs Perl, or scrapes terminal prompts. The
receiving agent does not need Cast installed.

Cast recognizes `codex`, `claude`, `antigravity` (`agy`), `gemini`, and `opencode`. Message types are `note`, `xray`,
`perf`, `plan`, `hoff`, `spec`, `todo`, and `memo`. Write `cast ?` to list open agent panes and show usage examples
without sending anything.

| Example                                                        | Effect                                                                    |
| -------------------------------------------------------------- | ------------------------------------------------------------------------- |
| `cast ?`                                                       | List open agent panes and show examples.                                  |
| `cast claude Check whether the lock file should stay ignored.` | Send a plain `note` to Claude.                                            |
| `cast claude xray HEAD`                                        | Ask Claude to review `HEAD` and write findings with Quad.                 |
| `cast codex perf .local/doc/perf.md`                           | Point Codex to updated benchmark results.                                 |
| `cast claude plan .local/doc/plan.md`                          | Point Claude to the current implementation plan.                          |
| `cast codex hoff`                                              | Update `.local/doc/hoff.md` with Quad first, then send a handoff pointer. |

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
