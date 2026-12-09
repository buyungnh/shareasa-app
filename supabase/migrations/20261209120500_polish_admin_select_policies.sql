drop policy if exists "Admin manages umkm" on public.umkm;
create policy "Admin inserts umkm" on public.umkm for insert to authenticated with check ((select private.is_admin()));
create policy "Admin updates umkm" on public.umkm for update to authenticated using ((select private.is_admin())) with check ((select private.is_admin()));
create policy "Admin deletes umkm" on public.umkm for delete to authenticated using ((select private.is_admin()));

drop policy if exists "Admin manages products" on public.products;
create policy "Admin inserts products" on public.products for insert to authenticated with check ((select private.is_admin()));
create policy "Admin updates products" on public.products for update to authenticated using ((select private.is_admin())) with check ((select private.is_admin()));
create policy "Admin deletes products" on public.products for delete to authenticated using ((select private.is_admin()));

drop policy if exists "Admin manages vouchers" on public.vouchers;
create policy "Admin inserts vouchers" on public.vouchers for insert to authenticated with check ((select private.is_admin()));
create policy "Admin updates vouchers" on public.vouchers for update to authenticated using ((select private.is_admin())) with check ((select private.is_admin()));
create policy "Admin deletes vouchers" on public.vouchers for delete to authenticated using ((select private.is_admin()));
