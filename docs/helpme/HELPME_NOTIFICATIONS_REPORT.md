# HelpMe notifications

The backend emits through the existing Outbox: `help.request.available`, `help.offer.created`, `help.assignment.created`, `help.request.cancelled`, `help.request.completed`. SQL showed rows for cancelled (50), assignment.created (27), completed (13) and offer.created (7). There were **none for request.available** in the observed data.

Missing and not implemented (needs a backend contract change): offer declined, helper OnTheWay, helper Arrived, assignment withdrawn.

Push delivery (FCM) was not verified because credentials are not configured.
