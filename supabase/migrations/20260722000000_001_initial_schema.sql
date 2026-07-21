-- 1. Create Extension and Enum Types
create extension if not exists "pgcrypto";

create type family_role as enum ('parent', 'caregiver', 'grandparent');
create type feed_type as enum ('breast_left', 'breast_right', 'bottle');
create type diaper_type as enum ('wet', 'dirty', 'both');
create type health_type as enum ('fever', 'medication', 'vaccine');

-- 2. Profiles Table (extends auth.users)
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  created_at timestamptz not null default now()
);

-- 3. Families Table
create table public.families (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  created_at timestamptz not null default now()
);

-- 4. Family Members Table
create table public.family_members (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role family_role not null default 'parent',
  created_at timestamptz not null default now(),
  unique (family_id, user_id)
);

-- 5. Babies Table
create table public.babies (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families(id) on delete cascade,
  name text not null,
  birth_date date not null,
  gender text check (gender in ('male', 'female', 'other', 'unknown')),
  created_at timestamptz not null default now()
);

-- 6. Sleep Logs Table
create table public.sleep_logs (
  id uuid primary key default gen_random_uuid(),
  baby_id uuid not null references public.babies(id) on delete cascade,
  started_at timestamptz not null,
  ended_at timestamptz,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

-- 7. Feed Logs Table
create table public.feed_logs (
  id uuid primary key default gen_random_uuid(),
  baby_id uuid not null references public.babies(id) on delete cascade,
  type feed_type not null,
  amount_ml numeric check (amount_ml >= 0),
  occurred_at timestamptz not null,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

-- 8. Diaper Logs Table
create table public.diaper_logs (
  id uuid primary key default gen_random_uuid(),
  baby_id uuid not null references public.babies(id) on delete cascade,
  type diaper_type not null,
  note text,
  occurred_at timestamptz not null,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

-- 9. Growth Measurements Table
create table public.growth_measurements (
  id uuid primary key default gen_random_uuid(),
  baby_id uuid not null references public.babies(id) on delete cascade,
  height_cm numeric check (height_cm > 0),
  weight_kg numeric check (weight_kg > 0),
  head_circumference_cm numeric check (head_circumference_cm > 0),
  measured_at timestamptz not null,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

-- 10. Health Logs Table
create table public.health_logs (
  id uuid primary key default gen_random_uuid(),
  baby_id uuid not null references public.babies(id) on delete cascade,
  type health_type not null,
  details jsonb not null default '{}',
  occurred_at timestamptz not null,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

-- 11. Indexes for Performance
create index idx_family_members_user_id on public.family_members (user_id);
create index idx_babies_family_id on public.babies (family_id);
create index idx_sleep_logs_baby_id on public.sleep_logs (baby_id);
create index idx_feed_logs_baby_id on public.feed_logs (baby_id);
create index idx_diaper_logs_baby_id on public.diaper_logs (baby_id);
create index idx_growth_measurements_baby_id on public.growth_measurements (baby_id);
create index idx_health_logs_baby_id on public.health_logs (baby_id);

-- 12. Sync Triggers (auth.users -> public.profiles)
create or replace function public.handle_new_user()
returns trigger
security definer
set search_path = public
language plpgsql
as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'display_name', new.raw_user_meta_data->>'full_name', 'Yeni Kullanıcı')
  );
  return new;
end;
$$;

create or replace trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

create or replace function public.handle_update_user()
returns trigger
security definer
set search_path = public
language plpgsql
as $$
begin
  update public.profiles
  set display_name = coalesce(new.raw_user_meta_data->>'display_name', new.raw_user_meta_data->>'full_name', display_name)
  where id = new.id;
  return new;
end;
$$;

create or replace trigger on_auth_user_updated
  after update on auth.users
  for each row execute procedure public.handle_update_user();

-- 13. Security Helper Functions (Running as SECURITY DEFINER to bypass RLS recursion)
create or replace function public.is_family_member(p_baby_id uuid)
returns boolean
security definer
set search_path = public
language plpgsql
as $$
begin
  return exists (
    select 1
    from public.babies b
    join public.family_members fm on fm.family_id = b.family_id
    where b.id = p_baby_id and fm.user_id = auth.uid()
  );
end;
$$;

create or replace function public.family_role_for_baby(p_baby_id uuid)
returns family_role
security definer
set search_path = public
language plpgsql
as $$
declare
  v_role family_role;
begin
  select fm.role into v_role
  from public.babies b
  join public.family_members fm on fm.family_id = b.family_id
  where b.id = p_baby_id and fm.user_id = auth.uid()
  limit 1;
  return v_role;
end;
$$;

create or replace function public.check_user_is_parent(p_user_id uuid, p_family_id uuid)
returns boolean
security definer
set search_path = public
language plpgsql
as $$
begin
  return exists (
    select 1 from public.family_members
    where family_id = p_family_id and user_id = p_user_id and role = 'parent'::family_role
  );
end;
$$;

create or replace function public.check_user_family_member(p_user_id uuid, p_family_id uuid)
returns boolean
security definer
set search_path = public
language plpgsql
as $$
begin
  return exists (
    select 1 from public.family_members
    where family_id = p_family_id and user_id = p_user_id
  );
end;
$$;

create or replace function public.check_are_family_peers(p_user_id1 uuid, p_user_id2 uuid)
returns boolean
security definer
set search_path = public
language plpgsql
as $$
begin
  return exists (
    select 1 from public.family_members fm1
    join public.family_members fm2 on fm1.family_id = fm2.family_id
    where fm1.user_id = p_user_id1 and fm2.user_id = p_user_id2
  );
end;
$$;

-- 14. Enable Row Level Security (RLS)
alter table public.profiles enable row level security;
alter table public.families enable row level security;
alter table public.family_members enable row level security;
alter table public.babies enable row level security;
alter table public.sleep_logs enable row level security;
alter table public.feed_logs enable row level security;
alter table public.diaper_logs enable row level security;
alter table public.growth_measurements enable row level security;
alter table public.health_logs enable row level security;

-- 15. Configure RLS Policies

-- profiles Policies
create policy "profiles viewable by self or family peers"
  on public.profiles for select
  using (id = auth.uid() or check_are_family_peers(auth.uid(), id));

create policy "users manage own profile"
  on public.profiles for all
  using (id = auth.uid());

-- families / family_members Policies
create policy "members can view their family"
  on public.families for select
  using (check_user_family_member(auth.uid(), id));

create policy "authenticated users can create families"
  on public.families for insert
  with check (auth.uid() is not null);

create policy "parents can update their family"
  on public.families for update
  using (check_user_is_parent(auth.uid(), id));

create policy "parents can delete their family"
  on public.families for delete
  using (check_user_is_parent(auth.uid(), id));

create policy "members can view family_members of their family"
  on public.family_members for select
  using (check_user_family_member(auth.uid(), family_id));

create policy "users can join a family as parent if it is new"
  on public.family_members for insert
  with check (
    user_id = auth.uid() and
    role = 'parent'::family_role and
    not exists (
      select 1 from public.family_members fm where fm.family_id = family_members.family_id
    )
  );

create policy "parents can add family_members"
  on public.family_members for insert
  with check (check_user_is_parent(auth.uid(), family_id));

create policy "parents can update family_members"
  on public.family_members for update
  using (check_user_is_parent(auth.uid(), family_id));

create policy "parents can delete family_members"
  on public.family_members for delete
  using (check_user_is_parent(auth.uid(), family_id));

create policy "users can remove themselves from a family"
  on public.family_members for delete
  using (user_id = auth.uid());

-- babies Policies
create policy "members can view babies in their family"
  on public.babies for select
  using (check_user_family_member(auth.uid(), family_id));

create policy "parents can manage babies insert"
  on public.babies for insert
  with check (check_user_is_parent(auth.uid(), family_id));

create policy "parents can manage babies update"
  on public.babies for update
  using (check_user_is_parent(auth.uid(), family_id));

create policy "parents can manage babies delete"
  on public.babies for delete
  using (check_user_is_parent(auth.uid(), family_id));

-- daily logs (sleep, feed, diaper): all family members (incl. caregivers) can read & write
create policy "family members can view sleep_logs" on public.sleep_logs for select using (is_family_member(baby_id));
create policy "family members can insert sleep_logs" on public.sleep_logs for insert with check (is_family_member(baby_id) and created_by = auth.uid());
create policy "family members can update sleep_logs" on public.sleep_logs for update using (is_family_member(baby_id));
create policy "family members can delete sleep_logs" on public.sleep_logs for delete using (is_family_member(baby_id));

create policy "family members can view feed_logs" on public.feed_logs for select using (is_family_member(baby_id));
create policy "family members can insert feed_logs" on public.feed_logs for insert with check (is_family_member(baby_id) and created_by = auth.uid());
create policy "family members can update feed_logs" on public.feed_logs for update using (is_family_member(baby_id));
create policy "family members can delete feed_logs" on public.feed_logs for delete using (is_family_member(baby_id));

create policy "family members can view diaper_logs" on public.diaper_logs for select using (is_family_member(baby_id));
create policy "family members can insert diaper_logs" on public.diaper_logs for insert with check (is_family_member(baby_id) and created_by = auth.uid());
create policy "family members can update diaper_logs" on public.diaper_logs for update using (is_family_member(baby_id));
create policy "family members can delete diaper_logs" on public.diaper_logs for delete using (is_family_member(baby_id));

-- growth & health: caregivers excluded (per feature spec)
create policy "parents/grandparents can view growth_measurements"
  on public.growth_measurements for select
  using (family_role_for_baby(baby_id) in ('parent', 'grandparent'));

create policy "parents can insert growth_measurements"
  on public.growth_measurements for insert
  with check (family_role_for_baby(baby_id) = 'parent' and created_by = auth.uid());

create policy "parents can update growth_measurements"
  on public.growth_measurements for update
  using (family_role_for_baby(baby_id) = 'parent');

create policy "parents can delete growth_measurements"
  on public.growth_measurements for delete
  using (family_role_for_baby(baby_id) = 'parent');

create policy "parents/grandparents can view health_logs"
  on public.health_logs for select
  using (family_role_for_baby(baby_id) in ('parent', 'grandparent'));

create policy "parents can insert health_logs"
  on public.health_logs for insert
  with check (family_role_for_baby(baby_id) = 'parent' and created_by = auth.uid());

create policy "parents can update health_logs"
  on public.health_logs for update
  using (family_role_for_baby(baby_id) = 'parent');

create policy "parents can delete health_logs"
  on public.health_logs for delete
  using (family_role_for_baby(baby_id) = 'parent');
