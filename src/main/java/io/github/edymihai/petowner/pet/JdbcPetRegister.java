package io.github.edymihai.petowner.pet;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.ResultSetExtractor;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;

/** Pets and their owners, stored in the PostgreSQL {@code pet} and {@code ownership} tables. */
@Repository
public class JdbcPetRegister implements PetRegister {

    // Adds one pet and returns the id the database generated for it.
    private static final String INSERT_PET_SQL = """
            INSERT INTO pet (name, species, birth_date, notes)
            VALUES (?, ?, ?, ?)
            RETURNING id
            """;

    // Makes one account an owner of one pet, from the given date.
    private static final String INSERT_OWNERSHIP_SQL = """
            INSERT INTO ownership (account_id, pet_id, since)
            VALUES (?, ?, ?)
            """;

    // Replaces the details of the pet with the given id.
    private static final String UPDATE_PET_SQL = """
            UPDATE pet
            SET name = ?, species = ?, birth_date = ?, notes = ?
            WHERE id = ?
            """;

    // Removes all owners of one pet, before the current ones are inserted again.
    private static final String DELETE_OWNERSHIPS_SQL = """
            DELETE FROM ownership
            WHERE pet_id = ?
            """;

    // In the three reads there is one row per owner; a pet's earliest owner comes first.

    // Reads the pet with the given id, with its owners.
    private static final String SELECT_BY_ID_SQL = """
            SELECT p.id, p.name, p.species, p.birth_date, p.notes, o.account_id, o.since
            FROM pet p
            JOIN ownership o ON o.pet_id = p.id
            WHERE p.id = ?
            ORDER BY o.since, o.account_id
            """;

    // Reads all pets, with their owners.
    private static final String SELECT_ALL_SQL = """
            SELECT p.id, p.name, p.species, p.birth_date, p.notes, o.account_id, o.since
            FROM pet p
            JOIN ownership o ON o.pet_id = p.id
            ORDER BY p.id, o.since, o.account_id
            """;

    // Reads the pets the account owns, each with all its owners.
    private static final String SELECT_BY_OWNER_SQL = """
            SELECT p.id, p.name, p.species, p.birth_date, p.notes, o.account_id, o.since
            FROM pet p
            JOIN ownership o ON o.pet_id = p.id
            WHERE p.id IN (SELECT pet_id FROM ownership WHERE account_id = ?)
            ORDER BY p.id, o.since, o.account_id
            """;

    // Removes one pet; the foreign keys also remove its ownerships, care plans and visits.
    private static final String DELETE_PET_SQL = """
            DELETE FROM pet
            WHERE id = ?
            """;

    /** Joins the rows of each pet into one Pet, keeping the order of the query. */
    private static final ResultSetExtractor<List<Pet>> PET_EXTRACTOR = rs -> {
        Map<Long, Pet> pets = new LinkedHashMap<>();
        while (rs.next()) {
            long id = rs.getLong("id");
            long ownerId = rs.getLong("account_id");
            LocalDate since = rs.getObject("since", LocalDate.class);
            Pet pet = pets.get(id);
            if (pet == null) {
                pet = new Pet(
                        rs.getString("name"),
                        Species.valueOf(rs.getString("species")),
                        rs.getObject("birth_date", LocalDate.class),
                        rs.getString("notes"),
                        ownerId,
                        since);
                pet.assignId(id);
                pets.put(id, pet);
            } else {
                pet.addOwner(ownerId, since);
            }
        }
        return new ArrayList<>(pets.values());
    };

    private final JdbcTemplate jdbcTemplate;

    public JdbcPetRegister(JdbcTemplate jdbcTemplate) {
        this.jdbcTemplate = jdbcTemplate;
    }

    @Override
    @Transactional
    public Pet save(Pet pet) {
        if (pet.getId() == 0) {
            long id = jdbcTemplate.queryForObject(INSERT_PET_SQL, Long.class,
                    pet.getName(), pet.getSpecies().name(), pet.getBirthDate(), pet.getNotes());
            insertOwnerships(id, pet);
            // Last, so a failed (rolled back) save leaves the pet without an id.
            pet.assignId(id);
        } else {
            jdbcTemplate.update(UPDATE_PET_SQL,
                    pet.getName(), pet.getSpecies().name(), pet.getBirthDate(), pet.getNotes(), pet.getId());
            jdbcTemplate.update(DELETE_OWNERSHIPS_SQL, pet.getId());
            insertOwnerships(pet.getId(), pet);
        }
        return pet;
    }

    @Override
    public Optional<Pet> findById(long id) {
        return jdbcTemplate.query(SELECT_BY_ID_SQL, PET_EXTRACTOR, id).stream().findFirst();
    }

    @Override
    public List<Pet> list() {
        return jdbcTemplate.query(SELECT_ALL_SQL, PET_EXTRACTOR);
    }

    @Override
    public List<Pet> findByOwner(long accountId) {
        return jdbcTemplate.query(SELECT_BY_OWNER_SQL, PET_EXTRACTOR, accountId);
    }

    @Override
    public void delete(long id) {
        jdbcTemplate.update(DELETE_PET_SQL, id);
    }

    private void insertOwnerships(long petId, Pet pet) {
        pet.getOwners().forEach((accountId, since) ->
                jdbcTemplate.update(INSERT_OWNERSHIP_SQL, accountId, petId, since));
    }
}
