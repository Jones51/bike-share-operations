# Backlog

Joao builds everything that involves DirectQuery, the composite model and Power Automate. Claude prepares the data and the report pages, and reviews.

| # | Wave | Task | Owner | Depends on | Done when |
|---|---|---|---|---|---|
| 1 | 0. Foundation | Repository, agent rules, data contract | Claude | | The base is on `main` |
| 2 | 0. Foundation | Hourly capture to files | Claude | 1 | 24 hours of files with no failure |
| 3 | 0. Foundation | Create the free Azure SQL database, set to pause at the limit, and let GitHub reach it | Joao | 1 | A test query runs from GitHub Actions |
| 4 | 0. Foundation | **Risk check:** one DirectQuery table in Desktop, published | Joao | 3 | The visual opens in the browser, also after a database pause |
| 5 | 1. Data | Tables, keys, indexes and dimensions | Claude | 1 | The scripts run twice without errors |
| 6 | 1. Data | Load the files into the database | Claude | 1 | Loading a file twice adds no rows |
| 7 | 1. Data | Model views and the critical station rule | Claude | 5 | Each model table has one source object |
| 8 | 2. Model | Connect the tables and set DirectQuery, Import and Dual | Joao | 4, 7 | No limited relationships |
| 9 | 2. Model | Measures, and the generated SQL with and without Dual | Joao | 8 | The comparison is in the README |
| 10 | 2. Model | Build the two report pages from the approved mockup | Claude | 9 | Both questions are answered on screen |
| 11 | 3. Automation | Flow 1: weekly update (load, then model refresh) | Joao | 6, 8 | One scheduled run ends with new data |
| 12 | 3. Automation | Flow 2: *Refresh now* button | Joao | 10, 11 | A click brings a new capture time to the report |
| 13 | 3. Automation | Flow 3: critical station alert after each update | Joao | 11 | The alert lists the right stations |
| 14 | 3. Automation | Flow 4: *Open work order* button | Joao | 10 | The issue lists the filtered stations |
| 15 | 4. Portfolio | Review of model, measures and flows | Claude | 11 to 14 | Findings solved |
| 16 | 4. Portfolio | Final README and a short video | Claude and Joao | 15 | Published before the Power BI trial ends, around 2027-02-14 |
