# Backend changes for the 1 Jan release (Arch-Unique)

The Flutter app already sends everything below. `stops` is unchanged (still a flat list of facility
names), so the driver flow, VAR and filters are untouched. Per-facility commodities travel in a new
`stopitems` field, index-aligned with `stops`:

    "stopitems": [ [ {"type":"Cement","invoiceNo":"INV-1"}, {"type":"Iron Rods","invoiceNo":"INV-2"} ],
                   [ {"type":"Cement","invoiceNo":"INV-3"} ] ]

`commoditytype` and `invoiceno` are still sent as comma-joined summaries, so exports and old data keep working.

Deploy the backend BEFORE releasing the app build.

## 1. Database  (`001_schema.sql`)
Adds `receiveremail`, `stopitems`, `notifiedcreatedat`, `notifiedcompletedat` to `deliveries`.
Mirror them in `drizzle/schema.js` (lines are in the SQL file).

## 2. Save the new fields
In the create and update delivery handlers, persist `receiveremail` and `stopitems`.
Store `stopitems` exactly the way `stops` is stored today (the app reads both as JSON).
On update an empty `receiveremail` should clear the column.

## 3. Commodity type list  (`appinfo_routes.js`)
App calls `GET/POST /utils/appinfo` and `DELETE /utils/appinfo/:id`. If the generic CRUD that serves
`/utils/location` already covers `appinfos`, you need nothing. Otherwise mount the file.
If this is missing the app still works: it falls back to the six standard types and says so in
"Manage commodity types".

## 4. Resend emails  (`mailer.js`)
1. Create the Resend account, add and verify the sending domain (DNS records on the domain you will send from).
2. `bun add resend`, set `RESEND_API_KEY`, `MAIL_FROM`.
3. Wire two calls (do not await them in the request path, a mail failure must never fail a trip):

       const notifier = createNotifier({ db, deliveries, eq });
       // after the delivery is inserted, with the saved row (needs its id):
       notifier.notifyCreated(row).catch(console.error);
       // after the driver route updates stopsdate, with the re-selected row:
       notifier.notifyCompleted(row).catch(console.error);

Each email is sent once per order (tracked in the two `notified*` columns).

## 5. Go-live data reset  (`002_go_live_reset.sql`)
Backup first. Keeps locations, states, appinfos and admins.
