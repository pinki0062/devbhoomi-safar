import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const backend = readFileSync(new URL('../src/services/backend.js', import.meta.url), 'utf8');
const migration = readFileSync(new URL('../supabase/pending/hotel_owner_phone_column_privacy.sql', import.meta.url), 'utf8');
test('hotel read projections exclude the contact number and keep room relation', () => {
  const cols = backend.match(/const HOTEL_NON_CONTACT_COLUMNS = '([^']+)'/)[1];
  assert(!cols.split(',').includes('owner_phone'));
  assert(cols.split(',').includes('owner_id'));
  assert.match(backend, /\.select\(HOTEL_NON_CONTACT_COLUMNS \+ ',hotel_rooms\(\*\)'\)/);
  assert.match(backend, /\.select\(HOTEL_NON_CONTACT_COLUMNS\)\.single\(\)/);
  assert.doesNotMatch(backend, /from\('hotels'\)\.select\('\*/);
});
test('column grants remove broad hotel reads without changing insert or RLS', () => {
  assert.match(migration, /REVOKE SELECT ON public\.hotels FROM PUBLIC, anon, authenticated/);
  assert.match(migration, /REVOKE SELECT \(owner_phone\)/);
  const cols = migration.match(/GRANT SELECT \(([^)]+)\)/)[1];
  assert.equal(cols, backend.match(/const HOTEL_NON_CONTACT_COLUMNS = '([^']+)'/)[1]);
  assert.doesNotMatch(migration, /REVOKE (?:ALL|INSERT)|DROP POLICY|DISABLE ROW LEVEL SECURITY/i);
});
