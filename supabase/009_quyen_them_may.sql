-- Cấp quyền thêm/sửa máy cho từng tài khoản (ngoài quyền theo vai trò).
-- Chỉ Super Admin và Admin (CEO) chọn được ai có quyền. Máy do Manager hoặc tài khoản được cấp lưu vẫn chờ Super Admin duyệt.
create table if not exists public.quote_editors (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  granted_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);
alter table public.quote_editors enable row level security;
drop policy if exists quote_editors_select on public.quote_editors;
drop policy if exists quote_editors_write on public.quote_editors;
create policy quote_editors_select on public.quote_editors for select
  using (exists (select 1 from public.profiles pr where pr.id = (select auth.uid())));
create policy quote_editors_write on public.quote_editors for all
  using (public.get_my_role()::text in ('super_admin', 'admin'))
  with check (public.get_my_role()::text in ('super_admin', 'admin'));

create or replace function public.quote_can_edit() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.get_my_role()::text in ('super_admin', 'admin', 'cto_coo', 'manager'), false)
      or exists (select 1 from public.quote_editors e where e.user_id = auth.uid());
$$;

alter policy quote_products_insert on public.quote_products with check (public.quote_can_edit());
alter policy quote_products_update on public.quote_products using (public.quote_can_edit()) with check (public.quote_can_edit());
alter policy quote_snippets_write on public.quote_snippets using (public.quote_can_edit()) with check (public.quote_can_edit());

-- Manager và tài khoản được cấp riêng (vai trò User) lưu thì máy về chờ duyệt
create or replace function public.quote_guard_approve() returns trigger
language plpgsql set search_path = public as $$
declare r text := coalesce(public.get_my_role()::text, '');
begin
  if r in ('manager', 'user') then new.status := 'draft'; end if;
  if tg_op = 'UPDATE' and old.status = 'draft' and new.status = 'approved' and r <> 'super_admin' then
    raise exception 'Chỉ Super Admin duyệt được model.';
  end if;
  return new;
end $$;

alter publication supabase_realtime add table public.quote_editors;
