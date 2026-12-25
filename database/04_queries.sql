-- 04_queries.sql: ten business questions, Pet owner app, PostgreSQL 18
-- To run it: Get-Content database\04_queries.sql -Raw | docker compose exec -T db psql -U petapp -d petowner_course -v ON_ERROR_STOP=1 | Tee-Object -FilePath "$env:USERPROFILE\Desktop\04_output.txt"
-- "Today" is the reference date 2026-12-20. A query that depends on it defines it
-- once, in the CTE "ref", so it can be changed in one place.
-- "Expected" is the result for the data in 02_data.sql.


-- ---------------------------------------------------------------------------
-- Q1. What is due today or overdue, and for which owner?
-- One row = one owner and one care plan of one of their pets.
-- Uses: a view, a join of three tables, the reference date.
-- A plan counts if it has started, has not ended and next_due is today or earlier.
-- Done one-offs have a NULL next_due, so the comparison leaves them out.
-- Expected: 12 rows for 11 plans (3 due today, 8 overdue). The one extra row is
-- Bella's deworming, listed for both of her owners.
WITH ref AS (SELECT DATE '2026-12-20' AS today)
SELECT a.name AS owner_name,
       s.pet_name,
       s.title,
       s.next_due,
       r.today - s.next_due AS days_overdue
FROM plan_schedule s -- view created in 03_views.sql
CROSS JOIN ref r
JOIN ownership o ON o.pet_id = s.pet_id
JOIN account a   ON a.id = o.account_id
WHERE s.start_date <= r.today
  AND (s.end_date IS NULL OR s.end_date >= r.today)
  AND s.next_due <= r.today
ORDER BY a.name, a.id, days_overdue DESC, s.pet_name, s.plan_id;


-- ---------------------------------------------------------------------------
-- Q2. Which pets have never had a vet visit, and who owns them?
-- One row = one pet without visits.
-- Uses: a join of four tables with an outer join, STRING_AGG.
-- Expected: 3 rows: pets 10 (Kiwi), 15 (Pepper), 16 (Buddy).
SELECT p.id AS pet_id,
       p.name AS pet_name,
       string_agg(a.name, ', ' ORDER BY a.name) AS owners
FROM pet p
JOIN ownership o      ON o.pet_id = p.id
JOIN account a        ON a.id = o.account_id
LEFT JOIN vet_visit v ON v.pet_id = p.id
WHERE v.id IS NULL
GROUP BY p.id, p.name
ORDER BY p.id;


-- ---------------------------------------------------------------------------
-- Q3. Which pets had more than 2 vet visits, and what did they cost in total?
-- One row = one pet with 3 or more visits.
-- Uses: aggregation, HAVING.
-- total_cost adds only the recorded costs.
-- Expected: 4 rows: one pet with 4 visits, three with 3.
SELECT p.id AS pet_id,
       p.name AS pet_name,
       count(*) AS visits,
       sum(v.cost) AS total_cost
FROM pet p
JOIN vet_visit v ON v.pet_id = p.id
GROUP BY p.id, p.name
HAVING count(*) > 2
ORDER BY visits DESC, total_cost DESC NULLS LAST, p.id;


-- ---------------------------------------------------------------------------
-- Q4. Which vets have never been used for a visit?
-- One row = one place of type VET with no visit.
-- Uses: NOT EXISTS.
-- Groomers and stores are excluded: a visit can never point to them (R10).
-- Expected: 2 rows: places 4 and 5.
SELECT pl.id AS place_id,
       pl.name,
       pl.address
FROM place pl
WHERE pl.type = 'VET'
  AND NOT EXISTS (SELECT 1
                  FROM vet_visit v
                  WHERE v.place_id = pl.id)
ORDER BY pl.name, pl.id;


-- ---------------------------------------------------------------------------
-- Q5. Which owners have at least one overdue plan?
-- One row = one owner, listed once however many plans are overdue.
-- Uses: EXISTS, a view inside the subquery.
-- Overdue means next_due is before today (due today does not count).
-- Expected: 5 rows: Alice Morgan, Chloe Evans, Daniel Foster, Grace Ingram,
-- Isla Kent.
WITH ref AS (SELECT DATE '2026-12-20' AS today)
SELECT a.id AS account_id,
       a.name AS owner_name
