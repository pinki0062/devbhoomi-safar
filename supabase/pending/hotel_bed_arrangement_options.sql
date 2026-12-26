-- Expand only bed arrangements; retain room category IDs, capacity bounds, pricing, RLS and booking guards.
begin;
alter table public.hotel_rooms drop constraint hotel_room_details_valid;
alter table public.hotel_rooms add constraint hotel_room_details_valid check (
  (max_adults is null and max_children is null and bed_type is null and air_conditioned is null and attached_bathroom is null and hot_water is null and gst_included is null and extra_bed_charge is null)
  or (max_adults is not null and max_adults between 1 and 100 and max_children is not null and max_children between 0 and 100
    and bed_type is not null and bed_type in ('single','double','two_single','king','queen','three_single','four_single','two_double','double_two_single','bunk') and air_conditioned is not null and attached_bathroom is not null
    and hot_water is not null and gst_included is not null and extra_bed_charge is not null and extra_bed_charge between 0 and 999999
    and price_per_night > 0 and price_per_night <= 999999 and total_inventory between 1 and 500 and room_type <> 'extra_bed')
);
commit;
