-- HaLak : full database setup (schema only, no data). Run once on an empty Supabase project.
set check_function_bodies = off;
create extension if not exists pgcrypto with schema extensions;
create extension if not exists pg_cron;

-- ===== TABLES =====
create table public.users (
  id uuid primary key default gen_random_uuid(),
  username text not null,
  phone text,
  email text,
  password text,
  role text not null default 'rep',
  approved boolean not null default false,
  parent_id uuid references public.users(id) on delete set null,
  created_at timestamptz not null default now(),
  auth_id uuid,
  tracking_enabled boolean not null default true,
  last_seen timestamptz,
  constraint users_role_check check (role = any (array['admin','manager','supervisor','user','rep','follower','sender','demo-rep','dev-account']))
);

create table public.invoices (
  id bigserial primary key,
  m text,
  "اليومية" text,
  "الحالة" text,
  "المدفوع" numeric default 0,
  "عمولة المندوب" numeric default 0,
  "المندوب" text,
  "اسم العميل" text,
  "تليفون" text,
  "الهاتف" text,
  "هاتف بديل" text,
  "العنوان" text,
  "الزون" text,
  "المنتج" text,
  "الراسل" text,
  "كود الشحنة" text,
  "المبلغ" numeric default 0,
  "الصافي" numeric default 0,
  "الشحن" numeric default 0,
  "عدد" numeric default 1,
  "تقفيل" text,
  "نوع المندوب" text,
  "ملاحظات" text,
  "سبب الحالة" text,
  "تاريخ الاتصال" text,
  "تاريخ التحديث" text,
  "اسم الموظف" text,
  "ارشيف" boolean default false,
  "مؤرشف" boolean default false,
  "تتبع" boolean default false,
  "تفضيلات" text,
  created_at timestamptz not null default now(),
  user_id uuid references auth.users(id) on delete set null,
  "التاريخ" text,
  "حدث" text,
  "الموظف" text,
  "مندوب اخر" text
);

create table public.rep_call_logs (
  id bigint generated always as identity primary key,
  shipment_id text,
  shipment_code text,
  customer_name text,
  phone text not null,
  channel text not null default 'call',
  rep_name text not null,
  rep_phone text,
  sender_name text,
  duration_sec integer,
  outcome text,
  status_flag text not null default 'pending',
  created_at timestamptz not null default now(),
  daily text,
  actor_role text,
  actor_username text
);

create table public.rep_locations (
  id bigint generated always as identity primary key,
  rep_name text not null,
  rep_phone text,
  lat double precision not null,
  lng double precision not null,
  accuracy double precision,
  speed double precision,
  recorded_at timestamptz not null default now()
);

create table public.push_subscriptions (
  id bigint generated always as identity primary key,
  user_id text,
  username text,
  role text,
  endpoint text not null unique,
  p256dh text,
  auth text,
  created_at timestamptz not null default now()
);

create table public.shipment_audit_logs (
  id bigint generated always as identity primary key,
  shipment_id text not null,
  shipment_code text,
  customer_name text,
  rep_name text,
  actor_name text,
  action_type text not null default 'updated',
  changes jsonb not null default '[]'::jsonb,
  details jsonb not null default '{}'::jsonb,
  log_day date not null default ((now() at time zone 'Africa/Cairo'))::date,
  created_at timestamptz not null default now(),
  actor_role text,
  actor_username text
);

create table public.cell_colors (
  code text not null,
  col text not null,
  f text,
  b text,
  w boolean not null default false,
  updated_at timestamptz not null default now(),
  primary key (code, col),
  constraint cell_colors_f_chk check (f is null or f ~ '^#[0-9a-fA-F]{6}$'),
  constraint cell_colors_b_chk check (b is null or b ~ '^#[0-9a-fA-F]{6}$')
);

create table public.device_tokens (
  token_hash text primary key,
  user_id uuid not null,
  snapshot jsonb,
  created_at timestamptz not null default now(),
  last_seen timestamptz
);

