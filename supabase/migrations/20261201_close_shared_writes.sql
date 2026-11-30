-- Close shared writes that any signed-in user could reach.
-- Service role bypasses RLS, so webhooks and admin server actions keep working.
-- Requires public.is_current_user_admin() from 20261130.
-- Paste into ELEKTROSMART LIVE. Do not use supabase db push.

-- Payments: the old "service role" policy is FOR ALL USING (true) with no role limit.
DROP POLICY IF EXISTS "Service role has full access" ON public.payments;

-- Invoices: open insert/update. Writes already go through the service role.
DROP POLICY IF EXISTS "Service role can insert subscription invoices" ON public.subscription_invoices;
DROP POLICY IF EXISTS "Service role can update subscription invoices" ON public.subscription_invoices;

-- Notifications: a user may not drop a message into someone else's bell.
DROP POLICY IF EXISTS "Service can insert notifications" ON public.notifications;
CREATE POLICY "notifications_insert_own" ON public.notifications
  FOR INSERT TO authenticated
  WITH CHECK (user_id = (SELECT auth.uid()));

-- A user may record their own AI usage. They may not write a row for someone else.
DROP POLICY IF EXISTS "Service role can insert AI usage" ON public.ai_usage;
CREATE POLICY "ai_usage_insert_own" ON public.ai_usage
  FOR INSERT TO authenticated
  WITH CHECK (user_id = (SELECT auth.uid()));

-- Shared zestaw links: a user may edit links only on their own catalog item.
DROP POLICY IF EXISTS "catalog_assemblies_all" ON public.catalog_assemblies;
DROP POLICY IF EXISTS "catalog_assemblies_select" ON public.catalog_assemblies;
CREATE POLICY "catalog_assemblies_select" ON public.catalog_assemblies
  FOR SELECT USING (true);
CREATE POLICY "catalog_assemblies_write" ON public.catalog_assemblies
  FOR ALL TO authenticated
  USING (
    public.is_current_user_admin()
    OR EXISTS (
      SELECT 1 FROM public.catalog_items parent
      WHERE parent.id = catalog_assemblies.parent_item_id
        AND parent.user_id = (SELECT auth.uid())
    )
  )
  WITH CHECK (
    public.is_current_user_admin()
    OR EXISTS (
      SELECT 1 FROM public.catalog_items parent
      WHERE parent.id = catalog_assemblies.parent_item_id
        AND parent.user_id = (SELECT auth.uid())
    )
  );

-- A member may accept or decline. They may not move the row onto another project
-- or raise their own role. The project owner may change role and status.
CREATE OR REPLACE FUNCTION public.protect_project_member_row()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL OR auth.role() = 'service_role' THEN
    RETURN NEW;
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.projects
    WHERE id = OLD.project_id AND user_id = auth.uid()
  ) THEN
    IF NEW.project_id IS DISTINCT FROM OLD.project_id
       OR NEW.user_id IS DISTINCT FROM OLD.user_id THEN
      RAISE EXCEPTION 'owner cannot move a membership to another project';
    END IF;
    RETURN NEW;
  END IF;

  IF OLD.user_id = auth.uid() THEN
    IF NEW.project_id IS DISTINCT FROM OLD.project_id
       OR NEW.user_id IS DISTINCT FROM OLD.user_id
       OR NEW.role IS DISTINCT FROM OLD.role THEN
      RAISE EXCEPTION 'a member cannot change project or role';
    END IF;
    RETURN NEW;
  END IF;

  RAISE EXCEPTION 'not allowed to change this membership';
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_project_member_row ON public.project_members;
CREATE TRIGGER trg_protect_project_member_row
  BEFORE UPDATE ON public.project_members
  FOR EACH ROW
  EXECUTE FUNCTION public.protect_project_member_row();

