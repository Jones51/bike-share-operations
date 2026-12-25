# Automated review

Claude reviews each pull request and comments on it. The tests decide whether a change passes, the review advises, and Joao decides the merge.

| Question | Answer |
|---|---|
| When does it run? | When a pull request is opened, reopened or marked ready. Drafts and forks are skipped |
| How do I ask for another review? | Add the `claude-review` label. If it is already there, remove it and add it again |
| Which rules does it follow? | `CLAUDE.md` and `.claude/agents/reviewer.md`, read from `main` |
| What can it do? | Read the code and comment. It cannot push, and it is told not to approve |
| What does it cost? | Nothing extra. It uses the limits of the Claude subscription, and GitHub Actions is free for public repositories |

## Setup

1. Run `claude setup-token` on a computer with Claude Code. The token lasts one year.
2. Save it as the repository secret `CLAUDE_CODE_OAUTH_TOKEN`. Never put it in a file.

Without the secret, the workflow shows a warning and skips the review.

## Use it in another repository

Copy `.github/workflows/claude-review.yml`, write that project's own `CLAUDE.md` and `.claude/agents/reviewer.md`, create the label and add the secret.
