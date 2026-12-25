-- 06_tests.sql: constraint, query and transaction tests, Pet owner app, PostgreSQL 18
-- Run after 01_schema.sql, 02_data.sql and 03_views.sql, on fresh data (psql only).
--
-- To run it: (PowerShell, repo root). Do NOT add ON_ERROR_STOP: several statements are
-- meant to fail, and psql has to carry on after each one.
-- Get-Content database\06_tests.sql -Raw | docker compose exec -T db sh -c 'psql -U petapp -d petowner_course -a 2>&1'
--
-- -a prints every line, so the expected outcome stands next to the actual one.
-- Every test that writes is inside BEGIN ... ROLLBACK, so the data does not
-- change, even if a statement wrongly succeeds. (A failed insert can still use
-- up an identity value; that leaves a gap in the ids, not a row.)

-- ===========================================================================
-- T1. Duplicate key (R1): a second account with the same e-mail in another case.
-- Initial state: one account with this e-mail.
SELECT id, email FROM account WHERE lower(email) = 'alice.morgan@example.com';
-- Operation. Expected: ERROR, unique index account_email_lower_uq.
BEGIN;
INSERT INTO account (name, email, role)
VALUES ('Second Alice', 'Alice.Morgan@Example.com', 'OWNER');
ROLLBACK;
-- Final state. Expected: still only the one account.
SELECT id, email FROM account WHERE lower(email) = 'alice.morgan@example.com';

-- ===========================================================================
-- T2. Missing parent: a care plan for a pet that does not exist.
-- Initial state. Expected: 0 pets with id 999, 30 plans.
SELECT (SELECT count(*) FROM pet WHERE id = 999) AS pet_999,
       (SELECT count(*) FROM care_plan) AS plans;
-- Operation. Expected: ERROR, foreign key care_plan_pet_fk.
BEGIN;
INSERT INTO care_plan (pet_id, title, kind, start_date)
VALUES (999, 'Ghost plan', 'OTHER', '2026-12-20');
ROLLBACK;
-- Final state. Expected: 30 plans.
SELECT count(*) AS plans FROM care_plan;

-- ===========================================================================
-- T3. Domain rejection (R12): a visit with a negative cost.
-- Initial state. Expected: 32 visits.
SELECT count(*) AS visits FROM vet_visit;
-- Operation. Expected: ERROR, check constraint vet_visit_cost_ck.
BEGIN;
INSERT INTO vet_visit (pet_id, visit_date, reason, cost)
VALUES (1, '2026-12-20', 'Bad cost', -5.00);
ROLLBACK;
-- Final state. Expected: 32 visits.
SELECT count(*) AS visits FROM vet_visit;

-- ===========================================================================
-- T4. Transaction failure (R9 and R10): complete plan 2 at a store (place 8).
-- Initial state. Expected: last_given_date 2026-11-05, 32 visits.
SELECT last_given_date, (SELECT count(*) FROM vet_visit) AS visits
FROM care_plan WHERE id = 2;
-- Operation. Expected: the UPDATE succeeds, the INSERT fails with
-- vet_visit_place_fk, and the rollback undoes the UPDATE.
BEGIN;
UPDATE care_plan
SET last_given_date = GREATEST(last_given_date, DATE '2026-12-20')
WHERE id = 2 AND pet_id = 1;
INSERT INTO vet_visit (pet_id, visit_date, reason, cost, place_id, care_plan_id)
VALUES (1, '2026-12-20', 'Flea and tick treatment', 30.00, 8, 2);
ROLLBACK;
-- Final state. Expected: unchanged, 2026-11-05 and 32 visits.
SELECT last_given_date, (SELECT count(*) FROM vet_visit) AS visits
FROM care_plan WHERE id = 2;

-- ===========================================================================
-- T5. Cross-table rule (R2): an admin cannot own a pet.
-- Initial state. Expected: account 11 is an ADMIN with 0 pets.
SELECT a.role, count(o.pet_id) AS pets
FROM account a LEFT JOIN ownership o ON o.account_id = a.id
WHERE a.id = 11 GROUP BY a.id, a.role;
-- Operation. Expected: ERROR, foreign key ownership_account_fk.
BEGIN;
INSERT INTO ownership (account_id, pet_id, since) VALUES (11, 1, '2026-12-20');
ROLLBACK;
-- Final state. Expected: 0 pets.
SELECT count(*) AS pets FROM ownership WHERE account_id = 11;

-- ===========================================================================
-- T6. Cross-table rule (R2): an owner with pets cannot become an admin.
-- Initial state. Expected: account 1 is an OWNER.
SELECT role FROM account WHERE id = 1;
-- Operation. Expected: ERROR, foreign key ownership_account_fk.
BEGIN;
UPDATE account SET role = 'ADMIN' WHERE id = 1;
ROLLBACK;
-- Final state. Expected: OWNER.
SELECT role FROM account WHERE id = 1;

-- ===========================================================================
-- T7. Cross-table rule (R11): a visit of pet 2 cannot complete pet 1's plan.
-- Initial state. Expected: plan 2 belongs to pet 1; 32 visits.
SELECT pet_id, (SELECT count(*) FROM vet_visit) AS visits FROM care_plan WHERE id = 2;
-- Operation. Expected: ERROR, foreign key vet_visit_care_plan_fk.
BEGIN;
INSERT INTO vet_visit (pet_id, visit_date, reason, care_plan_id)
VALUES (2, '2026-12-20', 'Wrong plan', 2);
ROLLBACK;
-- Final state. Expected: 32 visits.
SELECT count(*) AS visits FROM vet_visit;

-- ===========================================================================
-- T8. Query test: the last_given_date invariant.
-- Expected: 0 rows.
SELECT cp.id, cp.last_given_date
FROM care_plan cp
WHERE EXISTS (SELECT 1
              FROM vet_visit v
              WHERE v.care_plan_id = cp.id
                AND (cp.last_given_date IS NULL OR v.visit_date > cp.last_given_date));

-- T9. Query test: no admin owns a pet and no pet is without an owner (R2, R3).
-- Expected: 0 and 0.
SELECT (SELECT count(*) FROM ownership o JOIN account a ON a.id = o.account_id
        WHERE a.role = 'ADMIN') AS admin_ownerships,
       (SELECT count(*) FROM pet p
        WHERE NOT EXISTS (SELECT 1 FROM ownership o WHERE o.pet_id = p.id)) AS pets_without_owner;

-- T10. Query test: the views return one row per plan and per pet.
-- Expected: 30, 18, and the same total of 32 visits.
SELECT (SELECT count(*) FROM plan_schedule) AS plan_rows,
       (SELECT count(*) FROM pet_visit_summary) AS pet_rows,
       (SELECT sum(visits) FROM pet_visit_summary) AS visits;
