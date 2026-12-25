-- 02_data.sql: fictional data for the Pet owner app, PostgreSQL 18
-- To run it: Get-Content database\02_data.sql -Raw | docker compose exec -T db psql -U petapp -d petowner_course -v ON_ERROR_STOP=1
--
-- Reference date ("today") for the plan states: 2026-12-20. All dates below are
-- fixed literals, so the results do not change from one day to the next. In the
-- queries use the same date (for example \set today '2026-12-20').
--
-- Business records: 12 accounts + 18 pets + 22 ownerships + 30 care plans
-- + 32 visits = 114. The 10 places are reference data and are not counted.
--
-- Ids are written out so that the foreign keys are readable. They are
-- GENERATED ALWAYS columns, so every INSERT says OVERRIDING SYSTEM VALUE and the
-- sequences are moved forward at the end. The columns ownership.role (always
-- 'OWNER') and vet_visit.place_type (always 'VET') are left out: their defaults
-- fill them in, and the composite foreign keys check them (R2, R10).
--
-- The file is re-runnable: it empties the tables first and restarts the ids.

BEGIN;

TRUNCATE vet_visit, care_plan, ownership, place, pet, account RESTART IDENTITY;

-- ---------------------------------------------------------------- account
-- 12 accounts: 10 owners and 2 admins. Account 10 (owner) owns no pet. The admins
-- never appear in ownership (R2). Frank's e-mail has capital letters on purpose:
-- the unique index is on lower(email).
INSERT INTO account (id, name, email, role, created_at) OVERRIDING SYSTEM VALUE VALUES
    (1, 'Alice Morgan', 'alice.morgan@example.com', 'OWNER', '2025-01-15'),
    (2, 'Ben Carter', 'ben.carter@example.com', 'OWNER', '2025-01-20'),
    (3, 'Chloe Evans', 'chloe.evans@example.com', 'OWNER', '2025-02-03'),
    (4, 'Daniel Foster', 'daniel.foster@example.com', 'OWNER', '2025-02-10'),
    (5, 'Emma Grant', 'emma.grant@example.com', 'OWNER', '2025-02-18'),
    (6, 'Frank Hughes', 'Frank.Hughes@Example.com', 'OWNER', '2025-03-02'),
    (7, 'Grace Ingram', 'grace.ingram@example.com', 'OWNER', '2025-03-09'),
    (8, 'Henry Jacobs', 'henry.jacobs@example.com', 'OWNER', '2025-03-15'),
    (9, 'Isla Kent', 'isla.kent@example.com', 'OWNER', '2025-04-01'),
    (10, 'Jack Lewis', 'jack.lewis@example.com', 'OWNER', '2025-05-05'),
    (11, 'Karen Mills', 'karen.mills@example.com', 'ADMIN', '2025-01-02'),
    (12, 'Liam Nash', 'liam.nash@example.com', 'ADMIN', '2025-01-02');

-- ------------------------------------------------------------------- pet
-- 18 pets. No birth date: 7, 12, 16. No notes: 3, 5, 8, 11, 13, 14, 15, 16.
INSERT INTO pet (id, name, species, birth_date, notes) OVERRIDING SYSTEM VALUE VALUES
    (1, 'Max', 'DOG', '2019-03-14', 'Golden retriever'),
    (2, 'Luna', 'CAT', '2020-07-02', 'Indoor cat'),
    (3, 'Charlie', 'DOG', '2021-05-20', NULL),
    (4, 'Bella', 'DOG', '2018-11-09', 'Senior dog, takes joint medication'),
    (5, 'Milo', 'CAT', '2022-01-15', NULL),
    (6, 'Coco', 'RABBIT', '2023-04-01', 'Lives in an outdoor hutch'),
    (7, 'Rocky', 'DOG', NULL, 'Rescue dog, birth date unknown'),
    (8, 'Daisy', 'CAT', '2017-09-30', NULL),
    (9, 'Oscar', 'DOG', '2020-12-05', 'Afraid of loud noises'),
    (10, 'Kiwi', 'BIRD', '2024-02-18', 'Budgerigar'),
    (11, 'Nala', 'CAT', '2023-08-22', NULL),
    (12, 'Toby', 'OTHER', NULL, 'Bearded dragon, age unknown'),
    (13, 'Ruby', 'DOG', '2022-06-11', NULL),
    (14, 'Simba', 'CAT', '2019-10-03', NULL),
    (15, 'Pepper', 'RABBIT', '2021-03-27', NULL),
    (16, 'Buddy', 'DOG', NULL, NULL),
    (17, 'Zoe', 'CAT', '2024-05-09', 'Kitten adopted in 2024'),
    (18, 'Rex', 'DOG', '2016-01-25', 'Old dog, annual senior checkup');

