# Composite model

The two questions of the report need different storage, so the model uses all three modes.

| Table | Mode | Why |
|---|---|---|
| `vw_station_now`, `fact_station_status` | DirectQuery | The live page must show the last load without waiting for a model refresh |
| `fact_station_hourly` | Import | History only grows and changes once per load, and its page compares many hours |
| `dim_station`, `dim_city`, `dim_date`, `dim_hour` | Dual | They filter both kinds of fact table. Dual acts as Import or as DirectQuery, depending on the query |

All ten relationships are one-to-many, filter in one direction and rely on referential integrity. That lets Power BI use an inner join in the SQL it generates.

## What the storage modes changed

The same visual, empty captures by city and hour, was measured with Performance Analyzer in Power BI Desktop before and after the change.

| Step | All tables in DirectQuery | History in Import, dimensions in Dual |
|---|---|---|
| Whole visual | 256 ms | 57 ms |
| DAX query | 141 ms | 4 ms |
| Query sent to Azure SQL | 133 ms | None |

These are single runs of a small visual with nine rows, with the database already awake. A query that finds the database paused also waits for it to start, so avoiding the query matters more than the 133 ms suggest.

Before the change, each interaction sent this kind of query to the database (shortened):

```sql
SELECT f.hour_key, f.city_key, c.city_name, h.hour_label, SUM(CAST(f.empty_captures AS BIGINT))
FROM gold.fact_station_hourly AS f
INNER JOIN gold.dim_city AS c ON f.city_key = c.city_key
INNER JOIN gold.dim_hour AS h ON f.hour_key = h.hour_key
GROUP BY f.hour_key, f.city_key, c.city_name, h.hour_label
```

After it, the same visual is answered from memory.

## Lessons

- **A model with only DirectQuery tables cannot be refreshed by Power Automate.** The Power BI connector answered "This API can only be called on a Model-based dataset". The composite model has imported data and accepts the refresh.
- **Dual tables can lose rows because of a trailing space.** Power BI memory removes the space and SQL Server returns it, so the two names do not match. Three stations disappeared from a visual that mixed Dual and DirectQuery. The load now removes the outer spaces.
