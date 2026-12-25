-- 05_transactions.sql: R9, complete a scheduled visit, Pet owner app, PostgreSQL 18
-- Run after 01_schema.sql and 02_data.sql (psql only, because of \set).
--
-- To run it: Get-Content database\05_transactions.sql -Raw | docker compose exec -T db psql -U petapp -d petowner_course -v ON_ERROR_STOP=1
--
-- Operation: record a vet visit that completes a care plan. Two changes that must
-- happen together: the plan's last_given_date moves forward and the visit is
-- inserted.
--
-- Failure demonstration: set place_id to 8 (a store) below and run again on fresh
-- data. The UPDATE succeeds, the INSERT breaks vet_visit_place_fk (R10), psql
-- stops before COMMIT and PostgreSQL rolls the UPDATE back.
--
-- Reset: a successful run changes the data. Run 02_data.sql again afterwards.
-- Limitation: the script does not reject a visit date in the future.

-- ------------------------------------------------------------ input values
\set pet_id     1
\set plan_id    2
\set place_id   1
\set visit_date '2026-12-20'
\set reason     'Flea and tick treatment'
\set cost       30.00

-- ------------------------------------------------------------------ before
SELECT plan_id, title, last_given_date, next_due
FROM plan_schedule
WHERE plan_id = :plan_id;

SELECT count(*) AS visits_before FROM vet_visit;

-- ------------------------------------------------------------- transaction
BEGIN;

-- 1. Move the last-given date forward, never backward. The row stays locked
--    until COMMIT, so a second completion of the same plan waits for this one.
UPDATE care_plan
SET last_given_date = GREATEST(last_given_date, DATE :'visit_date')
WHERE id = :plan_id
  AND pet_id = :pet_id;

-- 2. Record the visit and link it to the plan. place_type takes its default
--    'VET'; the foreign keys check R10 (a vet) and R11 (the pet's own plan).
INSERT INTO vet_visit (pet_id, visit_date, reason, cost, place_id, care_plan_id)
VALUES (:pet_id, :'visit_date', :'reason', :cost, :place_id, :plan_id);

COMMIT;

-- ------------------------------------------------------------------- after
SELECT plan_id, title, last_given_date, next_due
FROM plan_schedule
WHERE plan_id = :plan_id;

SELECT count(*) AS visits_after FROM vet_visit;