-- ----------------------------------------------------------------- place
-- Reference data: 5 vets (4 and 5 are never used by a visit), 2 groomers, 3 stores.
INSERT INTO place (id, name, type, address, latitude, longitude) OVERRIDING SYSTEM VALUE VALUES
    (1, 'Greenfield Veterinary Clinic', 'VET', '14 Market Street, Springfield', 39.799, -89.644),
    (2, 'Riverside Animal Hospital', 'VET', '220 River Road, Springfield', 39.7815, -89.6502),
    (3, 'Oak Street Vets', 'VET', '8 Oak Street, Springfield', 39.8032, -89.6391),
    (4, 'Harbour Pet Clinic', 'VET', '51 Harbour Lane, Springfield', 39.7721, -89.6618),
    (5, 'Northside Veterinary Centre', 'VET', '305 North Avenue, Springfield', 39.811, -89.6577),
    (6, 'Pawfect Grooming', 'GROOMER', '19 Elm Street, Springfield', 39.7954, -89.6469),
    (7, 'Clean Paws Studio', 'GROOMER', '77 Mill Road, Springfield', 39.7888, -89.6355),
    (8, 'Happy Tails Pet Store', 'STORE', '3 High Street, Springfield', 39.8001, -89.6501),
    (9, 'The Pet Pantry', 'STORE', '140 Station Road, Springfield', 39.793, -89.6412),
    (10, 'Whisker and Wag Supplies', 'STORE', '62 Park Avenue, Springfield', 39.7849, -89.658);

-- -------------------------------------------------------------- ownership
-- 22 rows. One owner: 15 pets. Two owners: pets 4 and 9. Three owners: pet 13.
-- Every pet has at least one owner (R3).
INSERT INTO ownership (account_id, pet_id, since) VALUES
    (1, 1, '2025-02-01'),
    (1, 2, '2025-02-01'),
    (1, 13, '2026-03-10'),
    (2, 3, '2025-02-05'),
    (2, 5, '2025-03-01'),
    (3, 4, '2025-02-10'),
    (3, 6, '2025-03-01'),
    (4, 4, '2025-03-20'),
    (4, 7, '2025-04-01'),
    (5, 8, '2025-03-01'),
    (5, 10, '2025-04-12'),
    (5, 11, '2025-05-20'),
    (6, 9, '2025-03-15'),
    (6, 12, '2025-04-01'),
    (7, 9, '2025-03-15'),
    (7, 14, '2025-05-01'),
    (7, 15, '2025-06-01'),
    (8, 13, '2025-04-01'),
    (8, 16, '2025-04-20'),
    (9, 13, '2025-04-01'),
    (9, 17, '2025-05-01'),
    (9, 18, '2025-04-02');

