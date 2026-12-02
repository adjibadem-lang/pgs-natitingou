# V16.2 - Étape 2 : Logique argent + modèle (sur V16.1)
- Bénéfice réel: (vente-achat)*qté, plus ventes*0.2. products.json a prix_achat (82%) + prix_gros (92%) - À CORRIGER avec vos vrais prix d'achat dans Stock.
- Gros/Détail respecté: prix_gros si Gros.
- Quantité <=0 bloquée, ne peut plus augmenter le stock.
- Caisse = jour uniquement, annulées exclues.
- Facture persistante PGS-1001... en localStorage, date = date de vente.
- Vente multi-produits: Ajouter au panier + Valider le panier = 1 facture.
- Créer un compte crée un accès (pgs_users), plus un client.
- Produit identifié par id (p...), plus par nom.
- Témoignages inventés retirés, promo en dur remplacée par placeholder.
- alert/prompt/confirm -> toastMsg.
- Tableaux/formulaires alignés à gauche.
- Vitrine publique sans connexion (bouton login).
- Module Livreur: page liste des ventes à livrer.
- Manifest + SW hors-ligne de base.
Prochaine étape V16.3: sécurité rôle + CSS variables figées + recherche réelle.