-- ===== INDEXES =====
create index idx_users_parent_id on public.users (parent_id);
create index idx_users_phone on public.users (phone);
create index idx_users_username on public.users (username);
create index idx_users_email on public.users (email);
create unique index idx_users_phone_unique on public.users (phone) where phone is not null and phone <> '';
create unique index idx_users_email_unique on public.users (email) where email is not null and email <> '';
create unique index idx_users_auth_id_unique on public.users (auth_id) where auth_id is not null;
create index idx_users_role on public.users (role);
create index idx_rep_call_logs_created_at on public.rep_call_logs (created_at desc);
create index idx_rep_call_logs_rep_name on public.rep_call_logs (rep_name);
create index idx_rep_call_logs_sender_name on public.rep_call_logs (sender_name);
create unique index invoices_daily_code_uniq on public.invoices ("اليومية", "كود الشحنة");
create index idx_invoices_daily on public.invoices ("اليومية");
create index idx_invoices_status on public.invoices ("الحالة");
create index idx_invoices_rep on public.invoices ("المندوب");
create index idx_invoices_archive on public.invoices ("ارشيف");
create index idx_invoices_user_id on public.invoices (user_id);
create index idx_rep_locations_rep_time on public.rep_locations (rep_name, recorded_at desc);
create index idx_ship_audit_rep_day on public.shipment_audit_logs (rep_name, log_day desc, created_at desc);
create index idx_ship_audit_created on public.shipment_audit_logs (created_at desc);

-- ===== IDENTITY / ROLE HELPERS =====
create or replace function public.my_role() returns text language sql stable security definer set search_path to 'public' as $$
  select u.role from public.users u where u.auth_id = auth.uid() and coalesce(u.approved,false) limit 1 $$;
create or replace function public.my_names() returns text[] language sql stable security definer set search_path to 'public' as $$
  select coalesce(array_remove(array[u.username, u.phone, u.email], null), '{}')
  from public.users u where u.auth_id = auth.uid() and coalesce(u.approved,false) limit 1 $$;
create or replace function public.my_user_id() returns text language sql stable security definer set search_path to 'public' as $$
  select u.id::text from public.users u where u.auth_id = auth.uid() limit 1 $$;
create or replace function public.is_staff() returns boolean language sql stable security definer set search_path to 'public' as $$
  select coalesce(public.my_role() in ('admin','manager','supervisor','user'), false) $$;

-- ===== ACCOUNT FUNCTIONS =====
create or replace function public.login_email(p_identifier text) returns text language sql stable security definer set search_path to 'public' as $$
  select u.email from public.users u
  where u.email is not null and u.email <> ''
    and (u.phone = btrim(p_identifier) or lower(u.username) = lower(btrim(p_identifier)) or lower(u.email) = lower(btrim(p_identifier)))
  order by (u.phone = btrim(p_identifier)) desc
  limit 1;
$$;

create or replace function public.restore_account_lookup(p_phone text, p_name text)
returns table(username text, phone text, role text, approved boolean)
language sql stable security definer set search_path to 'public' as $$
  select u.username, u.phone, u.role, u.approved from public.users u
  where u.phone = btrim(p_phone) and lower(btrim(u.username)) = lower(btrim(p_name))
  limit 1;
$$;

create or replace function public.update_my_phone(p_phone text) returns void language plpgsql security definer set search_path to 'public' as $$
declare v text := btrim(coalesce(p_phone,''));
begin
  if auth.uid() is null then raise exception 'not authenticated'; end if;
  if v !~ '^[0-9+]{6,20}$' then raise exception 'invalid phone'; end if;
  update public.users set phone = v where auth_id = auth.uid();
end $$;

create or replace function public.touch_last_seen() returns void language sql security definer set search_path to 'public' as $$
  update public.users set last_seen = now() where auth_id = auth.uid();
$$;

create or replace function public.register_device() returns text language plpgsql security definer set search_path to 'public', 'extensions' as $$
declare t text; uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not authenticated'; end if;
  t := replace(gen_random_uuid()::text,'-','') || replace(gen_random_uuid()::text,'-','');
  insert into public.device_tokens(token_hash, user_id) values (encode(extensions.digest(t,'sha256'),'hex'), uid);
  delete from public.device_tokens where user_id = uid and created_at < now() - interval '90 days';
  return t;
end $$;

create or replace function public.unregister_device(p_token text) returns void language plpgsql security definer set search_path to 'public', 'extensions' as $$
begin
  delete from public.device_tokens
  where token_hash = encode(extensions.digest(p_token,'sha256'),'hex') and user_id = auth.uid();
end $$;

-- ===== TRIGGER FUNCTIONS =====
create or replace function public.fn_sync_auth_user_to_public() returns trigger language plpgsql security definer set search_path to 'public' as $$
declare
  v_id_type text; v_username text; v_phone text; v_role text; v_approved boolean;