-- -------------------------------------------------------------- care_plan
-- 30 plans, each with its state on the reference date 2026-12-20.
-- Pets without any plan: 12, 16, 17.
-- last_given_date is never earlier than the latest linked visit (see
-- normalization.md). In plans 7, 10, 12 and 23 it is later than the linked visit:
-- the plan was marked as given again after the visit, and the later date wins.
INSERT INTO care_plan (id, pet_id, title, kind, start_date, interval_days, end_date, last_given_date) OVERRIDING SYSTEM VALUE VALUES
    (1, 1, 'Annual vaccination booster', 'VACCINE', '2025-11-15', 365, NULL, '2026-01-24'),  -- not due (next due 2027-01-24, in 35 days)
    (2, 1, 'Monthly flea and tick treatment', 'PARASITE_TREATMENT', '2026-02-23', 30, NULL, '2026-11-05'),  -- overdue (next due 2026-12-05, 15 days ago)
    (3, 1, 'Joint supplement', 'MEDICATION', '2026-06-03', 1, NULL, '2026-12-20'),  -- given today
    (4, 2, 'Dental checkup', 'CHECKUP', '2026-09-11', 180, NULL, NULL),  -- overdue (next due 2026-09-11, 100 days ago)
    (5, 2, 'Flea treatment', 'PARASITE_TREATMENT', '2026-10-21', 30, NULL, '2026-11-20'),  -- due today
    (6, 3, 'Rabies vaccine', 'VACCINE', '2026-10-21', NULL, NULL, '2026-11-05'),  -- done
    (7, 3, 'Antibiotic course', 'MEDICATION', '2026-11-30', 1, '2026-12-07', '2026-12-07'),  -- ended
    (8, 4, 'Senior blood test checkup', 'CHECKUP', '2026-05-24', 180, NULL, '2026-11-30'),  -- not due (next due 2027-05-29, in 160 days)
    (9, 4, 'Arthritis medication', 'MEDICATION', '2026-09-21', 1, NULL, '2026-12-20'),  -- given today
    (10, 4, 'Deworming', 'PARASITE_TREATMENT', '2026-06-03', 90, NULL, '2026-09-20'),  -- overdue (next due 2026-12-19, 1 days ago)
    (11, 5, 'Annual vaccination booster', 'VACCINE', '2027-01-03', 365, NULL, NULL),  -- not started
    (12, 5, 'Eye drops', 'MEDICATION', '2026-12-10', 1, '2026-12-17', '2026-12-17'),  -- ended
    (13, 6, 'Myxomatosis vaccine', 'VACCINE', '2026-01-24', 365, NULL, '2026-01-24'),  -- not due (next due 2027-01-24, in 35 days)
    (14, 6, 'Nail trim and health check', 'CHECKUP', '2026-11-05', 60, NULL, '2026-11-05'),  -- not due (next due 2027-01-04, in 15 days)
    (15, 7, 'Microchip registration check', 'OTHER', '2026-12-15', NULL, NULL, NULL),  -- overdue (next due 2026-12-15, 5 days ago)
    (16, 7, 'Heartworm prevention', 'PARASITE_TREATMENT', '2026-07-23', 30, NULL, '2026-10-21'),  -- overdue (next due 2026-11-20, 30 days ago)
    (17, 8, 'Thyroid medication', 'MEDICATION', '2026-02-23', 1, NULL, '2026-12-19'),  -- due today
    (18, 8, 'Annual checkup', 'CHECKUP', '2025-12-20', 365, NULL, '2025-12-20'),  -- due today
    (19, 9, 'Anxiety medication course', 'MEDICATION', '2026-12-06', 1, '2027-01-03', '2026-12-20'),  -- given today
    (20, 9, 'Rabies vaccine', 'VACCINE', '2025-11-15', NULL, NULL, '2025-11-25'),  -- done
    (21, 10, 'Wing and beak check', 'CHECKUP', '2027-01-19', NULL, NULL, NULL),  -- not started
    (22, 11, 'Spay follow-up', 'OTHER', '2026-11-10', NULL, NULL, '2026-11-12'),  -- done
    (23, 11, 'Kitten deworming', 'PARASITE_TREATMENT', '2026-06-03', 30, '2026-07-03', '2026-07-03'),  -- ended
    (24, 13, 'Hip dysplasia monitoring', 'CHECKUP', '2026-09-21', 90, NULL, '2026-11-20'),  -- not due (next due 2027-02-18, in 60 days)
    (25, 13, 'Vaccination booster', 'VACCINE', '2026-06-03', 365, NULL, '2026-06-03'),  -- not due (next due 2027-06-03, in 165 days)
    (26, 14, 'Weight check', 'CHECKUP', '2026-11-30', 30, NULL, NULL),  -- overdue (next due 2026-11-30, 20 days ago)
    (27, 14, 'Ear drops', 'MEDICATION', '2026-11-20', 1, '2026-12-15', '2026-12-10'),  -- ended
    (28, 15, 'Dental care check', 'CHECKUP', '2026-12-27', 180, NULL, NULL),  -- not started
    (29, 15, 'Gut medication', 'MEDICATION', '2026-11-20', 1, NULL, '2026-12-17'),  -- overdue (next due 2026-12-18, 2 days ago)
    (30, 18, 'Senior annual checkup', 'CHECKUP', '2025-11-15', 365, NULL, '2025-12-05');  -- overdue (next due 2026-12-05, 15 days ago)

