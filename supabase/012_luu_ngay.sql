-- Người có quyền thêm máy (Manager, tài khoản được cấp riêng) lưu là dùng được ngay, không chờ duyệt.
-- Model đang ở trạng thái chờ duyệt (VD do Claude tạo) vẫn chỉ Super Admin duyệt.
create or replace function public.quote_guard_approve() returns trigger
language plpgsql set search_path = public as $$
declare r text := coalesce(public.get_my_role()::text, '');
begin
  if tg_op = 'UPDATE' and old.status = 'draft' and new.status = 'approved' and r <> 'super_admin' then
    raise exception 'Chỉ Super Admin duyệt được model.';
  end if;
  return new;
end $$;