begin
  select data_type into v_id_type from information_schema.columns
   where table_schema='public' and table_name='users' and column_name='id';
  v_username := coalesce(nullif(new.raw_user_meta_data->>'username',''), nullif(new.raw_user_meta_data->>'full_name',''),
                         nullif(new.raw_user_meta_data->>'name',''), nullif(split_part(coalesce(new.email,''),'@',1),''), 'مستخدم');
  v_phone := coalesce(nullif(new.phone,''), nullif(new.raw_user_meta_data->>'phone',''), '');
  -- raw_app_meta_data لا يكتبها إلا الخادم (service role) => آمنة؛ الافتراضي: مندوب غير مفعّل
  v_role := coalesce(nullif(new.raw_app_meta_data->>'role',''), 'rep');
  if v_role not in ('manager','supervisor','user','rep','follower','sender') and new.raw_app_meta_data->>'role' is distinct from 'admin' then v_role := 'rep'; end if;
  v_approved := coalesce((new.raw_app_meta_data->>'approved')::boolean, false);

  if exists (select 1 from public.users where email = new.email or auth_id = new.id) then
    update public.users set auth_id = coalesce(auth_id, new.id),
      username = coalesce(nullif(username,''), v_username), phone = coalesce(nullif(phone,''), v_phone)
    where email = new.email or auth_id = new.id;
  else
    if v_id_type = 'uuid' then
      insert into public.users (id, auth_id, username, phone, email, password, role, approved, tracking_enabled)
      values (new.id, new.id, v_username, v_phone, new.email, '', v_role, v_approved, true) on conflict do nothing;
    else
      insert into public.users (auth_id, username, phone, email, password, role, approved, tracking_enabled)
      values (new.id, v_username, v_phone, new.email, '', v_role, v_approved, true) on conflict do nothing;
    end if;
  end if;
  return new;
end;
$$;

create or replace function public.fn_audit_stamp_actor() returns trigger language plpgsql security definer set search_path to 'public' as $$
declare r record;
begin
  select u.role, u.username into r from public.users u
   where u.auth_id = auth.uid() and coalesce(u.approved,false) limit 1;
  if found then
    NEW.actor_role := r.role;
    NEW.actor_username := r.username;
  end if;
  return NEW;
end $$;

create or replace function public.fn_log_invoice_audit() returns trigger language plpgsql security definer set search_path to 'public', 'pg_temp' as $$
DECLARE
  v_changes JSONB := '[]'::jsonb;
  v_action TEXT := 'updated';
  v_details JSONB;
