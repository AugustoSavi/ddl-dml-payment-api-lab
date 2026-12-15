-- Least-privilege grants for the application database user.
--
-- Run this file AS MARIADB ROOT (never as the 'payment' user):
--   mariadb -uroot -p"$MARIADB_ROOT_PASSWORD" < db/migration/V2__app_least_privilege.sql
--
-- The image bootstrap creates 'payment'@'%' with ALL PRIVILEGES ON payment.*.
-- The application only executes SELECT (idempotency lookup, balance,
-- recent entries) and INSERT ... RETURNING (append-only ledger), so revoke
-- everything else — notably DROP/ALTER/UPDATE/DELETE and GRANT OPTION.
REVOKE ALL PRIVILEGES ON payment.* FROM 'payment'@'%';
GRANT SELECT, INSERT ON payment.* TO 'payment'@'%';
FLUSH PRIVILEGES;
