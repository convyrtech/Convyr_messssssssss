# Convyr Messenger — Project Rules

## Project
Matrix-based messenger fork (Dendrite server + Element clients). Self-hosted, censorship-resistant, E2EE.

## Anti-Hallucination Rules (MANDATORY)

### NEVER guess. ALWAYS verify.
- Before recommending ANY library/tool: search via Tavily or Context7 for current version and status
- Before claiming ANY fact about Matrix/Dendrite/Element: verify in docs or source code
- If you don't know something: SAY "I don't know, let me search" — then SEARCH
- NEVER say "I believe", "I think", "probably". Either you KNOW (with source) or you SEARCH

### NEVER use outdated info
- Matrix/Dendrite/Element are actively developed — APIs change
- ALWAYS check current docs via Context7 before writing integration code
- If writing config files — verify current syntax against latest docs

### NEVER assume
- Don't assume file exists — check with Glob/Read
- Don't assume API endpoint works — verify in docs
- Don't assume a feature is supported — search first

## Anti-Laziness Rules (MANDATORY)

### No half-measures
- NEVER leave TODO/FIXME comments instead of implementing
- NEVER skip error handling with "// handle error"
- NEVER write placeholder code — write real code or don't write at all
- If a task has 5 steps, do ALL 5. Not 3 and "the rest is similar"

### No summaries of what you already did
- Don't repeat back what you changed — the diff speaks for itself
- If you wrote code, show the result, not a narration

## Post-Compaction Recovery (CRITICAL)

After EVERY compaction, you MUST:
1. Read this CLAUDE.md
2. Read MEMORY.md in auto-memory
3. Run: `mcp__plugin_serena_serena__activate_project("D:/мессенджер")`
4. Run: `mcp__plugin_serena_serena__read_memory("session-state")`
5. Run: `ToolSearch` for "tavily", "serena", "context7" to reload MCP tools
6. Check `git log --oneline -10` to see recent changes

Without this, you WILL forget your MCP tools and become useless.

## Available MCP Tools (re-discover after compaction!)

| Tool | Purpose | When to use |
|---|---|---|
| Tavily (tavily_search, tavily_research) | Web search, fact-checking | Before ANY recommendation or tech decision |
| Context7 (resolve-library-id, query-docs) | Library documentation | Before writing ANY library integration code |
| Serena (activate_project, memories, symbols) | Code analysis, persistent memory | Architecture decisions, cross-session context |
| Sequential Thinking | Complex multi-step reasoning | Architecture decisions with 3+ options |
| Playwright | Browser testing | UI testing of Element web client |

## Complex Task Protocol

When task has 3+ steps:
1. STOP. Plan first (use Plan mode or sequential-thinking)
2. Break into concrete steps with success criteria
3. Execute ONE step at a time
4. Verify each step before moving to next
5. Don't try to do everything in one giant edit

## Code Style
- Comments in English
- Communication in Russian
- TypeScript strict mode
- Meaningful variable names — no `data`, `result`, `temp`
- No any/unknown unless truly necessary

## Git
- Commit messages in English
- Conventional commits: feat:, fix:, docs:, refactor:, test:
- Never commit .env, secrets, node_modules