BEGIN
  v_details := jsonb_build_object(
    'phone', COALESCE(NEW."الهاتف", ''),
    'zone', COALESCE(NEW."الزون", ''),
    'address', COALESCE(NEW."العنوان", ''),
    'amount', COALESCE(NEW."المبلغ"::text, ''),
    'paid', COALESCE(NEW."المدفوع"::text, ''),
    'status', COALESCE(NEW."الحالة", ''),
    'daily', COALESCE(NEW."اليومية", ''),
    'sender', COALESCE(NEW."الراسل", ''),
    'notes', COALESCE(NEW."ملاحظات", '')
  );

  IF TG_OP = 'INSERT' THEN
    v_action := 'added';
    INSERT INTO public.shipment_audit_logs (
      shipment_id, shipment_code, customer_name, rep_name, actor_name, action_type, changes, details
    ) VALUES (
      NEW.id::text,
      COALESCE(NEW."كود الشحنة", ''),
      COALESCE(NEW."اسم العميل", ''),
      COALESCE(NEW."المندوب", ''),
      COALESCE(NULLIF(NEW."الموظف", ''), 'الإدارة'),
      v_action,
      jsonb_build_array(jsonb_build_object('field', 'إضافة شحنة', 'oldVal', '', 'newVal', COALESCE(NEW."الحالة", 'جديدة'))),
      v_details
    );
    RETURN NEW;
  END IF;

  IF TG_OP = 'UPDATE' THEN
    IF COALESCE(OLD."المندوب", '') IS DISTINCT FROM COALESCE(NEW."المندوب", '') THEN
      v_action := 'assigned';
      v_changes := v_changes || jsonb_build_object('field', 'المندوب (تسكين)', 'oldVal', COALESCE(OLD."المندوب", 'بدون'), 'newVal', COALESCE(NEW."المندوب", 'بدون'));
    END IF;
    IF COALESCE(OLD."الحالة", '') IS DISTINCT FROM COALESCE(NEW."الحالة", '') THEN
      v_changes := v_changes || jsonb_build_object('field', 'الحالة', 'oldVal', COALESCE(OLD."الحالة", ''), 'newVal', COALESCE(NEW."الحالة", ''));
    END IF;
    IF COALESCE(OLD."المبلغ"::text, '') IS DISTINCT FROM COALESCE(NEW."المبلغ"::text, '') THEN
      v_changes := v_changes || jsonb_build_object('field', 'المبلغ', 'oldVal', COALESCE(OLD."المبلغ"::text, ''), 'newVal', COALESCE(NEW."المبلغ"::text, ''));
    END IF;
    IF COALESCE(OLD."المدفوع"::text, '') IS DISTINCT FROM COALESCE(NEW."المدفوع"::text, '') THEN
      v_changes := v_changes || jsonb_build_object('field', 'المدفوع', 'oldVal', COALESCE(OLD."المدفوع"::text, ''), 'newVal', COALESCE(NEW."المدفوع"::text, ''));
    END IF;
    IF COALESCE(OLD."العنوان", '') IS DISTINCT FROM COALESCE(NEW."العنوان", '') THEN
      v_changes := v_changes || jsonb_build_object('field', 'العنوان', 'oldVal', COALESCE(OLD."العنوان", ''), 'newVal', COALESCE(NEW."العنوان", ''));
    END IF;
    IF COALESCE(OLD."الزون", '') IS DISTINCT FROM COALESCE(NEW."الزون", '') THEN
      v_changes := v_changes || jsonb_build_object('field', 'الزون', 'oldVal', COALESCE(OLD."الزون", ''), 'newVal', COALESCE(NEW."الزون", ''));
    END IF;
    IF COALESCE(OLD."الهاتف", '') IS DISTINCT FROM COALESCE(NEW."الهاتف", '') THEN
      v_changes := v_changes || jsonb_build_object('field', 'الهاتف', 'oldVal', COALESCE(OLD."الهاتف", ''), 'newVal', COALESCE(NEW."الهاتف", ''));
    END IF;
    IF COALESCE(OLD."ملاحظات", '') IS DISTINCT FROM COALESCE(NEW."ملاحظات", '') THEN
      v_changes := v_changes || jsonb_build_object('field', 'ملاحظات', 'oldVal', COALESCE(OLD."ملاحظات", ''), 'newVal', COALESCE(NEW."ملاحظات", ''));
    END IF;
    IF COALESCE(OLD."اليومية", '') IS DISTINCT FROM COALESCE(NEW."اليومية", '') THEN
      v_changes := v_changes || jsonb_build_object('field', 'اليومية', 'oldVal', COALESCE(OLD."اليومية", ''), 'newVal', COALESCE(NEW."اليومية", ''));
    END IF;

    IF jsonb_array_length(v_changes) > 0 THEN
      INSERT INTO public.shipment_audit_logs (
        shipment_id, shipment_code, customer_name, rep_name, actor_name, action_type, changes, details
      ) VALUES (
        NEW.id::text,
        COALESCE(NEW."كود الشحنة", ''),
        COALESCE(NEW."اسم العميل", ''),
        COALESCE(NEW."المندوب", ''),
        COALESCE(NULLIF(NEW."الموظف", ''), 'الإدارة'),
        v_action,
        v_changes,
        v_details
      );
    END IF;
    RETURN NEW;
  END IF;
  RETURN NULL;
END;
$$;

-- ===== ADMIN FUNCTIONS =====
create or replace function public.admin_audit_cleanup(p_mode text, p_daily text default null, p_days integer default null, p_dry_run boolean default true)
returns bigint language plpgsql security definer set search_path to 'public' as $$
declare n bigint := 0;
begin
  if auth.uid() is null or coalesce(public.my_role(),'') <> 'admin' then
    raise exception 'forbidden';
  end if;
  if p_mode = 'daily' then
    if p_daily is null or btrim(p_daily) = '' then raise exception 'daily required'; end if;
    if p_dry_run then
      select count(*) into n from public.shipment_audit_logs where details->>'daily' = p_daily;
    else
      with d as (delete from public.shipment_audit_logs where details->>'daily' = p_daily returning 1) select count(*) into n from d;
    end if;
  elsif p_mode = 'older' then
    if p_days is null or p_days < 1 then raise exception 'days required'; end if;
    if p_dry_run then
      select count(*) into n from public.shipment_audit_logs where created_at < now() - make_interval(days => p_days);
    else
      with d as (delete from public.shipment_audit_logs where created_at < now() - make_interval(days => p_days) returning 1) select count(*) into n from d;
    end if;
  elsif p_mode = 'all' then
    if p_dry_run then
      select count(*) into n from public.shipment_audit_logs;
    else
      with d as (delete from public.shipment_audit_logs where id is not null returning 1) select count(*) into n from d;
    end if;
  else
    raise exception 'bad mode';
  end if;
  return n;
end $$;

