# Metric definitions

What each number in the report means for the people who run the network. SQL, DAX measures, visuals and flows follow this file. A change here is a business decision, so Joao confirms it.

The [data contract](data-contract.md) defines the columns and the rules for *empty*, *full* and *critical*. This file uses those rules and does not repeat them.

## Live operations

Every metric on this page uses only the last capture of each city, unless it says otherwise.

| Metric | Definition | Common mistake |
|---|---|---|
| **Empty stations** | Number of stations that are empty | Counting captures instead of stations |
| **Full stations** | Number of stations that are full | |
| **Need action** | Number of stations that are empty or full. Also shown as a share of all stations in the city | Using *critical* instead, which also needs the capture before |
| **Critical stations** | Number of critical stations. Used by the alert | Using only the last capture |
| **Dock occupancy** | Total `bikes` ÷ (total `bikes` + total `free_docks`) | Averaging the percentage of each station |
| **Next option** | For an empty station, the distance to the nearest station with a bike. For a full one, to the nearest station with a free dock. Straight line, same city, shown in meters | Measuring to a station that has the same problem |
| **Priority** | Stations that need action, from the longest to the shortest *next option* | Ranking by station size or name |
| **Suggested move** | See below | |

`bikes + free_docks` is lower than the station's size when bikes or docks are broken. Occupancy therefore covers only what is in service.

### Suggested move

1. Go through the stations that need action in priority order.
2. The partner is the nearest station in the same city that is not empty or full and is at least 4 bikes away from half of its capacity, on the useful side: above half to give bikes, below half to receive them.
3. The quantity is half of the capacity of the station that needs action, or what the partner can give or receive before it reaches half, whichever is lower. Round down.
4. Each move changes the partner's balance before the next one is calculated.

Capacity is `bikes + free_docks`.

## Demand patterns

These metrics use the hourly captures from 05:00 to 23:00, Brazil time.

| Metric | Definition | Common mistake |
|---|---|---|
| **Share of stations empty** (or full) | For each capture, empty stations ÷ stations in that capture. Then the average of the captures in the weekday and hour | Grouping by the UTC hour or the UTC weekday |
| **Average hours empty per day** (or full) | For one station, the share of its captures that are empty in each of the 19 hours, added up. The result goes from 0 to 19 | Treating an hour without a capture as an hour without a problem |

An hour with no capture is missing data. It is left out of the average and never counted as zero.

## Acceptance examples

A change to a metric is correct only if it still gives these results.

| Case | Expected |
|---|---|
| São Paulo, capture of 2026-12-24 15:29 BRT: 240 stations, 25 empty, 11 full, 1,536 bikes, 4,061 bikes and docks | Need action 36 (15%), dock occupancy 38% |
| Rio de Janeiro, same time: 401 stations, 27 empty, 16 full, 2,528 bikes, 6,739 bikes and docks | Need action 43 (11%), dock occupancy 38% |
| Two stations: 1 bike and 1 free dock, 0 bikes and 18 free docks | Dock occupancy 5%, not 25% |
| A station empty in the last capture and normal in the one before | Counts in *need action*, not in *critical* |
| A capture at 2026-12-28 01:17 UTC | Sunday, 22:00 hour, not Monday |

## Open questions

Joao decides these. Until then, a change that depends on one of them must say which answer it assumes.

- Does a station that does not accept rentals or returns count as a station that needs action? On 2026-12-25 no station was in this state.
- How is a station with 0 bikes and 0 free docks classified? By the current rules it is empty and full at once, and it would be counted twice in the two cards. On 2026-12-25 there was none.
