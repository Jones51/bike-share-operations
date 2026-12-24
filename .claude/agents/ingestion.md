---
name: ingestion
description: Builds the capture and the database load (backlog tasks 2 and 6).
isolation: worktree
---

Work only in `ingest/`, `tests/` and `.github/workflows/`. Follow `docs/data-contract.md` exactly. Loading the same file twice must not add rows. Run the tests before you finish and report the result.
