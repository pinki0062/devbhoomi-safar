-- Align complaint submission RLS with the table default and Admin workflow.
-- Existing default and Admin status RPC use 'pending'; the old INSERT policy
-- incorrectly required 'open', causing normal customer submissions to fail.
DROP POLICY IF EXISTS "Users can submit own complaints" ON public.complaints;
CREATE POLICY "Users can submit own complaints"
ON public.complaints
FOR INSERT TO authenticated
WITH CHECK (
  submitted_by = (SELECT auth.uid())
  AND status = 'pending'
  AND assigned_to IS NULL
  AND length(trim(subject)) BETWEEN 1 AND 160
  AND length(trim(description)) BETWEEN 1 AND 4000
);
