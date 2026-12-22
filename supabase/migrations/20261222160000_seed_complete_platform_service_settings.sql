-- Seed the complete customer-facing service catalogue for Devbhoomi Safar.
-- Existing Admin choices are preserved: only missing keys are inserted.
-- Tour Operator is intentionally excluded; Devbhoomi Safar publishes its own tour packages.

INSERT INTO public.platform_service_settings (service_key, enabled, customer_message)
VALUES
  ('hotel', true, ''),
  ('tour_packages', true, ''),
  ('local_taxi', false, 'यह सेवा Devbhoomi Safar पर शीघ्र शुरू होगी।'),
  ('outstation_taxi', false, 'यह सेवा Devbhoomi Safar पर शीघ्र शुरू होगी।'),
  ('sharing_taxi', false, 'यह सेवा Devbhoomi Safar पर शीघ्र शुरू होगी।'),
  ('parcel', false, 'यह सेवा Devbhoomi Safar पर शीघ्र शुरू होगी।')
ON CONFLICT (service_key) DO NOTHING;