FROM account a
CROSS JOIN ref r
WHERE EXISTS (SELECT 1
              FROM ownership o
              JOIN plan_schedule s ON s.pet_id = o.pet_id
              WHERE o.account_id = a.id
                AND s.start_date <= r.today
                AND (s.end_date IS NULL OR s.end_date >= r.today)
                AND s.next_due < r.today)
ORDER BY a.name, a.id;


-- ---------------------------------------------------------------------------
-- Q6. Which visits cost more than the average visit of the same pet?
-- One row = one visit.
-- Uses: a correlated subquery.
-- Visits without a cost are not counted in the average and are never listed.
-- A pet with a single priced visit is never listed (its cost equals the average).
-- Expected: 10 rows: visits 1, 5, 6, 7, 10, 15, 23, 26, 27, 28.
SELECT v.id AS visit_id,
       p.name AS pet_name,
       v.visit_date,
       v.reason,
       v.cost,
       (SELECT round(avg(v2.cost), 2)
        FROM vet_visit v2
        WHERE v2.pet_id = v.pet_id) AS pet_average
FROM vet_visit v
JOIN pet p ON p.id = v.pet_id
WHERE v.cost > (SELECT avg(v3.cost)
                FROM vet_visit v3
                WHERE v3.pet_id = v.pet_id)
ORDER BY p.name, p.id, v.visit_date, v.id;


-- ---------------------------------------------------------------------------
-- Q7. How do the vets rank by number of visits?
-- One row = one vet, including vets with no visits.
-- Uses: a CTE, an outer join, a window function, explicit tie handling.
-- RANK gives tied vets the same number and then skips: 1, 1, 3, 4, 4.
-- Expected: 5 rows: places 1 and 2 (10 visits, rank 1), place 3 (6, rank 3),
-- places 4 and 5 (0, rank 4).
WITH vet_counts AS (
    SELECT pl.id AS place_id,
           pl.name,
           count(v.id) AS visits
    FROM place pl
    LEFT JOIN vet_visit v ON v.place_id = pl.id
    WHERE pl.type = 'VET'
    GROUP BY pl.id, pl.name
)
SELECT rank() OVER (ORDER BY visits DESC) AS position,
       place_id,
       name,
       visits
FROM vet_counts
ORDER BY position, name, place_id;


-- ---------------------------------------------------------------------------
-- Q8. How many days passed between a pet's consecutive visits?
-- One row = one visit, with the date of the same pet's previous visit.
-- Uses: the window function LAG.
-- The first visit of each pet has NULL (there is no previous visit).
-- Expected: 32 rows, 15 of them with NULL (15 pets have visits).
SELECT p.id AS pet_id,
       p.name AS pet_name,
       v.visit_date,
       lag(v.visit_date) OVER w                AS previous_visit,
       v.visit_date - lag(v.visit_date) OVER w AS days_since_previous
FROM vet_visit v
JOIN pet p ON p.id = v.pet_id
WINDOW w AS (PARTITION BY v.pet_id ORDER BY v.visit_date, v.id)
ORDER BY p.id, v.visit_date, v.id;


-- ---------------------------------------------------------------------------
-- Q9. How many visits were there in each month, and what did they cost?
-- One row = one calendar month that has at least one visit.
-- Uses: grouping by an expression, aggregation, ordering.
-- Months without visits do not appear. total_cost is NULL if no visit of the
-- month has a recorded cost.
-- Expected: 14 rows; the visits column adds up to 32 and total_cost to 1974.00.
SELECT date_trunc('month', v.visit_date)::date AS month,
       count(*)      AS visits,
       count(v.cost) AS priced_visits,
       sum(v.cost)   AS total_cost
FROM vet_visit v
GROUP BY date_trunc('month', v.visit_date)
ORDER BY month;


-- ---------------------------------------------------------------------------
-- Q10. Which pets have more than one owner, and who are they?
-- One row = one co-owned pet.
-- Uses: a join of three tables, STRING_AGG, HAVING.
-- Expected: 3 rows: pets 4 and 9 (2 owners), pet 13 (3 owners).
SELECT p.id AS pet_id,
       p.name AS pet_name,
       count(*) AS owner_count,
       string_agg(a.name, ', ' ORDER BY a.name) AS owners
FROM pet p
JOIN ownership o ON o.pet_id = p.id
JOIN account a   ON a.id = o.account_id
GROUP BY p.id, p.name
HAVING count(*) > 1
ORDER BY owner_count DESC, p.id;
