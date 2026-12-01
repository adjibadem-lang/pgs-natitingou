
-- PGS NATITINGOU - Base de donnees a coller dans Supabase > SQL Editor > New Query > Run
-- Ne change rien, colle tout d'un coup

-- 1. USERS
create table if not exists users (
  id uuid primary key default gen_random_uuid(),
  nom text not null,
  telephone text unique not null,
  mot_de_passe_hash text not null,
  role text not null check (role in ('PDG','Gerant','Caissiere','Livreur')),
  statut text default 'Actif' check (statut in ('Actif','Suspendu')),
  cree_le timestamptz default now()
);

-- 2. PRODUCTS
create table if not exists products (
  id uuid primary key default gen_random_uuid(),
  nom text not null,
  categorie text not null,
  unite text default 'Piece',
  prix_gros numeric default 0,
  prix_detail numeric default 0,
  prix_achat numeric default 0,
  stock numeric default 0,
  seuil numeric default 10,
  statut text default 'Actif'
);

-- 3. CLIENTS
create table if not exists clients (
  id uuid primary key default gen_random_uuid(),
  nom text not null,
  telephone text,
  type text default 'Particulier',
  solde_du numeric default 0,
  cree_le timestamptz default now()
);

-- 4. SALES
create table if not exists sales (
  id uuid primary key default gen_random_uuid(),
  numero_facture text,
  client_id uuid references clients(id),
  vendeur_id uuid references users(id),
  type text default 'Detail' check (type in ('Gros','Detail')),
  total numeric default 0,
  benefice numeric default 0,
  mode_paiement text,
  statut text default 'Payee',
  date timestamptz default now()
);

-- 5. SALE ITEMS
create table if not exists sale_items (
  id uuid primary key default gen_random_uuid(),
  sale_id uuid references sales(id) on delete cascade,
  product_id uuid references products(id),
  quantite numeric default 1,
  prix_unitaire numeric default 0,
  sous_total numeric default 0
);

-- 6. SUPPLIERS - PDG SEUL
create table if not exists suppliers (
  id uuid primary key default gen_random_uuid(),
  nom text not null,
  telephone text,
  produits_fournis text,
  montant_du numeric default 0,
  statut text default 'Actif'
);

-- 7. ARRIVALS - PDG SEUL
create table if not exists arrivals (
  id uuid primary key default gen_random_uuid(),
  fournisseur_id uuid references suppliers(id),
  date timestamptz default now(),
  total numeric default 0,
  paye numeric default 0,
  du numeric default 0
);

-- 8. CASH REGISTERS
create table if not exists cash_registers (
  id uuid primary key default gen_random_uuid(),
  date date default current_date,
  fond_caisse numeric default 50000,
  especes_attendu numeric default 0,
  mtn numeric default 0,
  moov numeric default 0,
  celtiis numeric default 0,
  virement numeric default 0,
  statut text default 'Ouverte'
);

-- 9. STOCK MOVEMENTS
create table if not exists stock_movements (
  id uuid primary key default gen_random_uuid(),
  product_id uuid references products(id),
  type text,
  quantite numeric default 0,
  stock_avant numeric default 0,
  stock_apres numeric default 0,
  motif text,
  user_id uuid references users(id),
  date timestamptz default now()
);

-- 10. CORRECTION REQUESTS
create table if not exists correction_requests (
  id uuid primary key default gen_random_uuid(),
  sale_id uuid references sales(id),
  demande_par uuid references users(id),
  motif text,
  statut text default 'En attente',
  date timestamptz default now()
);

-- 11. LOSSES
create table if not exists losses (
  id uuid primary key default gen_random_uuid(),
  product_id uuid references products(id),
  quantite numeric default 0,
  motif text,
  date timestamptz default now(),
  user_id uuid references users(id)
);

-- SECURITE : Active RLS et pour commencer, autorise l'acces (on resserrera apres avec Auth)
alter table users enable row level security;
alter table products enable row level security;
alter table clients enable row level security;
alter table sales enable row level security;
alter table sale_items enable row level security;
alter table suppliers enable row level security;
alter table arrivals enable row level security;
alter table cash_registers enable row level security;
alter table stock_movements enable row level security;
alter table correction_requests enable row level security;
alter table losses enable row level security;

-- Politiques temporaires pour tester (a resserrer en production)
create policy "allow_all_users" on users for all using (true) with check (true);
create policy "allow_all_products" on products for all using (true) with check (true);
create policy "allow_all_clients" on clients for all using (true) with check (true);
create policy "allow_all_sales" on sales for all using (true) with check (true);
create policy "allow_all_sale_items" on sale_items for all using (true) with check (true);
create policy "allow_all_suppliers" on suppliers for all using (true) with check (true);
create policy "allow_all_arrivals" on arrivals for all using (true) with check (true);
create policy "allow_all_cash" on cash_registers for all using (true) with check (true);
create policy "allow_all_movements" on stock_movements for all using (true) with check (true);
create policy "allow_all_corrections" on correction_requests for all using (true) with check (true);
create policy "allow_all_losses" on losses for all using (true) with check (true);

-- FOURNISSEUR DE DEPART
insert into suppliers (nom, telephone, produits_fournis, montant_du) values ('Moussiliou ADJIBADE','0197407811','Ciment, Fer, Peinture, Quincaillerie',0) on conflict do nothing;