CREATE OR REPLACE FUNCTION public.get_project_members_list(p_project_id UUID)
RETURNS TABLE (
  id UUID,
  project_id UUID,
  user_id UUID,
  role TEXT,
  status TEXT,
  invited_by UUID,
  invited_at TIMESTAMPTZ,
  accepted_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role'
     AND NOT public.is_current_user_admin()
     AND NOT EXISTS (
       SELECT 1 FROM public.projects p
       WHERE p.id = p_project_id AND p.user_id = auth.uid()
     )
     AND NOT EXISTS (
       SELECT 1 FROM public.project_members m
       WHERE m.project_id = p_project_id AND m.user_id = auth.uid()
     ) THEN
    RETURN;
  END IF;

  RETURN QUERY
  SELECT
    pm.id, pm.project_id, pm.user_id, pm.role, pm.status,
    pm.invited_by, pm.invited_at, pm.accepted_at, pm.updated_at
  FROM public.project_members pm
  WHERE pm.project_id = p_project_id
  ORDER BY pm.invited_at ASC;
END;
$$;

CREATE OR REPLACE FUNCTION public.check_existing_member(p_project_id UUID, p_user_id UUID)
RETURNS TABLE (id UUID, status TEXT, role TEXT)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role'
     AND NOT public.is_current_user_admin()
     AND NOT EXISTS (
       SELECT 1 FROM public.projects p
       WHERE p.id = p_project_id AND p.user_id = auth.uid()
     )
     AND NOT EXISTS (
       SELECT 1 FROM public.project_members m
       WHERE m.project_id = p_project_id AND m.user_id = auth.uid()
     ) THEN
    RETURN;
  END IF;

  RETURN QUERY
  SELECT pm.id, pm.status, pm.role
  FROM public.project_members pm
  WHERE pm.project_id = p_project_id AND pm.user_id = p_user_id
  LIMIT 1;
END;
$$;

-- Monthly AI count is the caller's own count, unless an admin asks.
CREATE OR REPLACE FUNCTION public.get_monthly_ai_usage(
  p_user_id UUID,
  p_feature TEXT DEFAULT NULL
)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  usage_count INTEGER;
  target UUID;
BEGIN
  target := p_user_id;
  IF auth.role() IS DISTINCT FROM 'service_role'
     AND NOT public.is_current_user_admin() THEN
    target := auth.uid();
  END IF;
  IF target IS NULL THEN
    RETURN 0;
  END IF;

  SELECT COUNT(*) INTO usage_count
  FROM public.ai_usage
  WHERE user_id = target
    AND created_at >= DATE_TRUNC('month', NOW())
    AND (p_feature IS NULL OR feature = p_feature)
    AND success = true;

  RETURN usage_count;
END;
$$;

-- These wipe or read every customer's rows. The admin screens now call them
-- with the service role, after an admin check in the app.
DO $$
BEGIN
  IF to_regprocedure('public.admin_delete_all_catalog_items()') IS NOT NULL THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.admin_delete_all_catalog_items() FROM PUBLIC, anon, authenticated';
  END IF;
  IF to_regprocedure('public.simulate_market_volatility()') IS NOT NULL THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.simulate_market_volatility() FROM PUBLIC, anon, authenticated';
  END IF;
  IF to_regprocedure('public.generate_full_catalog()') IS NOT NULL THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.generate_full_catalog() FROM PUBLIC, anon, authenticated';
  END IF;
  IF to_regprocedure('public.get_custom_items_analytics()') IS NOT NULL THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.get_custom_items_analytics() FROM PUBLIC, anon, authenticated';
  END IF;
  IF to_regprocedure('public.get_price_deviation_analytics()') IS NOT NULL THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.get_price_deviation_analytics() FROM PUBLIC, anon, authenticated';
  END IF;
  IF to_regprocedure('public.get_ai_usage_stats(uuid)') IS NOT NULL THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.get_ai_usage_stats(uuid) FROM PUBLIC, anon, authenticated';
  END IF;
  IF to_regprocedure('public.get_user_project_ids(uuid)') IS NOT NULL THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.get_user_project_ids(uuid) FROM PUBLIC, anon, authenticated';
  END IF;
END $$;
