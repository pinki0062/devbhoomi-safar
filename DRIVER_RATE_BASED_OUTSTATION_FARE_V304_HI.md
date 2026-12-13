# Driver Rate-Based Outstation Fare — v304

- Vehicle registration captures Plain ₹/km, Hill ₹/km, and Waiting Charge ₹/hour.
- Sharing Trip no longer asks the driver to type a total fare. The server calculates whole-vehicle fare as verified road distance × the registered vehicle Hill ₹/km rate.
- Seat fare is locked at departure cutoff using the confirmed passenger count; e.g. ₹3,000 ÷ 5 = ₹600, ₹3,000 ÷ 7 = ₹428.57.
- Outstation Personal quote uses the nearest eligible driver's Hill ₹/km rate × verified road distance.
- Waiting charge is stored per vehicle for future waiting-time calculation.
- Service scope requirement: Uttarakhand only, across all districts/localities. Full route endpoint state validation remains to be completed before calling this release final.
