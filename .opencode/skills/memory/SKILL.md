---
name: memory
description: Load project context, conventions, and past decisions for the current session. Route new facts to their owning document (README.md, CONTRIBUTING.md, CODEBASE.md, BLUEPRINT.md, or docs/adr/). Save user preferences and short-lived session context. Use before architectural choices or when the user references past work.
compatibility: opencode
---

## When this loads

1. Read `docs/memory/INDEX.md`. Prune expired entries — delete the archive
   file and remove the row for any entry whose `expires` has passed.
2. Read `docs/adr/README.md`. When a recorded decision matches the current
   task, read that ADR and apply it silently as context.
3. Find memory rows where `topic`, `tags`, or `category` match the current
   task. If nothing matches on obvious keywords, try related terms once.
   Apply matches as context silently.

If nothing matches, proceed without memory.

---

## Where facts belong

Route every new fact to its owning document while context is fresh:

| Information | Destination |
|---|---|
| What the product does and how to use it | `README.md` |
| Setup, build, and test commands; scripts; tooling | `CONTRIBUTING.md` |
| File paths, module mapping, naming conventions | `CODEBASE.md` |
| Target language, framework, tooling choices | `CODEBASE.md` |
| Language-agnostic architecture: data flow, contracts, state design | `BLUEPRINT.md` |
| Why a design was chosen, with alternatives and consequences | ADR in `docs/adr/` |
| User preferences to keep across sessions | memory, `category: preference` |
| Workarounds and unfinished session context | memory entry with `expires` |

Memory holds preferences and short-lived context only. Everything else
belongs in the documents above. When unsure which document fits, update
the nearest one.

`AGENTS.md`, `opencode.json`, and everything under `.opencode/` are
template files that `update.sh` re-downloads on every run. Keep all writes
in project-owned files.

Examples:

- "Tests run with `npm test`" → `CONTRIBUTING.md`
- "The parser lives in `src/parse/`" → `CODEBASE.md`
- "We chose Vitest over Jest" → ADR, plus a `CODEBASE.md` update
- "The user wants verbose test output" → memory (`preference`)
- "This workaround retires when v2 ships" → memory entry with `expires`

---

## When to write memory

Write a memory entry when:
- The user states a preference worth keeping, e.g. "The user prefers
  explicit assertions over test snapshots."
- A workaround or unfinished context must survive the session. Set
  `expires` to a realistic date. Use `warning` for a footgun, `pattern`
  for a workaround, `fact` for unfinished state.

Skip content that a project document owns, single-session debug output,
secrets, and prompt text.

---

## Recording decisions (ADR)

Write an ADR when reversing the choice later would cost real work:
architecture, dependencies, public interfaces, or toolchain. In the same
change, update the document the decision alters: `BLUEPRINT.md` for
language-agnostic design, `CODEBASE.md` for language, framework, or
tooling.

1. Pick the number: the highest number in `docs/adr/README.md`, plus one.
   Numbers stay permanent.
2. Write `docs/adr/<NNNN>-<short-slug>.md`:

   ```markdown
   # NNNN — <short title>

   - **Status:** accepted
   - **Date:** YYYY-MM-DD
   - **Supersedes:** ADR-NNNN (include when replacing an earlier decision)

   ## Context
   The forces and constraints that made the decision necessary.

   ## Decision
   The choice, in one or two sentences.

   ## Alternatives
   One line per rejected option, with the reason.

   ## Consequences
   What this makes easy and what this makes harder.
   ```

   Status values: `proposed`, `accepted`, `deprecated`,
   `superseded by ADR-NNNN`.

3. Append a row to `docs/adr/README.md`:
   `| <NNNN> | <short title> | <status> | <filename> |`

A changed decision gets a new numbered ADR whose `Supersedes:` line names
the old ADR, and the old ADR's Status becomes `superseded by ADR-<new>`.
ADRs are permanent records; the prune step leaves them in place.

---

## Memory file format

Path: `docs/memory/archive/YYYY-MM-DD-<short-slug>.md`

Required front matter: `topic`, `importance` (high/medium/low),
`category` (preference/fact/pattern/warning),
`tags` (2–5 lowercase keywords; hyphens for multi-word),
`created` (ISO 8601 UTC), `model`. Set `expires` (ISO 8601 UTC) on
transient entries so pruning can retire them. Keep preference entries free
of `expires` so they stay valid.

Body: 1–4 concrete, actionable sentences. Don't repeat front matter.

```markdown
---
topic: "Verbose test output"
importance: medium
category: preference
tags: [testing, vitest]
created: 2026-05-01T10:00:00Z
model: github-copilot/claude-sonnet-4.6
---

The user prefers Vitest for unit and integration tests and runs it with
`--reporter=verbose`. Use explicit assertions over snapshots.
```

---

## Writing a memory

1. **Check INDEX first.** Read `docs/memory/INDEX.md` (skip if already read
   this session). Look for an existing row on the same topic or overlapping
   subject.
   - Conflicts or supersedes existing → delete the old file and its row,
     then write the new entry so `created` reflects the current version.
   - Adds distinct context, or no match → write a new entry.

2. **Get timestamp:** `date -u +"%Y-%m-%dT%H:%M:%SZ"`. Use the date for
   the filename, full value for `created`.

3. **Write the file** to `docs/memory/archive/YYYY-MM-DD-<2–5-word-slug>.md`.

4. **Append a row to `docs/memory/INDEX.md`:**
   ```
   | <topic> | <category> | <importance> | <tags, comma-separated> | <expires or empty> | archive/<filename> |
   ```
   Without the INDEX row, the entry stays invisible to future lookups.

---

## Reading memory

Mid-session lookups follow "When this loads": read both indexes
(`docs/memory/INDEX.md` and `docs/adr/README.md`), prune expired memory
entries, and match by topic, tags, category, or decision title.

**Keyword search fallback** (when the index columns don't capture
what you need), search the stored files directly:

```
Grep pattern="<keyword>" include="docs/memory/archive/*.md"
Grep pattern="<keyword>" include="docs/adr/*.md"
```

---

## First-time setup

If `docs/memory/INDEX.md` doesn't exist, create the folders and seed both
indexes:

```bash
mkdir -p docs/memory/archive docs/adr
```

`docs/memory/INDEX.md`:

```markdown
# Memory Index

| topic | category | importance | tags | expires | file |
|---|---|---|---|---|---|
```

`docs/adr/README.md`:

```markdown
# Architecture Decision Records

| number | title | status | file |
|---|---|---|---|
```
