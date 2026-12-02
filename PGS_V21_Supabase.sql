-- PGS NATITINGOU V21 — base sécurisée
-- 1) Supabase > Authentication > Providers > Email : désactiver "Confirm email".
-- 2) Coller ce script dans SQL Editor > Run (sur un projet neuf ou après suppression de l'ancien schéma).
-- 3) Créer chaque employé : Authentication > Users > Add user, email = TELEPHONE@pgs.app (ex. 0197407811@pgs.app) + mot de passe.
-- 4) Donner son rôle à chaque compte (exemple PDG en bas du fichier).

create table profiles (
  id uuid primary key references auth.users on delete cascade,
  nom text not null,
  role text not null check (role in ('PDG','Gerant','Caissiere','Livreur')),
  actif boolean not null default true
);
create function my_role() returns text language sql stable security definer set search_path = public as $$
  select role from profiles where id = auth.uid() and actif $$;

create table products (
  id uuid primary key default gen_random_uuid(),
  nom text not null unique,
  categorie text not null default 'À classer',
  prix_achat numeric not null default 0 check (prix_achat >= 0),
  prix_gros numeric not null default 0 check (prix_gros >= 0),
  prix_detail numeric not null default 0 check (prix_detail >= 0),
  stock numeric not null default 0 check (stock >= 0),
  seuil numeric not null default 10,
  actif boolean not null default true
);
create table clients (
  id uuid primary key default gen_random_uuid(),
  nom text not null unique,
  telephone text,
  solde_du numeric not null default 0 check (solde_du >= 0),
  cree_le timestamptz not null default now()
);
create sequence facture_seq start 1001;
create table sales (
  id uuid primary key default gen_random_uuid(),
  numero text not null unique default ('PGS-' || nextval('facture_seq')::text),
  client_id uuid references clients(id),
  vendeur_id uuid references profiles(id) default auth.uid(),
  type text not null check (type in ('Detail','Gros')),
  mode_paiement text not null check (mode_paiement in ('Espèces','MTN','Moov','Celtiis','Virement','Crédit')),
  total numeric not null default 0,
  annulee boolean not null default false,
  motif_annulation text,
  date timestamptz not null default now()
);
create table sale_items (
  id uuid primary key default gen_random_uuid(),
  sale_id uuid not null references sales(id) on delete cascade,
  product_id uuid not null references products(id),
  quantite numeric not null check (quantite > 0),
  prix_unitaire numeric not null,
  prix_achat numeric not null default 0
);
create table stock_movements (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references products(id),
  delta numeric not null,
  motif text,
  user_id uuid default auth.uid(),
  date timestamptz not null default now()
);
create table cash_closings (
  id uuid primary key default gen_random_uuid(),
  date date not null default current_date,
  user_id uuid not null default auth.uid(),
  fond numeric not null, attendu numeric not null, compte numeric not null, ecart numeric not null,
  unique (date, user_id)
);
create table charges (
  id uuid primary key default gen_random_uuid(),
  libelle text not null,
  categorie text not null,
  montant numeric not null check (montant > 0),
  user_id uuid default auth.uid(),
  date timestamptz not null default now()
);
create table price_log (
  id uuid primary key default gen_random_uuid(),
  product_id uuid, champ text, ancien numeric, nouveau numeric,
  user_id uuid default auth.uid(), date timestamptz not null default now()
);

create function log_prices() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.prix_detail <> old.prix_detail then insert into price_log(product_id,champ,ancien,nouveau) values (new.id,'prix_detail',old.prix_detail,new.prix_detail); end if;
  if new.prix_gros   <> old.prix_gros   then insert into price_log(product_id,champ,ancien,nouveau) values (new.id,'prix_gros',old.prix_gros,new.prix_gros); end if;
  if new.prix_achat  <> old.prix_achat  then insert into price_log(product_id,champ,ancien,nouveau) values (new.id,'prix_achat',old.prix_achat,new.prix_achat); end if;
  return new;
end $$;
create trigger trg_prices after update on products for each row execute function log_prices();

-- ===== SÉCURITÉ : plus aucune politique "allow all" =====
do $$ declare t text; begin
  foreach t in array array['profiles','products','clients','sales','sale_items','stock_movements','cash_closings','charges','price_log']
  loop execute format('alter table %I enable row level security', t); end loop;
end $$;

create policy p_profiles_self on profiles for select using (id = auth.uid() or my_role() = 'PDG');
create policy p_profiles_pdg  on profiles for all    using (my_role() = 'PDG') with check (my_role() = 'PDG');

create policy p_products_read  on products for select using (my_role() is not null);
create policy p_products_write on products for all    using (my_role() in ('PDG','Gerant')) with check (my_role() in ('PDG','Gerant'));

create policy p_clients_read  on clients for select using (my_role() in ('PDG','Gerant','Caissiere'));
create policy p_clients_write on clients for all    using (my_role() in ('PDG','Gerant')) with check (my_role() in ('PDG','Gerant'));

create policy p_sales_read on sales for select using (my_role() in ('PDG','Gerant') or (my_role() = 'Caissiere' and vendeur_id = auth.uid()));
create policy p_items_read on sale_items for select using (
  my_role() in ('PDG','Gerant') or exists (select 1 from sales s where s.id = sale_id and s.vendeur_id = auth.uid() and my_role() = 'Caissiere'));

