-- Cole tudo isto no SQL Editor do Supabase e clique em Run.

create table perfis (
  id uuid primary key references auth.users on delete cascade,
  email text,
  nome text,
  admin boolean not null default false,
  acesso_ate date
);

create table fichas (
  aluno_id uuid primary key references perfis(id) on delete cascade,
  rotina text,
  dias jsonb not null default '[]',
  atualizado timestamptz default now()
);

alter table perfis enable row level security;
alter table fichas enable row level security;

create function eh_admin() returns boolean
language sql security definer stable set search_path = public as $$
  select coalesce((select admin from perfis where id = auth.uid()), false)
$$;

create function acesso_ativo() returns boolean
language sql security definer stable set search_path = public as $$
  select coalesce((select acesso_ate >= current_date from perfis where id = auth.uid()), false)
$$;

-- cria o perfil automaticamente quando alguém cria conta (sem acesso até você liberar)
create function novo_usuario() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into perfis (id, email, nome)
  values (new.id, new.email, coalesce(new.raw_user_meta_data->>'nome', ''));
  return new;
end $$;

create trigger ao_criar_usuario after insert on auth.users
for each row execute function novo_usuario();

-- perfis: cada um vê o seu; o professor vê e edita todos
create policy "ver perfil" on perfis for select
  using (id = auth.uid() or eh_admin());
create policy "admin edita perfis" on perfis for update
  using (eh_admin()) with check (eh_admin());

-- fichas: o aluno só lê a própria ficha ENQUANTO o acesso estiver em dia
create policy "aluno le ficha" on fichas for select
  using (aluno_id = auth.uid() and acesso_ativo());
create policy "admin gerencia fichas" on fichas for all
  using (eh_admin()) with check (eh_admin());

-- DEPOIS de criar a sua conta no app, rode isto com o seu e-mail para virar professor:
-- update perfis set admin = true where email = 'SEU_EMAIL_AQUI';
