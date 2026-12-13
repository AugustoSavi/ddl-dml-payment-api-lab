-- Example DML for local/dev data (never run against production blindly).
-- user_hash = SHA256 hex of the user id. SHA256('alice') =
-- 2bd806c97f0e00af1a1fc3328fa763a9269723c8db8fac4f93af71db186d6e90
-- (computed by the app at runtime; shown here only to seed examples).

-- Credit: +10000 cents for 'alice'
INSERT INTO ledger_entries (user_hash, direction, amount_cents, idempotency_key)
VALUES ('2bd806c97f0e00af1a1fc3328fa763a9269723c8db8fac4f93af71db186d6e90',
        'in', 10000, UUID());

-- Debit: -2500 cents for 'alice'
INSERT INTO ledger_entries (user_hash, direction, amount_cents, idempotency_key)
VALUES ('2bd806c97f0e00af1a1fc3328fa763a9269723c8db8fac4f93af71db186d6e90',
        'out', 2500, UUID());

-- Balance check for 'alice' (expect 7500)
SELECT COALESCE(SUM(CASE WHEN direction = 'in' THEN amount_cents
                         ELSE -amount_cents END), 0) AS balance_cents
FROM ledger_entries
WHERE user_hash = '2bd806c97f0e00af1a1fc3328fa763a9269723c8db8fac4f93af71db186d6e90';
