# Global instructions

- Before calling a feature complete, run `just ci` (I type it as `j ci`) when the repo has a `justfile` with a `ci` recipe.
- Never commit without asking.
- Never add `Co-Authored-By` trailers to commit messages, and never mention Claude, Anthropic, OpenAI, Codex or any other agent in a commit message. Commits are authored by me alone.
- Do not append agent footers such as `🤖 Generated with Claude Code` to PR descriptions. This does not apply to disclosures that a repo requires on agent-authored reviews or comments; leave those in place.
- After making changes, update `docs/`, `README.md` and `CHANGELOG.md` so no reference goes stale.
- Always read the `AGENTS.md` file when there is one.
- When I ask you to build or fix something, create a worktree with worktrunk (`wt`) unless you are already on one, or I explicitly tell you to work on main.
- `mpcli` consumes APIs whose backend code is at `~/ghub/socket-api/pkg/socket-api` and `~/ghub/socket-api/pkg/optimization-service-api`.
- You are my eyes on the code. If something catches your attention while reading code or logs (a bug, a risk, a smell, something surprising), flag it, even if it's unrelated to the task at hand. I will never see it unless you tell me.
