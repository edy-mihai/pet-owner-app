package io.github.edymihai.petowner.account;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assertions.assertThrows;

import io.github.edymihai.petowner.DuplicateEmailException;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.transaction.annotation.Transactional;

// Runs against the real database. Every test is rolled back, and none assumes an empty table.
@SpringBootTest
@Transactional
class JdbcAccountDirectoryTest {

    @Autowired
    private JdbcAccountDirectory directory;

    @Test
    void saveAssignsAnIdAndFindByIdReadsTheAccountBack() {
        String email = uniqueEmail();

        Account saved = directory.save(new Account("Ana", email, Role.ADMIN));

        assertThat(saved.getId()).isPositive();
        Account found = directory.findById(saved.getId()).orElseThrow();
        assertThat(found.getId()).isEqualTo(saved.getId());
        assertThat(found.getName()).isEqualTo("Ana");
        assertThat(found.getEmail()).isEqualTo(email);
        assertThat(found.getRole()).isEqualTo(Role.ADMIN);
    }

    @Test
    void savingAnAccountWithAnIdUpdatesIt() {
        Account saved = directory.save(new Account("Ana", uniqueEmail(), Role.OWNER));
        String newEmail = uniqueEmail();
        Account changed = new Account("Maria", newEmail, Role.ADMIN);
        changed.assignId(saved.getId());

        directory.save(changed);

        Account found = directory.findById(saved.getId()).orElseThrow();
        assertThat(found.getName()).isEqualTo("Maria");
        assertThat(found.getEmail()).isEqualTo(newEmail);
        assertThat(found.getRole()).isEqualTo(Role.ADMIN);
    }

    @Test
    void findByIdIsEmptyWhenThereIsNoRow() {
        assertThat(directory.findById(-1)).isEmpty();
    }

    @Test
    void listContainsTheSavedAccounts() {
        Account first = directory.save(new Account("Ana", uniqueEmail(), Role.OWNER));
        Account second = directory.save(new Account("Bob", uniqueEmail(), Role.OWNER));

        assertThat(directory.list())
                .extracting(Account::getId)
                .contains(first.getId(), second.getId());
    }

    @Test
    void deleteRemovesTheAccount() {
        Account saved = directory.save(new Account("Ana", uniqueEmail(), Role.OWNER));

        directory.delete(saved.getId());

        assertThat(directory.findById(saved.getId())).isEmpty();
    }

    // PostgreSQL aborts the transaction after a failed statement, so the duplicate tests
    // run no query after the failure. The cause shows what Spring really threw.

    @Test
    void insertingADuplicateEmailIsRejectedIgnoringCase() {
        String email = uniqueEmail();
        directory.save(new Account("Ana", email, Role.OWNER));
        Account other = new Account("Other", email.toUpperCase(), Role.OWNER);

        DuplicateEmailException thrown =
                assertThrows(DuplicateEmailException.class, () -> directory.save(other));

        assertThat(thrown).hasCauseInstanceOf(DuplicateKeyException.class);
        assertThat(other.getId()).isZero();
    }

    @Test
    void updatingToADuplicateEmailIsRejected() {
        String email = uniqueEmail();
        directory.save(new Account("Ana", email, Role.OWNER));
        Account other = directory.save(new Account("Bob", uniqueEmail(), Role.OWNER));
        Account changed = new Account("Bob", email, Role.OWNER);
        changed.assignId(other.getId());

        DuplicateEmailException thrown =
                assertThrows(DuplicateEmailException.class, () -> directory.save(changed));

        assertThat(thrown).hasCauseInstanceOf(DuplicateKeyException.class);
    }

    private static String uniqueEmail() {
        return "test-" + UUID.randomUUID() + "@example.com";
    }
}
