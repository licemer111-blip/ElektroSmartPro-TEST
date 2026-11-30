-- A signed-in user keeps their own company profile.
-- They cannot grant themselves admin, PRO, a trial, or a Stripe subscription.
-- Other people's phone, NIP, address and bank account stay hidden.
-- Team and project colleagues can still see a name and an email.
-- An offer link is changed only by its owner. The public portal uses the service role.

CREATE OR REPLACE FUNCTION public.is_current_user_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = auth.uid()
      AND role = 'admin'
  );
$$;

REVOKE ALL ON FUNCTION public.is_current_user_admin() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_current_user_admin() TO authenticated;

CREATE OR REPLACE FUNCTION public.protect_profile_privileges()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  -- Stripe webhooks, trials and the admin panel use the service role.
  -- SQL run from the dashboard has no user jwt.
  IF auth.uid() IS NULL OR coalesce(auth.role(), '') = 'service_role' THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' THEN
    NEW.role := 'user';
    NEW.is_pro := false;
    NEW.max_projects := 3;
    NEW.stripe_customer_id := NULL;
    NEW.subscription_id := NULL;
    NEW.current_period_start := NULL;
    NEW.current_period_end := NULL;
    NEW.cancel_at_period_end := false;
    NEW.trial_started_at := NULL;
    NEW.trial_ends_at := NULL;
    NEW.ai_usage_count := 0;
    NEW.ai_usage_reset_at := NULL;
    RETURN NEW;
  END IF;

  NEW.role := OLD.role;
  NEW.is_pro := OLD.is_pro;
  NEW.max_projects := OLD.max_projects;
  NEW.stripe_customer_id := OLD.stripe_customer_id;
  NEW.subscription_id := OLD.subscription_id;
  NEW.current_period_start := OLD.current_period_start;
  NEW.current_period_end := OLD.current_period_end;
  NEW.cancel_at_period_end := OLD.cancel_at_period_end;
  NEW.trial_started_at := OLD.trial_started_at;
  NEW.trial_ends_at := OLD.trial_ends_at;
  NEW.ai_usage_count := OLD.ai_usage_count;
  NEW.ai_usage_reset_at := OLD.ai_usage_reset_at;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_profile_privileges ON public.profiles;
CREATE TRIGGER trg_protect_profile_privileges
  BEFORE INSERT OR UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.protect_profile_privileges();

DROP POLICY IF EXISTS "profiles_select" ON public.profiles;
DROP POLICY IF EXISTS "Allow authenticated users to read profiles" ON public.profiles;
DROP POLICY IF EXISTS "Authenticated users can view all profiles" ON public.profiles;
DROP POLICY IF EXISTS "Admins can view all profiles" ON public.profiles;
DROP POLICY IF EXISTS "Users can view own profile" ON public.profiles;

CREATE POLICY "profiles_select" ON public.profiles
  FOR SELECT
  USING (
    id = (SELECT auth.uid())
    OR public.is_current_user_admin()
  );

CREATE OR REPLACE FUNCTION public.profile_cards(p_ids uuid[])
RETURNS TABLE (
  id uuid,
  full_name text,
  company_name text,
  email text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT p.id, p.full_name, p.company_name, p.email
  FROM public.profiles p
  WHERE coalesce(cardinality(p_ids), 0) BETWEEN 1 AND 200
    AND p.id = ANY (p_ids)
    AND (
      p.id = auth.uid()
      OR public.is_current_user_admin()
      OR EXISTS (
        SELECT 1
        FROM public.team_members me
        JOIN public.team_members them ON them.team_id = me.team_id
        WHERE me.user_id = auth.uid()
          AND me.status = 'active'
          AND them.user_id = p.id
          AND them.status = 'active'
      )
      OR EXISTS (
        SELECT 1
        FROM public.project_members me
        WHERE me.user_id = auth.uid()
          AND me.status IN ('active', 'pending')
          AND me.invited_by = p.id
      )
      OR EXISTS (
        SELECT 1
        FROM public.projects pr
        JOIN public.project_members me ON me.project_id = pr.id
        WHERE me.user_id = auth.uid()
          AND me.status = 'active'
          AND pr.user_id = p.id
      )
      OR EXISTS (
        SELECT 1
        FROM public.projects pr
        JOIN public.project_members them ON them.project_id = pr.id
        WHERE pr.user_id = auth.uid()
          AND them.user_id = p.id
          AND them.status IN ('active', 'pending')
      )
      OR EXISTS (
        SELECT 1
        FROM public.team_invitations inv
        WHERE inv.invited_by = p.id
          AND inv.status = 'pending'
          AND lower(inv.email) = lower(coalesce(auth.jwt() ->> 'email', ''))
      )
    );
$$;

REVOKE ALL ON FUNCTION public.profile_cards(uuid[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.profile_cards(uuid[]) TO authenticated;

DROP POLICY IF EXISTS "offer_links_update" ON public.offer_links;
CREATE POLICY "offer_links_update" ON public.offer_links
  FOR UPDATE
  USING (user_id = (SELECT auth.uid()))
  WITH CHECK (user_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS "offer_links_select" ON public.offer_links;
CREATE POLICY "offer_links_select" ON public.offer_links
  FOR SELECT
  USING (user_id = (SELECT auth.uid()));
