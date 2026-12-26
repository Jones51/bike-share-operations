# Context for agents

Power BI portfolio case by Joao for an international audience. Read `docs/data-contract.md` and your task in `docs/backlog.md` before you start.

## Language
- Everything in this repository is in English: names, measures, visuals, comments, documents, commits and issues.
- Talk to Joao in Portuguese.

## Division of work
- Joao builds the DirectQuery and composite model setup and the Power Automate flows, to learn them. Explain and review these, and do not build them for him.
- Claude builds ingestion, SQL and report pages.

## Working in parallel
- One task, one worktree, one branch, one pull request.
- Stay in the folders your agent file lists. A contract change goes in its own pull request.
- Do not edit `powerbi/` while Joao has the project open in Power BI Desktop.
- Joao approves every merge.

## Cost
- The project must stay free. Do not add a paid service or raise a schedule without asking Joao.
- Close database connections when you finish. An open connection stops the free database from pausing and uses its allowance.

## Conventions
- Metrics: `docs/metrics.md` says what each number means. Define a new metric there before you build it.
- Database: `snake_case`, schemas `stg`, `core` and `gold`, `dim_` singular, `fact_` for events, `vw_` for views. SQL scripts are numbered and can be run again safely.
- No secret goes in a file. Use GitHub secrets.
- Tests: `python -m unittest discover -s tests`.
