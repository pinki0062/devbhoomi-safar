# Devbhoomi Safar — OTP & Sharing Safety Test Matrix

Status: Test design only. No test has been executed by this document.
Target: isolated staging/test project and dedicated test accounts only.
Production safety: Do not create fake bookings, OTP challenges, seat reservations, or test users in production.

## Preconditions
- Confirm the staging Supabase project and app build are isolated from production.
- Use dedicated Customer, Driver, and Hotel Owner accounts with approved test fixtures.
- Use a test SMS provider/approved sandbox for Parcel OTP. Never expose provider secrets.
- Keep Login OTP, Taxi Ride OTP, Hotel Check-in OTP, and Parcel Pickup/Delivery OTP independent.
- Record test run ID, app commit, Edge Function versions, environment, expected result, actual result, and evidence. Mask phone numbers and personal data.

## A. Taxi Ride Start OTP
| ID | Scenario | Expected result | Execution |
|---|---|---|---|
| TAXI-01 | Assigned customer generates OTP after driver accepts / is arriving | Challenge created; OTP shown only to customer; 5-minute expiry | NOT RUN |
| TAXI-02 | Unassigned customer requests generation | Rejected; no challenge disclosed | NOT RUN |
| TAXI-03 | Wrong OTP entered by assigned driver | Rejected; attempts increment; no ride transition | NOT RUN |
| TAXI-04 | Five wrong attempts | Further verification rejected with attempt limit | NOT RUN |
| TAXI-05 | Expired OTP | Rejected; ride remains not ongoing | NOT RUN |
| TAXI-06 | Correct OTP from assigned driver | Ride transitions to ongoing; challenge consumed atomically | NOT RUN |
| TAXI-07 | Same OTP replay | Rejected as already used | NOT RUN |
| TAXI-08 | Different driver verifies | Rejected as forbidden | NOT RUN |
| TAXI-09 | Rapid resend | 60-second resend throttle enforced | NOT RUN |

## B. Hotel Check-in OTP
| ID | Scenario | Expected result | Execution |
|---|---|---|---|
| HOTEL-01 | Customer generates OTP for confirmed booking on check-in date | Challenge created and OTP shown to customer | NOT RUN |
| HOTEL-02 | Pending/unconfirmed booking | Rejected | NOT RUN |
| HOTEL-03 | Request before/after check-in date (Asia/Kolkata) | Rejected | NOT RUN |
| HOTEL-04 | Wrong hotel owner verifies | Rejected as forbidden | NOT RUN |
| HOTEL-05 | Wrong OTP repeated five times | Attempt limit enforced | NOT RUN |
| HOTEL-06 | Expired OTP | Rejected | NOT RUN |
| HOTEL-07 | Correct OTP by booking's owner | Verified once; audit event written | NOT RUN |
| HOTEL-08 | Replay after success | Rejected as already used | NOT RUN |
| HOTEL-09 | Rapid resend | 60-second resend throttle enforced | NOT RUN |

## C. Parcel Pickup and Delivery OTP
| ID | Scenario | Expected result | Execution |
|---|---|---|---|
| PARCEL-01 | Assigned approved driver requests Pickup OTP for accepted parcel | OTP sent to sender through configured test provider | NOT RUN |
| PARCEL-02 | Unapproved/unassigned driver requests OTP | Rejected; no OTP sent | NOT RUN |
| PARCEL-03 | Wrong Pickup OTP | Rejected; attempt count increments | NOT RUN |
| PARCEL-04 | Correct Pickup OTP | Status changes accepted → picked_up once | NOT RUN |
| PARCEL-05 | Delivery OTP requested before in_transit | Rejected | NOT RUN |
| PARCEL-06 | Correct Delivery OTP without photo/signature | Rejected; parcel remains in_transit | NOT RUN |
| PARCEL-07 | Delivery proof path belongs to another user | Rejected | NOT RUN |
| PARCEL-08 | Valid OTP + driver-owned photo + signature | Status changes in_transit → delivered; audit event written | NOT RUN |
| PARCEL-09 | OTP replay / sixth attempt / expired OTP | Rejected | NOT RUN |
| PARCEL-10 | Pickup OTP replayed as Delivery OTP | Rejected; challenge types remain separate | NOT RUN |
| PARCEL-11 | Rapid resend | 60-second resend throttle enforced | NOT RUN |

## D. Sharing Seat Reservation
| ID | Scenario | Expected result | Execution |
|---|---|---|---|
| SHARE-01 | Customer requests one available seat code | One pending booking; selected seat becomes pending | NOT RUN |
| SHARE-02 | Same seat code repeated in one request | Request rejected before RPC | NOT RUN |
| SHARE-03 | Two customers concurrently request the same seat | At most one succeeds; other receives unavailable/conflict; no duplicate allocation | NOT RUN |
| SHARE-04 | Customer requests already pending/confirmed/closed seat | Rejected | NOT RUN |
| SHARE-05 | Request includes a seat code from another trip | Rejected; no cross-trip allocation | NOT RUN |
| SHARE-06 | Empty seat list / blank seat code | Rejected | NOT RUN |
| SHARE-07 | Booking fails after seat lock/allocation step | Entire transaction rolls back; no orphan pending seat | NOT RUN |
| SHARE-08 | Customer attempts legacy count-only RPC directly | Permission denied for authenticated role | NOT RUN |
| SHARE-09 | Valid seat booking with home pickup | Address and distance validation; booking and seat inventory consistent | NOT RUN |

## E. Test execution rules
1. Run negative tests before positive tests, using disposable fixtures.
2. For concurrency, use two independent authenticated sessions and synchronize requests; capture both responses and final seat inventory.
3. Verify database state and audit rows after each state-changing test.
4. Never manually edit OTP challenge rows to manufacture success.
5. Never use real customer phone numbers or real payment methods.
6. Mark PASS only with request/response evidence plus database-state verification. Mark BLOCKED if staging, test identities, provider sandbox, or device is unavailable.
7. After staging tests, perform a limited physical-device smoke test. Do not infer device PASS from SQL inspection.

## Current known baseline (static inspection, not execution)
- Taxi and Hotel verification RPCs lock challenge rows, enforce expiry, five-attempt limits and one-time use.
- Parcel verification RPC locks challenge rows, enforces driver/route/status/proof checks, five-attempt limits and one-time use.
- Sharing seat-number RPC locks the trip and checks seat availability before and after allocation.
- The legacy count-only Sharing RPC is not executable by authenticated or anon roles in the inspected live project.
- Static inspection does not prove end-to-end behavior. All cases above remain NOT RUN until executed in isolated staging.
