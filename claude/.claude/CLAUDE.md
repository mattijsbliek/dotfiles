# CLAUDE.md

@~/.config/agents/AGENTS.md

Everything above is shared with the other agents (see `agents/` in the dotfiles repo). What
follows is Claude Code-only: it refers to tools, hooks and models other agents don't have.

## Finding code
**LSP first** on any file type with a server running — `workspaceSymbol` and `goToDefinition`
are exact and cheap, while reading files to locate a symbol is a guess. Servers are installed
for TypeScript/JavaScript, PHP and Java; everything else (YAML, JSON, Bash, SQL, Markdown) has
none, so don't try. If LSP reports no server configured, fall back to grep instead of retrying.

Before renaming a symbol or changing a signature, `findReferences` for the call sites. After
editing, check LSP diagnostics and fix type errors and missing imports before moving on.

## Token discipline
Delegate read-heavy exploration to subagents. An inline sweep of greps and reads bloats the
main context for the rest of the session; a subagent returns a summary and its tokens die with
it. If you expect a Bash/Grep/Read to exceed ~20 KB, hand it over and ask for the answer, not
the bytes — files over ~500 lines, unscoped `grep -r`, `git log`/`git diff` over a range, and
CI logs are all reliably over that line.

Inline is still right when you need the content verbatim to edit it, when the output is the
thing I asked to see, or when it's a one-line check off a big source (`| tail -5`, `jq` one field).

Pick the cheapest model that can do the job: haiku to grep, read and collect; sonnet to
summarise or verify against a stated spec; opus for genuinely hard reasoning. Between two
plausible tiers, try the cheaper one first — re-running costs less than never having tried.

## Writing code
Never edit anything under `~/.claude/plugins/` — those are marketplace copies, overwritten on
the next update. Change the source repo instead.

@RTK.md
