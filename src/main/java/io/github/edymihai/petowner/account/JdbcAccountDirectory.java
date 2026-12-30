package io.github.edymihai.petowner.account;

import io.github.edymihai.petowner.DuplicateEmailException;

import org.springframework.dao.DuplicateKeyException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

/** Accounts stored in the PostgreSQL {@code account} table. */
@Repository
public class JdbcAccountDirectory implements AccountDirectory {

    // Adds one account and returns the id the database generated for it.
    private static final String INSERT_SQL = """
            INSERT INTO account (name, email, role)
            VALUES (?, ?, ?)
            RETURNING id
            """;

    // Replaces the name, e-mail and role of the account with the given id.
    private static final String UPDATE_SQL = """
            UPDATE account
            SET name = ?, email = ?, role = ?
            WHERE id = ?
            """;

    // Reads the account with the given id (no row if there is none).
    private static final String SELECT_BY_ID_SQL = """
            SELECT id, name, email, role
            FROM account
            WHERE id = ?
            """;

    // Reads all accounts, oldest id first.
    private static final String SELECT_ALL_SQL = """
            SELECT id, name, email, role
            FROM account
            ORDER BY id
            """;

    // Removes the account with the given id.
    private static final String DELETE_SQL = """
            DELETE FROM account
            WHERE id = ?
            """;

    private static final RowMapper<Account> ACCOUNT_MAPPER = (rs, rowNum) -> {
        Account account = new Account(
                rs.getString("name"),
                rs.getString("email"),
                Role.valueOf(rs.getString("role")));
        account.assignId(rs.getLong("id"));
        return account;
    };

    private final JdbcTemplate jdbcTemplate;

    public JdbcAccountDirectory(JdbcTemplate jdbcTemplate) {
        this.jdbcTemplate = jdbcTemplate;
    }

    @Override
    public Account save(Account account) {
        try {
            if (account.getId() == 0) {
                long id = jdbcTemplate.queryForObject(INSERT_SQL, Long.class,
                        account.getName(), account.getEmail(), account.getRole().name());
                account.assignId(id);
            } else {
                jdbcTemplate.update(UPDATE_SQL,
                        account.getName(), account.getEmail(), account.getRole().name(), account.getId());
            }
        } catch (DuplicateKeyException e) {
            DuplicateEmailException duplicate = new DuplicateEmailException(account.getEmail());
            duplicate.initCause(e);
            throw duplicate;
        }
        return account;
    }

    @Override
    public Optional<Account> findById(long id) {
        return jdbcTemplate.query(SELECT_BY_ID_SQL, ACCOUNT_MAPPER, id).stream().findFirst();
    }

    @Override
    public List<Account> list() {
        return jdbcTemplate.query(SELECT_ALL_SQL, ACCOUNT_MAPPER);
    }

    @Override
    public void delete(long id) {
        jdbcTemplate.update(DELETE_SQL, id);
    }
}
