-- Quyền truy cập Q-Alexios theo từng tài khoản.
-- Chỉ Super Admin vào được mặc định. Tài khoản khác (kể cả Admin, CTO/COO, Manager) phải được duyệt;
-- sau khi duyệt, quyền làm gì vẫn theo vai trò và mục "Quyền thêm máy" như trước.
create table if not exists public.quote_access (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  approved boolean not null default false,
  requested_at timestamptz not null default now(),
  approved_by uuid references public.profiles(id) on delete set null,
  approved_at timestamptz
);
alter table public.quote_access enable row level security;

create or replace function public.quote_has_access() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.get_my_role()::text = 'super_admin', false)
      or exists (select 1 from public.quote_access a where a.user_id = auth.uid() and a.approved);
$$;
-- Người duyệt: Super Admin, hoặc Admin (CEO) đã được cấp truy cập
create or replace function public.quote_is_gatekeeper() returns boolean
language sql stable security definer set search_path = public as $$
  select public.quote_has_access() and coalesce(public.get_my_role()::text in ('super_admin', 'admin'), false);
$$;

drop policy if exists quote_access_select on public.quote_access;
drop policy if exists quote_access_request on public.quote_access;
drop policy if exists quote_access_manage on public.quote_access;
drop policy if exists quote_access_remove on public.quote_access;
create policy quote_access_select on public.quote_access for select
  using (user_id = (select auth.uid()) or public.quote_is_gatekeeper());
-- Tự gửi yêu cầu (chưa duyệt) cho chính mình; người duyệt thì thêm được cho bất kỳ ai
create policy quote_access_request on public.quote_access for insert
  with check ((user_id = (select auth.uid()) and approved = false) or public.quote_is_gatekeeper());
create policy quote_access_manage on public.quote_access for update
  using (public.quote_is_gatekeeper()) with check (public.quote_is_gatekeeper());
create policy quote_access_remove on public.quote_access for delete
  using (public.quote_is_gatekeeper());

-- Chặn mọi bảng báo giá với tài khoản chưa được duyệt (chính sách RESTRICTIVE: cộng thêm điều kiện, không thay chính sách cũ)
do $$ declare t text; begin
  foreach t in array array['quote_products', 'quote_taxonomy', 'quote_settings', 'quote_snippets', 'quote_editors'] loop
    execute format('drop policy if exists %I on public.%I', t || '_access', t);
    execute format('create policy %I on public.%I as restrictive for all to authenticated, anon using (public.quote_has_access()) with check (public.quote_has_access())', t || '_access', t);
  end loop;
end $$;

-- Cấp quyền thêm máy: cũng chỉ người duyệt
alter policy quote_editors_write on public.quote_editors
  using (public.quote_is_gatekeeper()) with check (public.quote_is_gatekeeper());

do $$ begin
  alter publication supabase_realtime add table public.quote_access;
exception when duplicate_object then null; end $$;

-- Bảng tạo bằng SQL không tự có quyền cho tài khoản đăng nhập (RLS vẫn kiểm soát từng dòng)
grant select, insert, update, delete on public.quote_access, public.quote_editors to authenticated;
