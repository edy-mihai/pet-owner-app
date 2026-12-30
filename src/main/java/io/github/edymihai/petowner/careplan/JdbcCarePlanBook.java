package io.github.edymihai.petowner.careplan;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

/** Care plans stored in the PostgreSQL {@code care_plan} table. */
@Repository
public class JdbcCarePlanBook implements CarePlanBook {

    // Adds one care plan and returns the id the database generated for it.
    private static final String INSERT_SQL = """
            INSERT INTO care_plan (pet_id, title, kind, start_date, interval_days, end_date, last_given_date)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            RETURNING id
            """;

    // Replaces every column of the care plan with the given id.
    private static final String UPDATE_SQL = """
            UPDATE care_plan
            SET pet_id = ?, title = ?, kind = ?, start_date = ?, interval_days = ?, end_date = ?,
                last_given_date = ?
            WHERE id = ?
            """;

    // Reads the care plan with the given id (no row if there is none).
    private static final String SELECT_BY_ID_SQL = """
            SELECT id, pet_id, title, kind, start_date, interval_days, end_date, last_given_date
            FROM care_plan
            WHERE id = ?
            """;

    // Reads the care plans of one pet, oldest id first.
    private static final String SELECT_BY_PET_SQL = """
            SELECT id, pet_id, title, kind, start_date, interval_days, end_date, last_given_date
            FROM care_plan
            WHERE pet_id = ?
            ORDER BY id
            """;

    // Removes all care plans of one pet.
    private static final String DELETE_BY_PET_SQL = """
            DELETE FROM care_plan
            WHERE pet_id = ?
            """;

    // getObject keeps a NULL column as null; getInt would turn it into 0.
    private static final RowMapper<CarePlan> PLAN_MAPPER = (rs, rowNum) -> {
        CarePlan plan = new CarePlan(
                rs.getLong("pet_id"),
                rs.getString("title"),
                PlanKind.valueOf(rs.getString("kind")),
                rs.getObject("start_date", LocalDate.class),
                rs.getObject("interval_days", Integer.class),
                rs.getObject("end_date", LocalDate.class),
                rs.getObject("last_given_date", LocalDate.class));
        plan.assignId(rs.getLong("id"));
        return plan;
    };

    private final JdbcTemplate jdbcTemplate;

    public JdbcCarePlanBook(JdbcTemplate jdbcTemplate) {
        this.jdbcTemplate = jdbcTemplate;
    }

    @Override
    public CarePlan save(CarePlan plan) {
        if (plan.getId() == 0) {
            long id = jdbcTemplate.queryForObject(INSERT_SQL, Long.class,
                    plan.getPetId(), plan.getTitle(), plan.getKind().name(), plan.getStartDate(),
                    plan.getIntervalDays(), plan.getEndDate(), plan.getLastGivenDate());
            plan.assignId(id);
        } else {
            jdbcTemplate.update(UPDATE_SQL,
                    plan.getPetId(), plan.getTitle(), plan.getKind().name(), plan.getStartDate(),
                    plan.getIntervalDays(), plan.getEndDate(), plan.getLastGivenDate(), plan.getId());
        }
        return plan;
    }

    @Override
    public Optional<CarePlan> findById(long id) {
        return jdbcTemplate.query(SELECT_BY_ID_SQL, PLAN_MAPPER, id).stream().findFirst();
    }

    @Override
    public List<CarePlan> findByPetId(long petId) {
        return jdbcTemplate.query(SELECT_BY_PET_SQL, PLAN_MAPPER, petId);
    }

    @Override
    public void deleteByPetId(long petId) {
        jdbcTemplate.update(DELETE_BY_PET_SQL, petId);
    }
}
