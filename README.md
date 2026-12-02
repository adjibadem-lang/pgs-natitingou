# PGS V21 - Correctifs

## Supabase (à brancher)
1. Créez projet Supabase, tables: products, clients, sales, users (avec id uuid, pas nom).
2. Activez RLS: DENY par défaut, puis policies par rôle via auth.uid() + table profiles(role). NE JAMAIS using(true).
3. Stockez mot de passe via Supabase Auth uniquement, jamais colonne mot_de_passe_hash lisible.
4. Collez SUPABASE_URL + ANON_KEY dans index.html (window._supabase) et remplacez syncSupabase() par upsert.
5. Épinglez supabase-js@2.44.4 (déjà fait, avec defer).

## WhatsApp
Lien corrigé: https://wa.me/2290197407811 (Bénin 10 chiffres, garde 01).
Testez qu'il ouvre la bonne conversation.

## Sécurité
- Pas de mdp en clair, hachage SHA-256 local + Auth en prod.
- Pas de sélecteur de rôle, rôle vérifié à chaque action.
- escapeHtml partout.
- vercel.json avec headers sécurité (voir fichier).

## Logique
- prix_achat + prix_gros réels, bénéfice = (vente-achat)*qté
- quantité >0, multi-produits, dates réelles, facture persistante PGS-1000+, caisse jour uniquement, annulées exclues.