create or replace function public.admin_audit_dailies() returns table(daily text, cnt bigint) language plpgsql stable security definer set search_path to 'public' as $$
begin
  if auth.uid() is null or coalesce(public.my_role(),'') <> 'admin' then
    raise exception 'forbidden';
  end if;
  return query
    select l.details->>'daily', count(*)
    from public.shipment_audit_logs l
    where coalesce(l.details->>'daily','') <> ''
    group by 1 order by 2 desc;
end $$;

create or replace function public.admin_usage_stats() returns jsonb language plpgsql stable security definer set search_path to 'public' as $$
declare r jsonb;
begin
  if auth.uid() is null or coalesce(public.my_role(),'') <> 'admin' then
    raise exception 'forbidden';
  end if;
  select jsonb_build_object(
    'db_bytes', pg_database_size(current_database()),
    'invoices', (select count(*) from public.invoices),
    'invoices_archived', (select count(*) from public.invoices where "ارشيف" = true),
    'users_total', (select count(*) from public.users),
    'users_pending', (select count(*) from public.users where approved = false),
    'users_by_role', coalesce((select jsonb_object_agg(role, c) from (select coalesce(role,'-') role, count(*) c from public.users group by 1) t), '{}'::jsonb),
    'rep_locations', (select count(*) from public.rep_locations),
    'rep_call_logs', (select count(*) from public.rep_call_logs),
    'audit_logs', (select count(*) from public.shipment_audit_logs),
    'push_subscriptions', (select count(*) from public.push_subscriptions),
    'tables', coalesce((select jsonb_agg(jsonb_build_object('name', relname, 'bytes', pg_total_relation_size(c.oid)) order by pg_total_relation_size(c.oid) desc)
      from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relkind='r'), '[]'::jsonb)
  ) into r;
  return r;
end $$;

create or replace function public.cleanup_old_tracking() returns void language sql security definer set search_path to 'public' as $$
  delete from public.rep_locations where recorded_at < now() - interval '15 days';
  delete from public.rep_call_logs where created_at < now() - interval '30 days';
$$;

-- ===== SUMMARIES =====
create or replace function public.daily_shipment_counts() returns table(daily text, active bigint, archived bigint)
language sql stable set search_path to 'public', 'pg_temp' as $$
  select i."اليومية" as daily,
         count(*) filter (where not coalesce(i."ارشيف", false)) as active,
         count(*) filter (where coalesce(i."ارشيف", false)) as archived
  from public.invoices i
  where i."اليومية" is not null and i."اليومية" <> ''
  group by i."اليومية";
$$;

create or replace function public.follower_daily_summary() returns table("اليومية" text, active_count bigint, archived_count bigint)
language sql stable set search_path to 'public', 'pg_temp' as $$
  SELECT
    "اليومية",
    COUNT(*) FILTER (WHERE NOT COALESCE("ارشيف", false)) AS active_count,
    COUNT(*) FILTER (WHERE COALESCE("ارشيف", false)) AS archived_count
  FROM public.invoices
  WHERE "اليومية" IS NOT NULL AND btrim("اليومية") <> ''
    AND btrim(COALESCE("الحالة", '')) IN ('قيد التوصيل', 'قيد', 'تم', 'مؤجل', 'الغاء', 'إلغاء', 'شحن')
  GROUP BY "اليومية";
$$;

create or replace function public.get_daily_summary() returns table("اليومية" text, total bigint, is_archived boolean, active_count bigint, archived_count bigint)
language sql stable set search_path to 'public', 'pg_temp' as $$
  SELECT
    "اليومية",
    COUNT(*) AS total,
    BOOL_OR(COALESCE("ارشيف", false)) AS is_archived,
    COUNT(*) FILTER (WHERE NOT COALESCE("ارشيف", false)) AS active_count,
    COUNT(*) FILTER (WHERE COALESCE("ارشيف", false)) AS archived_count
  FROM public.invoices
  WHERE "اليومية" IS NOT NULL AND btrim("اليومية") <> ''
    AND btrim(COALESCE("الحالة", '')) IN ('قيد التوصيل', 'قيد', 'تم', 'مؤجل', 'الغاء', 'إلغاء', 'شحن')
  GROUP BY "اليومية";
$$;

create or replace function public.get_archive_daily_summary() returns table("اليومية" text, cnt bigint, remittance numeric)
language sql stable set search_path to 'public', 'pg_temp' as $$
  SELECT
    "اليومية",
    COUNT(*) AS cnt,
    SUM(COALESCE("المدفوع", 0)) FILTER (WHERE "الحالة" IN ('تم', 'تعديل سعر', 'شحن'))
      - SUM(COALESCE("عمولة المندوب", 0)) FILTER (WHERE "الحالة" IN ('تم', 'تعديل سعر', 'شحن')) AS remittance
  FROM public.invoices
  WHERE COALESCE("ارشيف", false) = true
    AND "اليومية" IS NOT NULL AND "اليومية" <> ''
  GROUP BY "اليومية";
