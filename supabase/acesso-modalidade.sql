-- Acesso por modalidade (só leitura) e fim do acesso público sem conta.
-- 1) Papel "modalidade" com a lista de modalidades que a pessoa pode ver
alter table public.acessos add column if not exists modalidades text[] not null default '{}';
alter table public.acessos drop constraint if exists acessos_papel_check;
alter table public.acessos add constraint acessos_papel_check check (papel in ('administrador', 'coordenador', 'preparador', 'direcao', 'modalidade'));

create or replace function public.minhas_modalidades() returns text[]
language sql stable security definer set search_path = public as $$
  select coalesce((select modalidades from public.acessos where id = lower(coalesce(auth.jwt() ->> 'email', ''))), '{}')
$$;
-- Equipa técnica e direção veem tudo
create or replace function public.e_interno() returns boolean language sql stable set search_path = public as $$
  select public.papel() in ('administrador', 'coordenador', 'preparador', 'direcao') $$;
create or replace function public.e_modalidade() returns boolean language sql stable set search_path = public as $$
  select public.papel() = 'modalidade' $$;
-- A equipa (escalão) é de uma das modalidades da pessoa?
create or replace function public.equipa_minha(eid text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.equipas e where e.id = eid and e.data ->> 'modalidade' = any(public.minhas_modalidades()))
$$;

-- 2) Acabar com a leitura pública (sem conta)
do $$
declare t text;
begin
  foreach t in array array['equipas','alteracoes','exercicios','plano','sessoes','avaliacoes'] loop
    execute format('drop policy if exists ler_publico on public.%I', t);
    execute format('drop policy if exists interno_ler on public.%I', t);
    execute format('create policy interno_ler on public.%I for select to authenticated using (public.e_interno())', t);
  end loop;
  -- 3) Papel modalidade: planos, exercícios e calendário geral (iguais para todos)
  foreach t in array array['exercicios','plano','planos','semanas','material'] loop
    execute format('drop policy if exists modalidade_ler on public.%I', t);
    execute format('create policy modalidade_ler on public.%I for select to authenticated using (public.e_modalidade())', t);
  end loop;
  -- ... e só as equipas, sessões, avaliações e atletas da sua modalidade
  foreach t in array array['sessoes','avaliacoes','atletas','planeadas','alteracoes'] loop
    execute format('drop policy if exists modalidade_ler on public.%I', t);
    execute format('create policy modalidade_ler on public.%I for select to authenticated using (public.e_modalidade() and public.equipa_minha(data ->> ''equipaId''))', t);
  end loop;
end $$;
drop policy if exists modalidade_ler on public.equipas;
create policy modalidade_ler on public.equipas for select to authenticated using (public.e_modalidade() and data ->> 'modalidade' = any(public.minhas_modalidades()));

revoke select on all tables in schema public from anon;
