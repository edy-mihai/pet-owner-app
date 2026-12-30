package io.github.edymihai.petowner.pet;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.entry;

import io.github.edymihai.petowner.account.Account;
import io.github.edymihai.petowner.account.JdbcAccountDirectory;
import io.github.edymihai.petowner.account.Role;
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
class JdbcPetRegisterTest {

    private static final LocalDate BORN = LocalDate.of(2020, 5, 17);
    private static final LocalDate FIRST_DAY = LocalDate.of(2024, 1, 1);
    private static final LocalDate LATER_DAY = LocalDate.of(2025, 6, 30);

    @Autowired
    private JdbcPetRegister register;

    @Autowired
    private JdbcAccountDirectory accounts;

    private long ana;
    private long bob;

    @BeforeEach
    void createOwners() {
        ana = newOwner("Ana");
        bob = newOwner("Bob");
    }

    @Test
    void saveAssignsAnIdAndFindByIdReadsThePetBack() {
        Pet saved = register.save(new Pet("Tom", Species.CAT, BORN, "Shy", ana, FIRST_DAY));

        assertThat(saved.getId()).isPositive();
        Pet found = register.findById(saved.getId()).orElseThrow();
        assertThat(found.getId()).isEqualTo(saved.getId());
        assertThat(found.getName()).isEqualTo("Tom");
        assertThat(found.getSpecies()).isEqualTo(Species.CAT);
        assertThat(found.getBirthDate()).isEqualTo(BORN);
        assertThat(found.getNotes()).isEqualTo("Shy");
        assertThat(found.getOwners()).containsOnly(entry(ana, FIRST_DAY));
    }

    @Test
    void findByOwnerReturnsEveryOwnerOfTheMatchingPets() {
        Pet shared = new Pet("Tom", Species.CAT, BORN, null, ana, FIRST_DAY);
        shared.addOwner(bob, LATER_DAY);
        register.save(shared);
        Pet anasOwn = register.save(new Pet("Kit", Species.DOG, null, null, ana, FIRST_DAY));

        assertThat(register.findByOwner(bob)).singleElement().satisfies(found -> {
            assertThat(found.getId()).isEqualTo(shared.getId());
            assertThat(found.getOwners()).containsOnly(entry(ana, FIRST_DAY), entry(bob, LATER_DAY));
        });
        assertThat(register.findByOwner(ana))
                .extracting(Pet::getId)
                .containsExactly(shared.getId(), anasOwn.getId());
    }

    @Test
    void savingAfterRemovingAnOwnerDropsThatOwner() {
        Pet pet = new Pet("Tom", Species.CAT, null, null, ana, FIRST_DAY);
        pet.addOwner(bob, LATER_DAY);
        register.save(pet);

        pet.removeOwner(ana);
        register.save(pet);

        assertThat(register.findById(pet.getId()).orElseThrow().getOwners())
                .containsOnly(entry(bob, LATER_DAY));
        assertThat(register.findByOwner(ana)).isEmpty();
    }

    @Test
    void savingAnExistingPetUpdatesItsOwnersWithoutCreatingAnotherPet() {
        Pet pet = register.save(new Pet("Tom", Species.CAT, null, null, ana, FIRST_DAY));
        long id = pet.getId();

        pet.addOwner(bob, LATER_DAY);
        register.save(pet);

        assertThat(pet.getId()).isEqualTo(id);
        assertThat(register.findByOwner(ana)).singleElement().satisfies(found -> {
            assertThat(found.getId()).isEqualTo(id);
            assertThat(found.getOwners()).containsOnlyKeys(ana, bob);
        });
    }

    @Test
    void birthDateAndNotesMayBeNull() {
        Pet saved = register.save(new Pet("Tom", Species.OTHER, null, null, ana, FIRST_DAY));

        Pet found = register.findById(saved.getId()).orElseThrow();

        assertThat(found.getBirthDate()).isNull();
        assertThat(found.getNotes()).isNull();
    }

    // Bob has the larger id but the earlier date, so Bob's row must build the Pet:
    // a birth date between the two dates would fail the constructor's check otherwise.
    @Test
    void aPetIsRebuiltFromItsEarliestOwner() {
        Pet pet = new Pet("Tom", Species.CAT, FIRST_DAY, null, bob, FIRST_DAY);
        pet.addOwner(ana, LATER_DAY);
        register.save(pet);

        assertThat(register.findById(pet.getId()).orElseThrow().getOwners())
                .containsOnly(entry(bob, FIRST_DAY), entry(ana, LATER_DAY));
    }

    @Test
    void listContainsTheSavedPets() {
        Pet tom = register.save(new Pet("Tom", Species.CAT, null, null, ana, FIRST_DAY));
        Pet kit = register.save(new Pet("Kit", Species.DOG, null, null, bob, FIRST_DAY));

        assertThat(register.list())
                .extracting(Pet::getId)
                .contains(tom.getId(), kit.getId());
    }

    @Test
    void findByIdIsEmptyWhenThereIsNoRow() {
        assertThat(register.findById(-1)).isEmpty();
    }

    @Test
    void deleteRemovesThePetAndItsOwnerships() {
        Pet pet = register.save(new Pet("Tom", Species.CAT, null, null, ana, FIRST_DAY));

        register.delete(pet.getId());

        assertThat(register.findById(pet.getId())).isEmpty();
        assertThat(register.findByOwner(ana)).isEmpty();
    }

    private long newOwner(String name) {
        String email = "test-" + UUID.randomUUID() + "@example.com";
        return accounts.save(new Account(name, email, Role.OWNER)).getId();
    }
}
