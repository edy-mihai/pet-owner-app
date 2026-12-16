# Business rules

## Topic

Pet owner app. Pet owners keep one place for everything about their pets: care plans (medication, vaccines, checkups, parasite treatments), vet visits, and what is due next. A pet can have several owners, for example a household. Places (vets, groomers, stores) are a shared reference list that a visit can optionally point to.

## Users

- **Owner:** has an account, owns one or more pets (alone or with co-owners, who are all equal), manages the care plans and vet visits of those pets, marks doses as given, and sees the Today list.
- **Admin:** manages accounts only. An admin never owns a pet and never sees pets or health records.

## Principal operations

1. Create an account with a role.
2. Add a pet together with its first owner.
3. Add or remove a co-owner.
4. Create a care plan for a pet.
5. Mark a care plan as given.
6. See the Today list: what is due or overdue across all of an owner's pets.
7. Record a vet visit, and complete a scheduled care plan with a visit.
8. Delete an account, which may delete pets.

## Rules

Each rule says how it is enforced in the PostgreSQL schema (`database/01_schema.sql`) and gives an example that must be rejected.

### Constraints (checked by the database on every row)

**_R1:_** Every account has exactly one role, owner or admin, and a unique email. Two emails that differ only in letter case are the same email.
- Enforced by: `account_role_ck`, `NOT NULL` on `role` and `email`, `account_email_ck`, the unique index `account_email_lower_uq` on `lower(email)`.
- Rejected: a second account with `ANA@x.com` when `ana@x.com` exists.

**_R4:_** The same account can be linked to the same pet only once. Co-owners are equal, with no main owner.
- Enforced by: the primary key `ownership_pk (account_id, pet_id)`; the ownership table has no role beyond the constant of R2.
- Rejected: a second ownership row for the same account and pet.

**_R6:_** A care plan has a positive interval or none (a one-off). If it has an end date, the end date is not before the start date. A one-off has no end date.
- Enforced by: `care_plan_interval_ck`, `care_plan_dates_ck`, `care_plan_oneoff_ck`.
- Rejected: an interval of 0, an end date before the start date, a one-off with an end date.

**_R7:_** A care plan's kind is one of five categories: medication, vaccine, checkup, parasite treatment, other.
- Enforced by: `care_plan_kind_ck`.
- Rejected: the kind `GROOMING`.

**_R12:_** A visit's cost, if given, is not negative.
- Enforced by: `vet_visit_cost_ck`.
- Rejected: a cost of -5.00.

### Cross-table rules (composite foreign keys, declarative)

**_R2:_** An admin account never owns a pet. An account that owns a pet cannot be changed to admin.
- Enforced by: `ownership.role` is always `'OWNER'` (`ownership_role_ck`, `NOT NULL`), and the foreign key `ownership_account_fk (account_id, role)` references `account (id, role)`, which has the unique constraint `account_id_role_uq`. An admin has no `(id, 'OWNER')` pair, so no ownership row can point to it, and changing an owner who owns a pet to admin removes the pair the row points to.
- Rejected: an ownership row for an admin account; changing an owning account to admin.

**_R10:_** A visit may point to a place only if that place is a vet.
- Enforced by: `vet_visit.place_type` is always `'VET'` (`vet_visit_place_type_ck`, `NOT NULL`), and the foreign key `vet_visit_place_fk (place_id, place_type)` references `place (id, type)`, which has the unique constraint `place_id_type_uq`. A visit without a place (`place_id` null) is not checked.
- Rejected: a visit that points to a store or a groomer.

**_R11:_** A visit's care plan must belong to the same pet as the visit.
- Enforced by: the foreign key `vet_visit_care_plan_fk (pet_id, care_plan_id)` references `care_plan (pet_id, id)`, which has the unique constraint `care_plan_pet_id_uq`. A visit without a care plan is not checked, and its `pet_id` has its own foreign key.
- Rejected: a visit for one pet that completes another pet's care plan.

### Coordinated operations (more than one statement, in one transaction)

**_R3:_** Every pet has at least one owner. A pet is created together with its first ownership.
- Enforced by: the operation inserts the pet and its ownership row in one transaction, and removing the last owner of a pet is refused by the operation. A table constraint cannot require that a related row exists.
- Rejected: a pet with no ownership row; removing a pet's last owner.

**_R5:_** When an account is deleted, its pets that have other owners stay. A pet whose last owner is deleted is deleted with its care plans and visits.
- Enforced by: one transaction that deletes the pets the account solely owns, then the account's remaining ownership rows, then the account. The foreign keys help: `ownership_account_fk` is `NO ACTION`, so an account cannot be deleted while it still has ownership rows; `ownership_pet_fk`, `care_plan_pet_fk` and `vet_visit_pet_fk` are `CASCADE`, so deleting a pet deletes its ownership rows, plans and visits.
- Rejected: deleting an account directly while it still owns a pet.

**_R8:_** A plan can be marked as given only once per day, and never for a future date.
- Enforced by: the operation updates `last_given_date` only if the given date is later than the current value (or the value is null) and not after today. A constraint cannot do this, because it would need today's date and is only checked when a row is written.
- Rejected: marking the same plan twice on the same day; marking it as given tomorrow.

**_R9:_** Completing a scheduled visit records the visit, links it to the plan, and sets the plan's last-given date to the later of its current value and the visit date, all in one transaction. A one-off plan with a last-given date is then done.
- Enforced by: one transaction with the insert into `vet_visit` and an update of `care_plan.last_given_date = GREATEST(last_given_date, visit_date)`; if either statement fails, both are rolled back. The invariant is that `last_given_date` is never earlier than the latest visit date of the plan.
- Rejected: a visit that fails R11 or R12 leaves the plan unchanged; a forgotten visit from an earlier date never moves the date backwards.

## Plan states

States are not stored. They are derived from the dates and from today's date, checked in this order:

1. **Done:** a one-off plan (no interval) whose last-given date is set.
2. **Not started:** today is before the start date.
3. **Ended:** today is after the end date.
4. **Given today:** the last-given date is today.
5. Otherwise the plan is active, with a due status from its next due date: the start date if it was never given, and otherwise the later of the start date and the last-given date plus the interval. The next due date compared with today gives **not due**, **due today** or **overdue**.

The Today list shows the plans that are overdue, due today or given today across all of an owner's pets.