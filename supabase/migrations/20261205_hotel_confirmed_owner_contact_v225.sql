-- Customer owner contact is revealed only for their own confirmed hotel booking.
create or replace function public.customer_get_confirmed_hotel_owner_contact(p_group_id uuid)
returns table(owner_name text, owner_phone text, hotel_name text)
language plpgsql security definer set search_path=public,pg_temp
as $$
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  return query
  select h.owner_name, h.owner_phone, h.name
  from public.hotel_booking_groups bg
  join public.hotels h on h.id = bg.hotel_id
  where bg.id = p_group_id
    and bg.customer_id = auth.uid()
    and bg.booking_status = 'confirmed'
    and h.approval_status = 'approved';
  if not found then raise exception 'Owner contact is available only after hotel booking confirmation'; end if;
end;
$$;
revoke all on function public.customer_get_confirmed_hotel_owner_contact(uuid) from public;
grant execute on function public.customer_get_confirmed_hotel_owner_contact(uuid) to authenticated;
