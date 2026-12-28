# Bike-share operations

A Power BI case about a bike-share network in São Paulo and Rio de Janeiro. It answers two questions for the people who run it:

1. **Which stations need a truck now?** An empty station has no bike to rent, and a full one has no dock to return to.
2. **Which stations run empty or full at the same time every day?** Those can be fixed before they happen.

The first question needs current data and the second needs history. The semantic model therefore combines **DirectQuery** and **Import** in one composite model, and **Power Automate** runs the updates, including one from a button inside the report.

## The report

**Live operations** shows the state of the last capture and where to send a truck first.

![Live operations page, São Paulo, capture of 28 December 2026](docs/images/live-operations.png)

**Demand patterns** shows the hours and stations that repeat the problem. The pictures use the first four days of captures, so the pattern is still an early one.

![Demand patterns page, São Paulo, four days of captures](docs/images/demand-patterns.png)

## Architecture

```mermaid
flowchart LR
    api[CityBikes API] --> actions[GitHub Actions<br>Python]
    actions -->|hourly files| files[data branch]
    files -->|weekly or on demand| sql[(Azure SQL<br>free offer)]
    sql -->|DirectQuery: now| model[Composite model]
    sql -->|Import: history| model
    model --> report[Power BI report]
    report -->|Refresh now button| flows[Power Automate]
    flows -->|starts the load| actions
    flows -->|refreshes| model
```

| Layer | Service | Why |
|---|---|---|
| Source | [CityBikes API](https://citybik.es) | Free, no key, covers hundreds of networks |
| Capture and load | GitHub Actions and Python | Free for public repositories |
| Storage | Azure SQL Database, free offer | Supports DirectQuery at no cost within the monthly limit |
| Model and report | Power BI, saved as a project (PBIP) | The model is text, so changes can be reviewed |
| Automation | Power Automate, standard connectors only | Works with the free license |

## What this case shows

| Topic | Result | Details |
|---|---|---|
| Composite model | The history visual went from 256 ms to 57 ms and stopped querying the database, while the live page still reads it directly | [Composite model](docs/composite-model.md) |
| Power Automate | One click in the report takes a new capture, loads it and refreshes the model | [Flows](docs/power-automate.md) |
| Metrics with an owner | Each number has one written definition that SQL and DAX follow | [Metrics](docs/metrics.md) |
| Low cost | Every service is on a free offer, apart from the Power BI license | [Refresh frequency](docs/refresh-frequency.md) |
| Reviewed changes | Each change is a pull request with tests and an automated review, and a person decides the merge | [Automated review](docs/automated-review.md) |

Joao built the composite model and the flows. Claude, an AI assistant, prepared the data, wrote the DAX and the report pages, and reviewed the work. The [backlog](docs/backlog.md) shows who did each task.

## Refresh frequency

The report is updated **once a week and on demand**. This is a test case built to run at minimum cost, and that schedule is a setting rather than a limit of the design. A client project would choose the frequency its decisions need. See [refresh frequency](docs/refresh-frequency.md) for the options and what each one costs.

## Publishing: this case and a real project

This is a study case about DirectQuery and Power Automate inside Power BI, so the report is published from Power BI Desktop to a **single workspace**. A real project would separate the people who build from the people who read:

```mermaid
flowchart LR
    desktop[Power BI Desktop] --> dev[Development workspace]
    dev --> pipeline[Deployment pipeline]
    pipeline --> prod[Production workspace]
    prod --> app[Power BI app]
    app --> readers[Readers]
```

- Every change is tested in development and promoted by the pipeline. Nothing is published straight to production.
- Readers get the app, not the workspace.
- Production has its own flows, because each flow refreshes one specific model, and its own database, because DirectQuery reads it live.

Deployment pipelines need a Fabric capacity or Premium Per User licenses.

## Repository layout

| Folder | Content |
|---|---|
| `ingest/` | Python that captures and loads the data |
| `sql/` | Tables, views and procedures |
| `setup/` | Scripts that give GitHub access to the database |
| `powerbi/` | Power BI project |
| `docs/` | Backlog, definitions, decisions and results |
| `tests/` | Automated tests |

Captured files live in the separate `data` branch, so they do not mix with the code.

## Run the capture

Python 3.13, no packages to install:

```
python ingest/collect.py --out data
python -m unittest discover -s tests
```

## Load the database

The *Load database* workflow applies the scripts in `sql/` and loads the files that are not in the database yet. Running it again adds nothing. It runs by hand or when Power Automate sends the `load` event, and it can take a new capture first. It has no schedule of its own.

## Data source

Station data comes from the [CityBikes API](https://citybik.es), a free project that aggregates bike-share networks around the world. The maps show every station the API lists for the two networks. The networks themselves cover only part of each city.
