package io.github.edymihai.petowner.pet;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assertions.assertThrows;

import io.github.edymihai.petowner.account.Account;
import io.github.edymihai.petowner.account.JdbcAccountDirectory;
import io.github.edymihai.petowner.account.Role;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.JdbcTemplate;

// Deliberately not @Transactional: a test transaction would hide whether save() rolls back its own.
// Everything here is really committed, so the test removes it afterwards.
@SpringBootTest
class JdbcPetRegisterRollbackTest {

    // Asks the pet table directly: the register's reads skip a pet that has no owner.
    private static final String COUNT_PETS_BY_NAME_SQL = "SELECT count(*) FROM pet WHERE name = ?";

    // Removes a pet left behind if the rollback did not happen.
    private static final String DELETE_PETS_BY_NAME_SQL = "DELETE FROM pet WHERE name = ?";

    @Autowired
    private JdbcPetRegister register;

    @Autowired
    private JdbcAccountDirectory accounts;

    @Autowired
    private JdbcTemplate jdbcTemplate;

    private final String petName = "rollback-" + UUID.randomUUID();
    private Account admin;

    @BeforeEach
    void createAdmin() {
        String email = "test-" + UUID.randomUUID() + "@example.com";
        admin = accounts.save(new Account("Admin", email, Role.ADMIN));
    }

    @AfterEach
    void removeWhatWasCreated() {
        jdbcTemplate.update(DELETE_PETS_BY_NAME_SQL, petName);
        accounts.delete(admin.getId());
    }

    @Test
    void aFailedSaveLeavesNoPetAndNoId() {
        Pet pet = new Pet(petName, Species.CAT, null, null, admin.getId(), LocalDate.of(2026, 1, 1));

        // The pet row is inserted first; the ownership foreign key then rejects the admin.
        assertThrows(DataIntegrityViolationException.class, () -> register.save(pet));

        assertThat(jdbcTemplate.queryForObject(COUNT_PETS_BY_NAME_SQL, Integer.class, petName)).isZero();
        assertThat(pet.getId()).isZero();
    }
}
