# Model relationships

The keys for the Power BI model. Storage modes are in the [data contract](data-contract.md).

Every relationship filters from the dimension to the other table, in a single direction, one to many.

| From (one) | Key | To (many) |
|---|---|---|
| `dim_city` | `city_key` | `vw_station_now`, `fact_station_status`, `fact_station_hourly` |
| `dim_station` | `station_key` | `vw_station_now`, `fact_station_status`, `fact_station_hourly` |
| `dim_date` | `date_key` | `fact_station_status`, `fact_station_hourly` |
| `dim_hour` | `hour_key` | `fact_station_status`, `fact_station_hourly` |

## Watch for

- **`vw_station_now` and `dim_station`:** both have one row per station, so Power BI Desktop may suggest one to one, which filters in both directions. Change it to one to many, from the dimension to the view.
- **`dim_city` and `dim_station`:** leave them unrelated. Each other table already has its own `city_key`, and this relationship would create a second path between the same tables.
- **Hidden columns:** hide the keys in the facts and in the view. Use the columns of the dimensions in the visuals.
- **Referential integrity:** the database guarantees that every key exists, so *Assume referential integrity* is safe on the DirectQuery relationships.
- **Sorting:** sort `month_name` by `month_number` and `weekday_name` by `weekday_number`.
