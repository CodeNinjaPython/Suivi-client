-- =====================================================================
-- MIGRATION à appliquer sur la base LIVE (Supabase → SQL Editor → Run)
-- Contenu : compter les ouvertures du lien de livraison par le client,
--           en miroir exact de ce qui existe déjà pour les consultations
--           de la page de suivi (view_count / project_views).
-- Idempotent : peut être ré-exécuté sans casse.
-- =====================================================================

-- 1) Compteurs sur le projet
alter table projects
  add column if not exists delivery_click_count int not null default 0,
  add column if not exists last_delivery_click_at timestamptz;

-- 2) Journal des ouvertures (une ligne par clic sur le lien de livraison)
create table if not exists delivery_clicks (
  id          bigint generated always as identity primary key,
  project_id  uuid references projects(id) on delete cascade,
  clicked_at  timestamptz not null default now(),
  user_agent  text
);
create index if not exists delivery_clicks_project_idx
  on delivery_clicks (project_id, clicked_at desc);

alter table delivery_clicks enable row level security;
-- Seul l'admin lit le journal ; le client n'y accède pas.
drop policy if exists "admin lit les clics livraison" on delivery_clicks;
create policy "admin lit les clics livraison" on delivery_clicks for select
  using (is_admin());

-- 3) Compteur + journal. Anti-abus : 1 enregistrement max / 15 s par projet
--    (un double-clic ou un aller-retour ne gonfle pas le compteur).
create or replace function register_delivery_click(token text, ua text default null)
returns void language plpgsql security definer set search_path = public as $$
declare pid uuid; last timestamptz;
begin
  select id, last_delivery_click_at into pid, last from projects where public_token = token;
  if pid is null then return; end if;
  if last is not null and last > now() - interval '15 seconds' then return; end if;  -- throttle
  update projects
     set delivery_click_count = coalesce(delivery_click_count, 0) + 1,
         last_delivery_click_at = now()
   where id = pid;
  insert into delivery_clicks (project_id, user_agent) values (pid, left(ua, 400));
end;
$$;

grant execute on function register_delivery_click to anon;

-- 4) Les compteurs ne sont pas une modification du projet.
--    Sans ça, chaque visite du client (et maintenant chaque clic de livraison)
--    met à jour `updated_at` : le badge « inactif 14 j » de l'admin se remet à
--    zéro tout seul et la stat « livrés ce mois » suit les visites. On garde
--    donc `updated_at` intact quand une écriture ne touche QUE les compteurs.
create or replace function set_updated_at()
returns trigger language plpgsql as $$
declare compteurs text[] := array[
  'view_count', 'last_viewed_at', 'delivery_click_count', 'last_delivery_click_at', 'updated_at'
];
begin
  if tg_op = 'UPDATE'
     and to_jsonb(new) - compteurs = to_jsonb(old) - compteurs then
    new.updated_at = old.updated_at;   -- rien de « réel » n'a changé
    return new;
  end if;
  new.updated_at = now();
  return new;
end;
$$;
