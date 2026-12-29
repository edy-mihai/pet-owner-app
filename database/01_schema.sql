-- 01_schema.sql: Pet owner app, PostgreSQL 18
-- To run it: Get-Content database\01_schema.sql -Raw | docker compose exec -T db psql -U petapp -d petowner_course -v ON_ERROR_STOP=1
-- Reset: the DROP statements below, then run the file again.

DROP TABLE IF EXISTS vet_visit CASCADE;
DROP TABLE IF EXISTS care_plan CASCADE;
DROP TABLE IF EXISTS ownership CASCADE;
DROP TABLE IF EXISTS place CASCADE;
DROP TABLE IF EXISTS pet CASCADE;
DROP TABLE IF EXISTS account CASCADE;

-- ---------------------------------------------------------------- account
CREATE TABLE account (
    id         bigint GENERATED ALWAYS AS IDENTITY,
    name       text   NOT NULL,
    email      text   NOT NULL,
    role       text   NOT NULL,
    created_at date   NOT NULL DEFAULT current_date,
    CONSTRAINT account_pk          PRIMARY KEY (id),
    CONSTRAINT account_name_ck     CHECK (btrim(name) <> ''),
    CONSTRAINT account_email_ck    CHECK (position('@' IN email) > 1),
    CONSTRAINT account_role_ck     CHECK (role IN ('OWNER', 'ADMIN')),
    -- superkey, only so that ownership can reference (id, role) (R2)
    CONSTRAINT account_id_role_uq  UNIQUE (id, role)
);

-- R1: e-mail unique, ignoring case
CREATE UNIQUE INDEX account_email_lower_uq ON account (lower(email));

-- ------------------------------------------------------------------- pet
CREATE TABLE pet (
    id         bigint GENERATED ALWAYS AS IDENTITY,
    name       text   NOT NULL,
    species    text   NOT NULL,
    birth_date date,
    notes      text,
    CONSTRAINT pet_pk         PRIMARY KEY (id),
    CONSTRAINT pet_name_ck    CHECK (btrim(name) <> ''),
    CONSTRAINT pet_species_ck CHECK (species IN ('DOG', 'CAT', 'RABBIT', 'BIRD', 'OTHER'))
);

-- ------------------------------------------------------------- ownership
-- R2: role is always 'OWNER', so the foreign key to (id, role) rejects admins.
CREATE TABLE ownership (
    account_id bigint NOT NULL,
    pet_id     bigint NOT NULL,
    role       text   NOT NULL DEFAULT 'OWNER',
    since      date   NOT NULL,
    CONSTRAINT ownership_pk         PRIMARY KEY (account_id, pet_id),   -- R4
    CONSTRAINT ownership_role_ck    CHECK (role = 'OWNER'),
    CONSTRAINT ownership_account_fk FOREIGN KEY (account_id, role)
        REFERENCES account (id, role) ON DELETE NO ACTION,
    CONSTRAINT ownership_pet_fk     FOREIGN KEY (pet_id)
        REFERENCES pet (id) ON DELETE CASCADE
);

-- ----------------------------------------------------------------- place
CREATE TABLE place (
    id        bigint           GENERATED ALWAYS AS IDENTITY,
    name      text             NOT NULL,
    type      text             NOT NULL,
    address   text             NOT NULL,
    latitude  double precision NOT NULL,
    longitude double precision NOT NULL,
    CONSTRAINT place_pk           PRIMARY KEY (id),
    CONSTRAINT place_name_ck      CHECK (btrim(name) <> ''),
    CONSTRAINT place_type_ck      CHECK (type IN ('VET', 'GROOMER', 'STORE')),
    CONSTRAINT place_address_ck   CHECK (btrim(address) <> ''),
    CONSTRAINT place_latitude_ck  CHECK (latitude  BETWEEN -90  AND 90),
    CONSTRAINT place_longitude_ck CHECK (longitude BETWEEN -180 AND 180),
    CONSTRAINT place_name_address_uq UNIQUE (name, address),
    -- superkey, only so that vet_visit can reference (id, type) (R10)
    CONSTRAINT place_id_type_uq   UNIQUE (id, type)
);

-- ------------------------------------------------------------- care_plan
CREATE TABLE care_plan (
    id              bigint  GENERATED ALWAYS AS IDENTITY,
    pet_id          bigint  NOT NULL,
    title           text    NOT NULL,
    kind            text    NOT NULL,      -- R7
    start_date      date    NOT NULL,
    interval_days   integer,               -- NULL = one-off
    end_date        date,
    last_given_date date,
    CONSTRAINT care_plan_pk          PRIMARY KEY (id),
    CONSTRAINT care_plan_pet_fk      FOREIGN KEY (pet_id)
        REFERENCES pet (id) ON DELETE CASCADE,
    CONSTRAINT care_plan_title_ck    CHECK (btrim(title) <> ''),
    CONSTRAINT care_plan_kind_ck     CHECK (kind IN ('MEDICATION', 'VACCINE', 'CHECKUP',
                                                     'PARASITE_TREATMENT', 'OTHER')),
    -- R6
    CONSTRAINT care_plan_interval_ck CHECK (interval_days > 0),
    CONSTRAINT care_plan_dates_ck    CHECK (end_date >= start_date),
    CONSTRAINT care_plan_oneoff_ck   CHECK (end_date IS NULL OR interval_days IS NOT NULL),
    -- superkey, only so that vet_visit can reference (pet_id, id) (R11)
    CONSTRAINT care_plan_pet_id_uq   UNIQUE (pet_id, id)
);

-- ------------------------------------------------------------- vet_visit
CREATE TABLE vet_visit (
    id           bigint       GENERATED ALWAYS AS IDENTITY,
    pet_id       bigint       NOT NULL,
    visit_date   date         NOT NULL,
    reason       text         NOT NULL,
    notes        text,
    cost         numeric(8,2),
    place_id     bigint,
    place_type   text         NOT NULL DEFAULT 'VET',
    care_plan_id bigint,
    CONSTRAINT vet_visit_pk            PRIMARY KEY (id),
    CONSTRAINT vet_visit_reason_ck     CHECK (btrim(reason) <> ''),
    CONSTRAINT vet_visit_cost_ck       CHECK (cost >= 0),               -- R12
    CONSTRAINT vet_visit_place_type_ck CHECK (place_type = 'VET'),      -- R10
    CONSTRAINT vet_visit_pet_fk        FOREIGN KEY (pet_id)
        REFERENCES pet (id) ON DELETE CASCADE,
    CONSTRAINT vet_visit_place_fk      FOREIGN KEY (place_id, place_type)
        REFERENCES place (id, type) ON DELETE NO ACTION,
    CONSTRAINT vet_visit_care_plan_fk  FOREIGN KEY (pet_id, care_plan_id)  -- R11
        REFERENCES care_plan (pet_id, id) ON DELETE NO ACTION
);

-- Index 1: visits of one pet, in date order (composite).
-- Q6 searches vet_visit by pet_id, Q8 reads each pet's visits by date, Q2 joins on pet_id.
-- pet_id is first because it is what the queries search by.
CREATE INDEX vet_visit_pet_date_ix ON vet_visit (pet_id, visit_date);

-- Index 2: the owners of one pet (Q1, Q2, Q10).
-- The primary key (account_id, pet_id) starts with account_id,
-- so it does not serve a search by pet_id well.
CREATE INDEX ownership_pet_ix ON ownership (pet_id);