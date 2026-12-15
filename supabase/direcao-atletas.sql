-- Direção vê os nomes dos atletas (só leitura) para ver o resultado de cada atleta nas avaliações
drop policy if exists direcao_ler on public.atletas;
create policy direcao_ler on public.atletas for select to authenticated using (public.e_direcao());
