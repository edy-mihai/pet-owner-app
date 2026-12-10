# Relational schema

Follows the ER diagram in `er-diagram.md`. PostgreSQL 18.

## Relations

```
account
  id           bigint   PK (identity)
  name         text     not null, check not blank
  email        text     not null, check contains '@'
  role         text     not null, check in ('OWNER','ADMIN')
  created_at   date     not null, default current_date
  AK: email, ignoring case (unique index on lower(email))
  Extra unique (id, role): target of ownership's FK

pet
  id           bigint   PK (identity)
  name         text     not null, check not blank
  species      text     not null, check in ('DOG','CAT','RABBIT','BIRD','OTHER')
  birth_date   date     null
  notes        text     null
  AK: none

ownership
  account_id   bigint   not null
  pet_id       bigint   not null
  role         text     not null, default 'OWNER', check = 'OWNER'
  since        date     not null
  PK (account_id, pet_id)
  FK (account_id, role) -> account (id, role)    on delete NO ACTION
  FK (pet_id) -> pet (id)                        on delete CASCADE

care_plan
  id               bigint    PK (identity)
  pet_id           bigint    not null
  title            text      not null, check not blank
  kind             text      not null, check in ('MEDICATION','VACCINE',
                             'CHECKUP','PARASITE_TREATMENT','OTHER')
  start_date       date      not null
  interval_days    integer   null, check > 0
  end_date         date      null
  last_given_date  date      null
  check: end_date >= start_date
  check: end_date is null or interval_days is not null
  FK (pet_id) -> pet (id)                        on delete CASCADE
  AK: none
  Extra unique (pet_id, id): target of vet_visit's FK

place
  id           bigint             PK (identity)
  name         text               not null, check not blank
  type         text               not null, check in ('VET','GROOMER','STORE')
  address      text               not null, check not blank
  latitude     double precision   not null, check between -90 and 90
  longitude    double precision   not null, check between -180 and 180
  AK: (name, address)
  Extra unique (id, type): target of vet_visit's FK

vet_visit
  id            bigint         PK (identity)
  pet_id        bigint         not null
  visit_date    date           not null
  reason        text           not null, check not blank
  notes         text           null
  cost          numeric(8,2)   null, check >= 0
  place_id      bigint         null
  place_type    text           not null, default 'VET', check = 'VET'
  care_plan_id  bigint         null
  FK (pet_id) -> pet (id)                               on delete CASCADE
  FK (place_id, place_type) -> place (id, type)         on delete NO ACTION
  FK (pet_id, care_plan_id) -> care_plan (pet_id, id)   on delete NO ACTION
  AK: none
```