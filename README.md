# Bike-share operations

A Power BI case study about a bike-share network in São Paulo and Rio de Janeiro. It answers two questions for the people who run it:

1. **Which stations need a truck now?** An empty station has no bike to rent, and a full one has no dock to return to.
2. **Which stations run empty or full at the same time every day?** Those can be fixed before they happen.

The first question needs current data and the second needs history. The semantic model therefore combines **DirectQuery** and **Import** in one composite model, and **Power Automate** runs the updates, including one from a button inside the report.

## Architecture

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/architecture-dark.png">
  <img alt="Architecture: CityBikes data is captured by GitHub Actions, loaded into Azure SQL and read by a Power BI composite model; Power Automate starts the load and refreshes the model" src="docs/images/architecture.png">
</picture>

| Layer | Service | Why |
|---|---|---|
| Source | [CityBikes API](https://citybik.es) | Free, no key, covers hundreds of networks |
| Capture and load | GitHub Actions and Python | Free for public repositories |
| Storage | Azure SQL Database, free offer | Supports DirectQuery at no cost within the monthly limit |
| Model and report | Power BI, saved as a project (PBIP) | The model is text, so changes can be reviewed |
| Automation | Power Automate, standard connectors only | Works with the free license |

## The report

**Live operations** shows the state of the last capture and where to send a truck first.

![Live operations page, São Paulo, capture of 28 December 2026](docs/images/live-operations.png)

**Demand patterns** shows the hours and stations that repeat the problem. The pictures use the first four days of captures, so the pattern is still an early one.

![Demand patterns page, São Paulo, four days of captures](docs/images/demand-patterns.png)

## What this case shows

| Topic | Result | Details |
|---|---|---|
| Composite model | The history visual went from 256 ms to 57 ms and stopped querying the database, while the live page still reads it directly | [Composite model](docs/composite-model.md) |
| Power Automate | One click in the report takes a new capture, loads it and refreshes the model | [Flows](docs/power-automate.md) |
| Metrics with an owner | Each number has one written definition that SQL and DAX follow | [Metrics](docs/metrics.md) |
| Low cost | Every service is on a free offer, apart from the Power BI license | [Refresh frequency](docs/refresh-frequency.md) |
| Reviewed changes | Each change is a pull request with tests and an automated review, and a person decides the merge | [Automated review](docs/automated-review.md) |


## Refresh frequency

The report is updated **once a week and on demand**. This is a test case built to run at minimum cost, and that schedule is a setting rather than a limit of the design. A client project would choose the frequency its decisions need. See [refresh frequency](docs/refresh-frequency.md) for the options and what each one costs.

## Publishing

This case is published from Power BI Desktop to a **single workspace**, which is enough to study DirectQuery and Power Automate. A project with separate builders and readers would work differently:

- Every change is tested in a development workspace and promoted by a deployment pipeline. Nothing is published straight to production.
- Readers get a Power BI app, not the workspace.
- Production has its own flows, because each flow refreshes one specific model, and its own database, because DirectQuery reads it live.

Deployment pipelines need a Fabric capacity or Premium Per User licenses.

## AI usage

João built the composite model and the flows. Claude, an AI assistant, prepared the data, wrote the DAX and the report pages, and reviewed the work. The [backlog](docs/backlog.md) shows who did each task.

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

## Run it

Capture the data. Python 3.13, no packages to install:

```
python ingest/collect.py --out data
python -m unittest discover -s tests
```

The *Load database* workflow applies the scripts in `sql/` and loads the files that are not in the database yet. Running it again adds nothing. It runs by hand or when Power Automate sends the `load` event, and it can take a new capture first. It has no schedule of its own.

## Data

Station data comes from the [CityBikes API](https://citybik.es), a free project that aggregates bike-share networks around the world. The maps show every station the API lists for the two networks. The networks themselves cover only part of each city.
