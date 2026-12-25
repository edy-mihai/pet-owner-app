-- 03_views.sql: the two views of the Pet owner app, PostgreSQL 18
-- To run it: Get-Content database\03_views.sql -Raw | docker compose exec -T db psql -U petapp -d petowner_course -v ON_ERROR_STOP=1
--
-- The file can be re-run on its own: each view is dropped (if it exists) and
-- created again. 01_schema.sql also drops the views when it drops the tables
-- (DROP TABLE ... CASCADE), so a full reset needs no extra step.
--
-- A view cannot take a parameter, so neither view knows "today". The plan view
-- gives the date-independent next due date, and the queries compare it with the
-- reference date (2026-12-20 for the course data).


-- ------------------------------------------------------------ plan_schedule
-- One row = one care plan, with its pet and the date the plan is next due.
-- Rows: 30 (one per care plan).
--
-- next_due follows the rule of CarePlan.nextDue() in the Java code:
--   never given                    -> the start date
--   one-off that was given (done)  -> NULL, nothing is due any more
--   recurring and given before     -> the later of the start date and
--                                     last_given_date + interval_days
-- The plan state (overdue, due today, ended, ...) is not in the view, because it
-- depends on today's date; the queries work it out from next_due and the dates.
DROP VIEW IF EXISTS plan_schedule;

CREATE VIEW plan_schedule AS
SELECT cp.id   AS plan_id,
       p.id    AS pet_id,
       p.name  AS pet_name,
       cp.title,
       cp.kind,
       cp.start_date,
       cp.interval_days,
       cp.end_date,
       cp.last_given_date,
       CASE
           WHEN cp.last_given_date IS NULL THEN cp.start_date
           WHEN cp.interval_days IS NULL   THEN NULL
           ELSE GREATEST(cp.start_date, cp.last_given_date + cp.interval_days)
           END     AS next_due
FROM care_plan cp
         JOIN pet p ON p.id = cp.pet_id;


-- --------------------------------------------------------- pet_visit_summary
-- One row = one pet, with the number of its visits, their total cost and the
-- date of the latest visit. Rows: 18 (one per pet).
--
-- LEFT JOIN keeps the pets that have no visit: they show 0 visits and NULL for
-- the cost and the date. count(v.id) counts only real visits (count(*) would
-- count the empty row as 1). total_cost is NULL when no cost is recorded, which
-- is different from a visit that cost 0.00. The grouping is by the pet id, so
-- two pets with the same name stay separate rows.
DROP VIEW IF EXISTS pet_visit_summary;

CREATE VIEW pet_visit_summary AS
SELECT p.id   AS pet_id,
       p.name AS pet_name,
       count(v.id)       AS visits,
       sum(v.cost)       AS total_cost,
       max(v.visit_date) AS last_visit
FROM pet p
         LEFT JOIN vet_visit v ON v.pet_id = p.id
GROUP BY p.id, p.name;