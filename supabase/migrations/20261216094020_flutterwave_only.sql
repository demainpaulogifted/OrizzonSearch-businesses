-- Forward migration: Flutterwave only
-- Preserve all historical transaction data.
-- Disable / remove non-Flutterwave gateway configurations.

-- 1. Disable any non-Flutterwave gateways
UPDATE payment_gateways
SET is_enabled = false
WHERE provider <> 'flutterwave';

-- 2. Drop credentials that belong to non-Flutterwave gateways
DELETE FROM payment_credentials
WHERE gateway_id IN (
  SELECT id FROM payment_gateways WHERE provider <> 'flutterwave'
);

-- 3. Remove the obsolete gateway rows themselves
-- (transactions keep their historical gateway_id reference or become null if you prefer)
DELETE FROM payment_gateways
WHERE provider <> 'flutterwave';

-- 4. Tighten the check constraint so only Flutterwave can be inserted going forward
ALTER TABLE payment_gateways
  DROP CONSTRAINT IF EXISTS payment_gateways_provider_check;

ALTER TABLE payment_gateways
  ADD CONSTRAINT payment_gateways_provider_check
  CHECK (provider = 'flutterwave');

-- 5. Optional safety: ensure at least one Flutterwave row can exist
-- (you still configure credentials via admin / env)