create policy p_moves_read   on stock_movements for select using (my_role() in ('PDG','Gerant'));
create policy p_cash_read    on cash_closings   for select using (my_role() in ('PDG','Gerant') or (my_role() = 'Caissiere' and user_id = auth.uid()));
create policy p_cash_insert  on cash_closings   for insert with check (my_role() in ('PDG','Gerant','Caissiere') and user_id = auth.uid());
create policy p_charges_all  on charges         for all    using (my_role() in ('PDG','Gerant')) with check (my_role() in ('PDG','Gerant'));
create policy p_pricelog_read on price_log      for select using (my_role() = 'PDG');
-- Les ventes, annulations et mouvements de stock passent UNIQUEMENT par les fonctions ci-dessous.

-- ===== VENTE ATOMIQUE : prix et stock décidés par le serveur =====
create function create_sale(p_client text, p_type text, p_mode text, p_items jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r text := my_role(); v_client uuid; v_sale uuid; v_num text; v_total numeric := 0;
        it jsonb; p products%rowtype; v_prix numeric; v_q numeric;
begin
  if r is null or r = 'Livreur' then raise exception 'Accès refusé'; end if;
  if jsonb_array_length(p_items) = 0 then raise exception 'Panier vide'; end if;
  if p_mode = 'Crédit' and coalesce(trim(p_client),'') = '' then raise exception 'Le nom du client est obligatoire pour un crédit'; end if;
  if coalesce(trim(p_client),'') <> '' then
    insert into clients(nom) values (trim(p_client)) on conflict (nom) do update set nom = excluded.nom returning id into v_client;
  end if;
  insert into sales(client_id,type,mode_paiement) values (v_client,p_type,p_mode) returning id, numero into v_sale, v_num;
  for it in select value from jsonb_array_elements(p_items) loop
    v_q := (it->>'qte')::numeric;
    if v_q is null or v_q <= 0 then raise exception 'Quantité invalide'; end if;
    select * into p from products where id = (it->>'id')::uuid and actif for update;
    if not found then raise exception 'Produit introuvable'; end if;
    if p.stock < v_q then raise exception 'Stock insuffisant pour % (reste %)', p.nom, p.stock; end if;
    v_prix := case when p_type = 'Gros' and p.prix_gros > 0 then p.prix_gros else p.prix_detail end;
    update products set stock = stock - v_q where id = p.id;
    insert into sale_items(sale_id,product_id,quantite,prix_unitaire,prix_achat) values (v_sale,p.id,v_q,v_prix,p.prix_achat);
    insert into stock_movements(product_id,delta,motif) values (p.id,-v_q,'Vente ' || v_num);
    v_total := v_total + v_prix * v_q;
  end loop;
  update sales set total = v_total where id = v_sale;
  if p_mode = 'Crédit' then update clients set solde_du = solde_du + v_total where id = v_client; end if;
  return jsonb_build_object('id',v_sale,'numero',v_num,'total',v_total);
end $$;

create function cancel_sale(p_sale uuid, p_motif text) returns void
language plpgsql security definer set search_path = public as $$
declare s sales%rowtype; i record;
begin
  if my_role() not in ('PDG','Gerant') then raise exception 'Réservé au Gérant ou au PDG'; end if;
  if coalesce(trim(p_motif),'') = '' then raise exception 'Motif obligatoire'; end if;
  select * into s from sales where id = p_sale for update;
  if not found or s.annulee then raise exception 'Vente introuvable ou déjà annulée'; end if;
  for i in select product_id, quantite from sale_items where sale_id = p_sale loop
    update products set stock = stock + i.quantite where id = i.product_id;
    insert into stock_movements(product_id,delta,motif) values (i.product_id, i.quantite, 'Annulation ' || s.numero);
  end loop;
  if s.mode_paiement = 'Crédit' and s.client_id is not null then
    update clients set solde_du = greatest(0, solde_du - s.total) where id = s.client_id;
  end if;
  update sales set annulee = true, motif_annulation = trim(p_motif) where id = p_sale;
end $$;

create function adjust_stock(p_product uuid, p_delta numeric, p_motif text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if my_role() not in ('PDG','Gerant') then raise exception 'Réservé au Gérant ou au PDG'; end if;
  update products set stock = stock + p_delta where id = p_product;
  insert into stock_movements(product_id,delta,motif) values (p_product,p_delta,p_motif);
end $$;

create function pay_debt(p_client uuid, p_montant numeric) returns void
language plpgsql security definer set search_path = public as $$
begin
  if my_role() not in ('PDG','Gerant','Caissiere') then raise exception 'Accès refusé'; end if;
  if p_montant is null or p_montant <= 0 then raise exception 'Montant invalide'; end if;
  update clients set solde_du = greatest(0, solde_du - p_montant) where id = p_client;
end $$;

-- ===== PREMIER COMPTE PDG (après l'avoir créé dans Authentication > Users) =====
-- insert into profiles(id, nom, role) select id, 'Moussiliou', 'PDG' from auth.users where email = '0197407811@pgs.app';
