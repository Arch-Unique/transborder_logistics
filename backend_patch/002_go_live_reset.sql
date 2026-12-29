-- GO-LIVE RESET. Removes all test trips, VAR reports, vehicles and non-admin users.
-- KEEPS: locations, statelocations, appinfos, and every user whose role = 'admin'.
-- 1) Take a backup first:  mysqldump --single-transaction <db> > tbl_before_reset.sql
-- 2) Run the SELECT at the bottom first and check the admin list is what you expect.
START TRANSACTION;

DELETE FROM var_reports;                 -- references deliveries, users, vehicles
DELETE FROM deliveries;                  -- references users, vehicles
DELETE FROM vehicles;
DELETE FROM users WHERE role <> 'admin';

-- Review, then COMMIT (or ROLLBACK if anything looks wrong).
SELECT 'users left' AS what, COUNT(*) AS n FROM users
UNION ALL SELECT 'deliveries', COUNT(*) FROM deliveries
UNION ALL SELECT 'vehicles', COUNT(*) FROM vehicles
UNION ALL SELECT 'var_reports', COUNT(*) FROM var_reports
UNION ALL SELECT 'locations kept', COUNT(*) FROM locations
UNION ALL SELECT 'appinfos kept', COUNT(*) FROM appinfos;
-- COMMIT;
