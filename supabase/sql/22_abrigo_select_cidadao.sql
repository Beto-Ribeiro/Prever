-- Libera leitura de abrigos ativos no app mobile para cidadãos autenticados,
-- mantendo o isolamento por abrigo para perfis gerente_abrigo no painel web.

drop policy if exists "Abrigo select cidadao" on public."Abrigo";

create policy "Abrigo select cidadao" on public."Abrigo"
  for select to authenticated
  using (
    abr_status <> 'inativo'
    and not exists (
      select 1
      from public."Perfis" p
      where p.prf_id = auth.uid()
        and lower(coalesce(p.prf_tipo, '')) = 'gerente_abrigo'
    )
  );
