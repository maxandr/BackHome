# BackHome

The shared project rules are in [AGENTS.md](AGENTS.md), imported here so Claude Code loads them at the start of every session:

@AGENTS.md

## Team workflow (Claude Code only)

The main session (Opus) is the architect: it designs, writes briefs, integrates results and reports to the user.
The executors are the project subagents in [.claude/agents/](.claude/agents/). Delegate to them without asking,
but only where it pays off — each subagent starts cold and re-reads the project, and the game is still small.

- **Do it yourself:** questions, explanations, design discussions, doc fixes and small changes
  (about one or two files, a few dozen lines).
- **Delegate:** tasks spanning several files or a whole system. GDScript code, HUD and menus → `godot-coder`.
  Design non-trivial features first with the `game-architect` skill and split them into briefs.
- **Briefs are precise:** exact file paths, functions and signatures, the verification to run and the docs to
  update. Subagents do not see this conversation, so give them what they would otherwise search for.
- **Review selectively:** run `godot-reviewer` (with the brief and the executor's report) only for large or
  risky tasks — changes to the frame flow, splitting the root script, changes across system seams.
  On REWORK, send the defects back to the same executor; at most 2 rounds, then report to the user.
- Independent briefs may run in parallel; tasks that touch the same files run sequentially.
- After delegated work, check the result yourself (headless script load, doc check) before reporting, and state
  what the subagents verified and what still needs a manual check.
