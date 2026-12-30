package io.github.edymihai.petowner.careplan;

import static org.assertj.core.api.Assertions.assertThat;

import io.github.edymihai.petowner.account.Account;
import io.github.edymihai.petowner.account.JdbcAccountDirectory;
import io.github.edymihai.petowner.account.Role;
import io.github.edymihai.petowner.pet.JdbcPetRegister;
import io.github.edymihai.petowner.pet.Pet;
import io.github.edymihai.petowner.pet.Species;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.transaction.annotation.Transactional;

// Runs against the real database. Every test is rolled back, and none assumes empty tables.
@SpringBootTest
@Transactional
class JdbcCarePlanBookTest {

    private static final LocalDate START = LocalDate.of(2026, 1, 10);
    private static final LocalDate END = LocalDate.of(2026, 12, 10);
    private static final LocalDate GIVEN = LocalDate.of(2026, 2, 9);

    @Autowired
    private JdbcCarePlanBook book;

    @Autowired
    private JdbcPetRegister pets;

    @Autowired
    private JdbcAccountDirectory accounts;

    private long ownerId;
    private long petId;

    @BeforeEach
    void createOwnerAndPet() {
        String email = "test-" + UUID.randomUUID() + "@example.com";
        ownerId = accounts.save(new Account("Ana", email, Role.OWNER)).getId();
        petId = newPet("Tom");
    }

    @Test
    void aOneOffPlanReadsBackUnchanged() {
        CarePlan saved = book.save(
                new CarePlan(petId, "Rabies", PlanKind.VACCINE, START, null, null, null));

        assertThat(saved.getId()).isPositive();
        CarePlan found = book.findById(saved.getId()).orElseThrow();
        assertThat(found).usingRecursiveComparison().isEqualTo(saved);
        assertThat(found.getIntervalDays()).isNull();
        assertThat(found.getEndDate()).isNull();
        assertThat(found.getLastGivenDate()).isNull();
    }

    @Test
    void aRecurringPlanReadsBackUnchanged() {
        CarePlan saved = book.save(
                new CarePlan(petId, "Deworming", PlanKind.PARASITE_TREATMENT, START, 30, END, GIVEN));

        CarePlan found = book.findById(saved.getId()).orElseThrow();

        assertThat(found).usingRecursiveComparison().isEqualTo(saved);
    }

    @Test
    void savingAfterMarkGivenKeepsTheLastGivenDate() {
        CarePlan plan = book.save(
                new CarePlan(petId, "Pill", PlanKind.MEDICATION, START, 30, null, null));
        long id = plan.getId();

        plan.markGiven(GIVEN, GIVEN);
        book.save(plan);

        assertThat(plan.getId()).isEqualTo(id);
        assertThat(book.findByPetId(petId)).singleElement().satisfies(found -> {
            assertThat(found.getId()).isEqualTo(id);
            assertThat(found.getLastGivenDate()).isEqualTo(GIVEN);
        });
    }

    @Test
    void findByPetIdReturnsOnlyThatPetsPlansOrderedById() {
        CarePlan first = book.save(plan(petId, "First"));
        CarePlan second = book.save(plan(petId, "Second"));
        book.save(plan(newPet("Kit"), "Other"));
        // An updated row moves inside the table, so only ORDER BY keeps it first.
        book.save(first);

        assertThat(book.findByPetId(petId))
                .extracting(CarePlan::getId)
                .containsExactly(first.getId(), second.getId());
    }

    @Test
    void deleteByPetIdLeavesOtherPetsPlans() {
        book.save(plan(petId, "Tom's"));
        long otherPet = newPet("Kit");
        CarePlan kept = book.save(plan(otherPet, "Kit's"));

        book.deleteByPetId(petId);

        assertThat(book.findByPetId(petId)).isEmpty();
        assertThat(book.findByPetId(otherPet))
                .extracting(CarePlan::getId)
                .containsExactly(kept.getId());
    }

    @Test
    void findByIdIsEmptyWhenThereIsNoRow() {
        assertThat(book.findById(-1)).isEmpty();
    }

    private long newPet(String name) {
        return pets.save(new Pet(name, Species.CAT, null, null, ownerId, START)).getId();
    }

    private static CarePlan plan(long petId, String title) {
        return new CarePlan(petId, title, PlanKind.CHECKUP, START, null, null, null);
    }
}
