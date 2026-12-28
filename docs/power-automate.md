# Power Automate flows

Three flows run the updates. They use only standard connectors, so the free license is enough.

| Flow | Starts | Steps |
|---|---|---|
| **Hourly capture** | Every hour, 05:00 to 23:00 BRT | Sends the `capture` event to GitHub, which saves the state of the stations as files |
| **Weekly update** | Monday, 06:00 BRT | Sends the `load` event, waits, refreshes the model, and sends an email if a step fails |
| **Refresh now** | A button in the report | The same steps, with a new capture before the load |

![Weekly update flow after a successful run](images/flow-weekly-update.png)

![Hourly capture flow](images/flow-hourly-capture.png)

GitHub does not tell the flow when the load ends, so the flow waits a fixed time. A load takes about half a minute, or about one minute with a new capture.

## Refresh now

The button is the Power Automate visual, inside the report page. In the test of 2026-12-28, one click took a new capture at 20:22, the load ended at 20:23 and the flow ended after five minutes. The page showed the new capture time after a refresh of the visuals.

The person who clicks needs permission to run the flow. The visual does not work in a report published to the web.

## Limits to know

- The failure email covers the steps of the flow. An error inside the GitHub load, or during the model refresh, appears only in the history of each service.
- On shared capacity, the model accepts eight scheduled refreshes a day, and refreshes requested by a flow count too.

## Left out

The plan had two more flows: an alert for critical stations and a button that opens a work order. They would repeat the two patterns above, a flow that follows an update and a flow that starts from the report, so they were left out.