-- -------------------------------------------------------------- vet_visit
-- 32 visits in date order. Pets without visits: 10, 15, 16.
-- Without cost: 6 visits. Without place: 6 visits. Cost 0.00: 1 visit.
-- Vets: place 1 and place 2 have 10 visits each (a tie), place 3 has 6, places 4
-- and 5 have none. Visits linked to a plan always point to a plan of the same pet
-- (R11) and to a place of type VET (R10).
INSERT INTO vet_visit (id, pet_id, visit_date, reason, notes, cost, place_id, care_plan_id) OVERRIDING SYSTEM VALUE VALUES
    (1, 4, '2025-08-07', 'Limping, X-ray', 'X-ray showed mild arthritis', 180.00, NULL, NULL),
    (2, 9, '2025-11-25', 'Rabies vaccination', NULL, 40.00, 1, 20),
    (3, 18, '2025-12-05', 'Senior checkup', NULL, 85.00, 2, 30),
    (4, 8, '2025-12-20', 'Annual checkup', NULL, 60.00, 3, 18),
    (5, 1, '2026-01-24', 'Annual vaccination', NULL, 65.00, 1, 1),
    (6, 6, '2026-01-24', 'Myxomatosis vaccination', NULL, 55.00, 2, 13),
    (7, 3, '2026-02-23', 'Annual checkup', NULL, 45.00, 3, NULL),
    (8, 2, '2026-03-15', 'Routine checkup', NULL, 45.00, 3, NULL),
    (9, 5, '2026-04-14', 'First vaccinations', NULL, NULL, 3, NULL),
    (10, 4, '2026-06-03', 'Senior blood test', NULL, 95.00, 2, 8),
    (11, 11, '2026-06-03', 'Kitten deworming', NULL, 25.00, 1, 23),
    (12, 13, '2026-06-03', 'Vaccination booster', NULL, 65.00, 1, 25),
    (13, 4, '2026-06-22', 'Deworming', 'Dewormer given at the clinic', 25.00, 2, 10),
    (14, 17, '2026-06-23', 'Kitten vaccination', NULL, NULL, 2, NULL),
    (15, 8, '2026-07-23', 'Thyroid blood test', 'Results normal', 110.00, NULL, NULL),
    (16, 2, '2026-08-02', 'Vomiting', 'Changed to a sensitive-stomach diet', NULL, 1, NULL),
    (17, 1, '2026-08-22', 'Skin irritation', NULL, 48.50, 2, NULL),
    (18, 7, '2026-09-11', 'Wellness exam', NULL, 45.00, 1, NULL),
    (19, 9, '2026-09-21', 'Noise anxiety consultation', NULL, NULL, 2, NULL),
    (20, 12, '2026-10-06', 'Shedding problem', 'Exotic pet, clinic not in the list', 120.00, NULL, NULL),
    (21, 7, '2026-10-21', 'Skin allergy test', 'Cost not recorded', NULL, NULL, NULL),
    (22, 14, '2026-10-21', 'Routine checkup', NULL, 75.00, NULL, NULL),
    (23, 18, '2026-10-31', 'Cataract examination', 'Referred for specialist follow-up', 320.50, 1, NULL),
    (24, 3, '2026-11-05', 'Rabies vaccination', NULL, 40.00, 1, 6),
    (25, 6, '2026-11-05', 'Nail trim and health check', 'Included in the vaccination package', 0.00, 2, 14),
    (26, 11, '2026-11-12', 'Spay follow-up', NULL, 90.00, 3, 22),
    (27, 2, '2026-11-15', 'Ear infection', NULL, 62.00, 3, NULL),
    (28, 13, '2026-11-20', 'Hip check', NULL, 150.00, 1, 24),
    (29, 3, '2026-11-30', 'Antibiotic prescription', NULL, 38.00, 2, 7),
    (30, 4, '2026-11-30', 'Blood test follow-up', NULL, 55.00, 2, 8),
    (31, 1, '2026-12-05', 'Limping after a walk', 'Seen at a clinic not in the list', NULL, NULL, NULL),
    (32, 5, '2026-12-11', 'Eye infection', 'Antibiotic eye drops prescribed', 35.00, 1, 12);

-- ---------------------------------------------------- move the sequences on
-- OVERRIDING SYSTEM VALUE does not advance the identity sequences. Without this,
-- the next INSERT without an id would start at 1 and fail on the primary key.
SELECT setval(pg_get_serial_sequence('account',   'id'), (SELECT max(id) FROM account));
SELECT setval(pg_get_serial_sequence('pet',       'id'), (SELECT max(id) FROM pet));
SELECT setval(pg_get_serial_sequence('place',     'id'), (SELECT max(id) FROM place));
SELECT setval(pg_get_serial_sequence('care_plan', 'id'), (SELECT max(id) FROM care_plan));
SELECT setval(pg_get_serial_sequence('vet_visit', 'id'), (SELECT max(id) FROM vet_visit));

COMMIT;