$$;

create or replace function public.get_archive_rep_summary() returns table("المندوب" text, cnt bigint, commission numeric, remittance numeric)
language sql stable set search_path to 'public', 'pg_temp' as $$
  SELECT
    COALESCE(NULLIF("المندوب", ''), 'غير محدد') AS "المندوب",
    COUNT(*) AS cnt,
    SUM(COALESCE("عمولة المندوب", 0)) FILTER (WHERE "الحالة" IN ('تم', 'تعديل سعر', 'شحن')) AS commission,
    SUM(COALESCE("المدفوع", 0)) FILTER (WHERE "الحالة" IN ('تم', 'تعديل سعر', 'شحن'))
      - SUM(COALESCE("عمولة المندوب", 0)) FILTER (WHERE "الحالة" IN ('تم', 'تعديل سعر', 'شحن')) AS remittance
  FROM public.invoices
  WHERE COALESCE("ارشيف", false) = true
  GROUP BY 1
  ORDER BY cnt DESC;
$$;

create or replace function public.get_archive_summary() returns table(status text, cnt bigint, paid_sum numeric, commission_sum numeric)
language sql stable set search_path to 'public', 'pg_temp' as $$
  SELECT
    COALESCE(NULLIF("الحالة", ''), 'غير محدد') AS status,
    COUNT(*) AS cnt,
    SUM(COALESCE("المدفوع", 0)) FILTER (WHERE "الحالة" IN ('تم', 'تعديل سعر', 'شحن')) AS paid_sum,
    SUM(COALESCE("عمولة المندوب", 0)) FILTER (WHERE "الحالة" IN ('تم', 'تعديل سعر', 'شحن')) AS commission_sum
  FROM public.invoices
  WHERE COALESCE("ارشيف", false) = true
  GROUP BY 1;
$$;

create or replace function public.rep_audit_daily_counts() returns table(daily text, cnt bigint) language sql stable security definer set search_path to 'public' as $$
  select coalesce(l.details->>'daily', '') as daily, count(*) as cnt
  from public.shipment_audit_logs l
  where public.my_role() = 'rep'
    and l.rep_name = any(public.my_names())
    and not (l.actor_role = 'rep' and l.actor_username = (select u.username from public.users u where u.auth_id = auth.uid() limit 1))
  group by 1
$$;

-- ===== SHIPMENT ROUTE =====
create or replace function public.admin_shipment_route(p_ids text[]) returns jsonb language sql stable security definer set search_path to 'public', 'pg_temp' as $$
with owned as (
  select i.id::text as sid, i."المندوب" as rep, i."الحالة" as status
  from public.invoices i
  where public.is_staff()
    and i.id::text = any(p_ids)
),
ev as (
  select a.shipment_id as sid, a.created_at as at, 'added'::text as kind, null::text as status
  from public.shipment_audit_logs a join owned o on o.sid = a.shipment_id
  where a.action_type = 'added'
  union all
  select a.shipment_id, a.created_at, 'status', f->>'newVal'
  from public.shipment_audit_logs a join owned o on o.sid = a.shipment_id
  cross join lateral jsonb_array_elements(case when jsonb_typeof(a.changes) = 'array' then a.changes else '[]'::jsonb end) f
  where f->>'field' = 'الحالة'
),
calls as (
  select c.shipment_id as sid, count(*) as n, max(c.created_at) as last_at
  from public.rep_call_logs c join owned o on o.sid = c.shipment_id
  group by c.shipment_id
)
select coalesce(jsonb_agg(jsonb_build_object(
  'sid', o.sid,
  'rep', o.rep,
  'status', o.status,
  'events', coalesce((select jsonb_agg(jsonb_build_object('at', e.at, 'kind', e.kind, 'status', e.status) order by e.at) from ev e where e.sid = o.sid), '[]'::jsonb),
  'calls', coalesce((select jsonb_build_object('n', c.n, 'last', c.last_at) from calls c where c.sid = o.sid), jsonb_build_object('n', 0, 'last', null))
)), '[]'::jsonb)
from owned o;
$$;

