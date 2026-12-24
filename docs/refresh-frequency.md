# Refresh frequency

**Decision (2026-12-24):** the report is updated once a week and on demand.

This is a test case and its goal is to prove that the update works from end to end at minimum cost. The frequency can be changed to fit the needs of a client project without changing the design.

## What runs when

| Step | Frequency | Wakes the database? |
|---|---|---|
| Save station snapshots as files | Hourly, 05:00 to 23:00 BRT | No |
| Load the files, refresh the model, check for critical stations | Weekly, Monday 06:00 BRT | Yes |
| Capture now, load, refresh and check | On demand, with the *Refresh now* button | Yes |

The files exist because the API only returns the current state. Without them, a weekly update would add one moment per week, and the *Demand patterns* page could not compare hours or weekdays. Each weekly load brings in all the hourly files saved since the last one.

Between updates, DirectQuery shows the state at the last load. The report always displays the time of the last capture.

## Why not more often

The Azure SQL free offer gives each database 100,000 vCore seconds a month. At the minimum of 0.5 vCore, that is about 55 hours online. The database pauses only after 15 idle minutes, so even a short load keeps it online for at least that long.

| Load frequency | Estimated hours online per month | Fits the free offer? |
|---|---|---|
| Weekly | 1.5 | Yes, about 54 hours left for development and demos |
| Daily | 10 | Yes |
| Hourly, 19 times a day | about 190 | No |
| Every 15 minutes, all day | 720 (never pauses) | No |

The estimates assume 20 minutes online per load and will be compared with the measured use.

## How to change it

| Need | Change |
|---|---|
| Daily or a few times a day | The recurrence of the update flow. Check the free allowance and the limit of 8 model refreshes a day on shared capacity |
| Hourly or near real time | Also move the database to a paid tier that stays online |
| Pages that update by themselves | Turn on automatic page refresh. The minimum is 30 minutes on shared capacity and lower on dedicated capacity |

## Sources

- [Azure SQL Database free offer](https://learn.microsoft.com/azure/azure-sql/database/free-offer)
- [Data refresh in Power BI](https://learn.microsoft.com/power-bi/connect-data/refresh-data)
- [Automatic page refresh](https://learn.microsoft.com/power-bi/create-reports/desktop-automatic-page-refresh)
