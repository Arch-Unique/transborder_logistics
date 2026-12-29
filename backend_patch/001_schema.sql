-- Run ONCE on the production database, after a backup.
-- New columns for per-facility commodities, receiver email and email de-duplication.
ALTER TABLE deliveries
  ADD COLUMN receiveremail      VARCHAR(256) NULL AFTER receiverphone,
  ADD COLUMN stopitems          JSON         NULL AFTER stops,
  ADD COLUMN notifiedcreatedat   TIMESTAMP   NULL,
  ADD COLUMN notifiedcompletedat TIMESTAMP   NULL;

-- Same change for drizzle: add these to `deliveries` in schema.js
--   receiveremail: t.varchar({ length: 256 }),
--   stopitems: t.json(),
--   notifiedcreatedat: t.timestamp({ mode: "string" }),
--   notifiedcompletedat: t.timestamp({ mode: "string" }),