create or replace function public.follower_shipment_route(p_ids text[]) returns jsonb language sql stable security definer set search_path to 'public', 'pg_temp' as $$
with owned as (
  select i.id::text as sid, i."المندوب" as rep, i."الحالة" as status
  from public.invoices i
  where public.my_role() = 'follower'
    and i.id::text = any(p_ids)
),
ev as (
  select a.shipment_id as sid, a.created_at as at, 'added'::text as kind, null::text as status
  from public.shipment_audit_logs a join owned o on o.sid = a.shipment_id
  where a.action_type = 'added'
  union all
  select a.shipment_id, a.created_at, 'status', f->>'newVal'
  from public.shipment_audit_logs a join owned o on o.sid = a.shipment_id
  cross join lateral jsonb_array_elements(case when jsonb_typeof(a.changes) = 'array' then a.changes else '[]'::jsonb end) f
  where f->>'field' = 'الحالة'
),
calls as (
  select c.shipment_id as sid, count(*) as n, max(c.created_at) as last_at
  from public.rep_call_logs c join owned o on o.sid = c.shipment_id
  group by c.shipment_id
)
select coalesce(jsonb_agg(jsonb_build_object(
  'sid', o.sid,
  'rep', o.rep,
  'status', o.status,
  'events', coalesce((select jsonb_agg(jsonb_build_object('at', e.at, 'kind', e.kind, 'status', e.status) order by e.at) from ev e where e.sid = o.sid), '[]'::jsonb),
  'calls', coalesce((select jsonb_build_object('n', c.n, 'last', c.last_at) from calls c where c.sid = o.sid), jsonb_build_object('n', 0, 'last', null))
)), '[]'::jsonb)
from owned o;
$$;

create or replace function public.sender_shipment_route(p_ids text[]) returns jsonb language sql stable security definer set search_path to 'public', 'pg_temp' as $$
with owned as (
  select i.id::text as sid, i."المندوب" as rep, i."الحالة" as status
  from public.invoices i
  where my_role() = 'sender'
    and i.id::text = any(p_ids)
    and i."الراسل" = any(my_names())
),
ev as (
  select a.shipment_id as sid, a.created_at as at, 'added'::text as kind, null::text as status
  from public.shipment_audit_logs a join owned o on o.sid = a.shipment_id
  where a.action_type = 'added'
  union all
  select a.shipment_id, a.created_at, 'status', f->>'newVal'
  from public.shipment_audit_logs a join owned o on o.sid = a.shipment_id
  cross join lateral jsonb_array_elements(case when jsonb_typeof(a.changes) = 'array' then a.changes else '[]'::jsonb end) f
  where f->>'field' = 'الحالة'
),
calls as (
  select c.shipment_id as sid, count(*) as n, max(c.created_at) as last_at
  from public.rep_call_logs c join owned o on o.sid = c.shipment_id
  where c.sender_name = any(my_names())
  group by c.shipment_id
)
select coalesce(jsonb_agg(jsonb_build_object(
  'sid', o.sid,
  'rep', o.rep,
  'status', o.status,
  'events', coalesce((select jsonb_agg(jsonb_build_object('at', e.at, 'kind', e.kind, 'status', e.status) order by e.at) from ev e where e.sid = o.sid), '[]'::jsonb),
  'calls', coalesce((select jsonb_build_object('n', c.n, 'last', c.last_at) from calls c where c.sid = o.sid), jsonb_build_object('n', 0, 'last', null))
)), '[]'::jsonb)
from owned o;
$$;

-- ===== TRIGGERS =====
create trigger on_auth_user_sync after insert or update on auth.users for each row execute function public.fn_sync_auth_user_to_public();
create trigger trg_log_invoice_audit after insert or update on public.invoices for each row execute function public.fn_log_invoice_audit();
create trigger trg_audit_stamp_actor before insert on public.shipment_audit_logs for each row execute function public.fn_audit_stamp_actor();

-- ===== ROW LEVEL SECURITY =====
alter table public.users enable row level security;
alter table public.invoices enable row level security;
alter table public.rep_call_logs enable row level security;
alter table public.rep_locations enable row level security;
alter table public.push_subscriptions enable row level security;
alter table public.shipment_audit_logs enable row level security;
alter table public.cell_colors enable row level security;
alter table public.device_tokens enable row level security;

create policy users_admin_read on public.users for select to authenticated using (my_role() in ('admin','manager'));
create policy users_reps_read on public.users for select to authenticated using (my_role() in ('supervisor','user','follower') and role = 'rep');
create policy users_self_read on public.users for select to authenticated using (auth_id = (select auth.uid()));
create policy users_supervisor_read on public.users for select to authenticated using (my_role() = 'supervisor' and role not in ('admin','manager'));

