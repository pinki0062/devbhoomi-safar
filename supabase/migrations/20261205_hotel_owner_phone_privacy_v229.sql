-- Customer/Owner communication is in-app only. Never expose hotel owner phone details.
 drop function if exists public.customer_get_confirmed_hotel_owner_contact(uuid);
