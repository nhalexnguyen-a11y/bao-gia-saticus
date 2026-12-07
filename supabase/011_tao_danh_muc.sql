-- Tài khoản có quyền thêm máy (theo vai trò hoặc được cấp riêng) được tạo dòng máy / hãng mới.
-- Đổi tên, ghép, xóa vẫn chỉ Super Admin, Admin, CTO/COO (chính sách quote_taxonomy_write).
drop policy if exists quote_taxonomy_insert_editor on public.quote_taxonomy;
create policy quote_taxonomy_insert_editor on public.quote_taxonomy for insert to authenticated with check (public.quote_can_edit());