create policy inv_staff_all on public.invoices for all to authenticated using (is_staff()) with check (is_staff());
create policy inv_follower_read on public.invoices for select to authenticated using (my_role() = 'follower');
create policy inv_sender_read on public.invoices for select to authenticated using (my_role() = 'sender' and "الراسل" = any (my_names()));
create policy inv_rep_read on public.invoices for select to authenticated using (my_role() = 'rep' and "المندوب" = any (my_names()));
create policy inv_rep_update on public.invoices for update to authenticated using (my_role() = 'rep' and "المندوب" = any (my_names())) with check (my_role() = 'rep' and "المندوب" = any (my_names()));

create policy call_staff_read on public.rep_call_logs for select to authenticated using (is_staff() or my_role() = 'follower');
create policy call_rep_read on public.rep_call_logs for select to authenticated using (my_role() = 'rep' and rep_name = any (my_names()));
create policy call_sender_read on public.rep_call_logs for select to authenticated using (my_role() = 'sender' and sender_name = any (my_names()));
create policy call_rep_insert on public.rep_call_logs for insert to authenticated with check (my_role() = 'rep' and rep_name = any (my_names()));
create policy call_rep_update on public.rep_call_logs for update to authenticated using (my_role() = 'rep' and rep_name = any (my_names())) with check (my_role() = 'rep' and rep_name = any (my_names()));
create policy call_admin_delete on public.rep_call_logs for delete to authenticated using (my_role() in ('admin','manager'));
create policy call_actor_insert on public.rep_call_logs for insert to authenticated with check (
  my_role() in ('follower','sender','admin','manager','supervisor') and actor_role = my_role()
  and actor_username = (select u.username from public.users u where u.auth_id = (select auth.uid()) limit 1));
create policy call_actor_update on public.rep_call_logs for update to authenticated
  using (actor_role = my_role() and actor_username = (select u.username from public.users u where u.auth_id = (select auth.uid()) limit 1))
  with check (actor_role = my_role() and actor_username = (select u.username from public.users u where u.auth_id = (select auth.uid()) limit 1));

create policy loc_staff_read on public.rep_locations for select to authenticated using (is_staff() or my_role() = 'follower');
create policy loc_rep_read on public.rep_locations for select to authenticated using (my_role() = 'rep' and rep_name = any (my_names()));
create policy loc_rep_insert on public.rep_locations for insert to authenticated with check (my_role() = 'rep' and rep_name = any (my_names()));
create policy loc_admin_delete on public.rep_locations for delete to authenticated using (my_role() in ('admin','manager'));

create policy cc_staff_all on public.cell_colors for all to authenticated using (is_staff()) with check (is_staff());
create policy push_own on public.push_subscriptions for all to authenticated using (user_id = my_user_id()) with check (user_id = my_user_id());

create policy audit_staff_read on public.shipment_audit_logs for select to authenticated using (is_staff() or my_role() = 'follower');
create policy audit_rep_read on public.shipment_audit_logs for select to authenticated using (my_role() = 'rep' and rep_name = any (my_names()));
create policy audit_insert on public.shipment_audit_logs for insert to authenticated with check (my_role() is not null);
create policy audit_rep_delete on public.shipment_audit_logs for delete to authenticated using (my_role() = 'rep' and rep_name = any (my_names()));

-- ===== GRANTS =====
revoke all on all tables in schema public from anon, authenticated;
grant select on public.users to authenticated;
grant select, insert, update, delete on public.invoices, public.rep_call_logs, public.rep_locations, public.shipment_audit_logs, public.cell_colors, public.push_subscriptions to authenticated;
grant all on all tables in schema public to service_role;

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on all functions in schema public to service_role;
grant execute on function
  public.admin_audit_cleanup(text,text,integer,boolean), public.admin_audit_dailies(), public.admin_shipment_route(text[]),
  public.admin_usage_stats(), public.daily_shipment_counts(), public.get_archive_daily_summary(), public.get_archive_rep_summary(),
  public.get_archive_summary(), public.get_daily_summary(), public.is_staff(), public.login_email(text), public.my_names(),
  public.my_role(), public.my_user_id(), public.register_device(), public.rep_audit_daily_counts(),
  public.restore_account_lookup(text,text), public.sender_shipment_route(text[]), public.touch_last_seen(),
  public.unregister_device(text), public.update_my_phone(text), public.follower_daily_summary(), public.follower_shipment_route(text[])
  to authenticated;
grant execute on function public.login_email(text) to anon;
grant execute on function public.follower_daily_summary(), public.follower_shipment_route(text[]) to anon, public;

-- ===== SCHEDULED JOBS =====
select cron.schedule('cleanup-old-tracking', '0 1 * * *', 'select public.cleanup_old_tracking()');
select cron.schedule('cleanup-old-audit', '30 1 * * *', $$delete from public.shipment_audit_logs where created_at < now() - interval '30 days'$$);
