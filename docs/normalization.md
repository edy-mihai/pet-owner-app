# Normalization

Draft for the report section "Relational design and normalization". PostgreSQL 18.

Notation: `X → Y` means that any two rows with the same X have the same Y, as enforced by the schema in `relational-schema.md`. A *candidate key* is a minimal set of attributes that determines all attributes. A relation is in 3NF if, for every non-trivial FD `X → A`, X is a superkey or A is part of a candidate key. It is in BCNF if X is always a superkey.

## account(id, name, email, role, created_at)

**Functional dependencies**

- `id → name, email, role, created_at`
- `lower(email) → id, name, role, created_at`. Two e-mails that differ only in case count as the same e-mail, because the unique index is on `lower(email)`.

No other dependency is enforced. Two accounts can share a name, a role or a creation date.

**Candidate keys**

- `{id}` determines every attribute, and a one-attribute set is minimal. It is the primary key.
- `{lower(email)}` also determines every attribute and is minimal. It is the alternate key (unique index `account_email_lower_uq`).
- `{id, role}` is a superkey but not a candidate key, because `id` alone is enough. It exists only as the target of the foreign key from `ownership` (rule R2).

**Check.** Every determinant (`id`, `lower(email)`) is a superkey, so `account` is in 3NF and also in BCNF.

## care_plan(id, pet_id, title, kind, start_date, interval_days, end_date, last_given_date)

**Functional dependencies**

- `id → pet_id, title, kind, start_date, interval_days, end_date, last_given_date`

Dependencies I considered and rejected:

- `(pet_id, title) → …`: not enforced. A pet may have two plans with the same title, such as two antibiotic courses.
- `kind → …` and `interval_days → end_date`: false. Plans of the same kind or interval can have different end dates.
- Rule R6 (a one-off has no end date, an end date is not before the start date) restricts allowed *combinations* of values. It is enforced by `CHECK` constraints and is not a functional dependency.

**Candidate keys.** `{id}` only. `{pet_id, id}` is a superkey but not minimal; it exists as the target of the foreign key from `vet_visit` (rule R11).

**Check.** The only determinant is `id`, a superkey, so `care_plan` is in 3NF and also in BCNF. `last_given_date` is not a normalization problem: it is deliberate redundancy, described below.

## Deliberate redundancy

### care_plan.last_given_date

*What is redundant.* When a plan is completed by a visit, the visit's date is stored twice: in `vet_visit.visit_date` and in `care_plan.last_given_date`.

*Why it stays.* The Today list reads one value per plan. Marking a dose as given creates no visit, so without this column nothing would remember the dose, and the once-per-day rule (R8) could not be checked.


### ownership.role

`ownership.role` is always `'OWNER'`. It is a copy of the owner's role, constrained by `CHECK (role = 'OWNER')`, and the composite foreign key `(account_id, role) → account (id, role)` makes the database reject any ownership row whose account is not an owner (R2). The same foreign key blocks changing an account that owns pets to `ADMIN`.

*Normal form.* Strictly, `role` depends on `account_id`, which is only part of the primary key `(account_id, pet_id)`, so by the letter this is a partial dependency (a 2NF violation). It is accepted because the column holds a single fixed value and cannot become inconsistent: the `CHECK` and the foreign key keep it correct.

### vet_visit.place_type

`vet_visit.place_type` is always `'VET'`, with `CHECK (place_type = 'VET')` and the foreign key `(place_id, place_type) → place (id, type)`, so a visit can point only to a place of type vet (R10). `place_type` is `NOT NULL`: a `NULL` would switch the foreign key off. When the visit has no place, `place_id` is `NULL` and the foreign key is not checked.

*Normal form.* A constant column is determined by every set of attributes, including the non-key `place_id`, so by the letter of the 3NF definition it is a violation. It is deliberate, for the same reason as above.
