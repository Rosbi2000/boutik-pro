🏪 BoutikPro — Logiciel de Gestion de Boutique & Caisse (Flutter & Supabase)

BoutikPro est une solution complète de gestion commerciale (Mobile Android & Bureau Windows) conçue pour aider les commerçants au Burkina Faso à digitaliser leur activité : encaissement rapide, suivi des stocks, gestion des dettes clients et génération de reçus.

✨ Fonctionnalités principales

📊 Tableau de bord & Multi-plateforme
Adaptatif Mobile & PC Windows : Barre de navigation inférieure sur smartphone et menu latéral (`NavigationRail`) sur grand écran ordinateur.
Indicateurs en temps réel : Suivi du chiffre d'affaires journalier, du bénéfice net (réservé au Gérant) et alertes automatiques de stock faible.

🛒 Point de Vente (Caisse) & Facturation
Encaissement rapide : Recherche instantanée, sélection des quantités et mise à jour automatique du stock.
Modes de paiement locaux : Espèces, Orange Money, Moov Money et vente À crédit.
Reçus & Partage : Génération de tickets de caisse avec QR Code de vérification, export PDF et envoi direct sur WhatsApp.

📦 Inventaire & Carnet de Dettes
Gestion des stocks : Suivi des prix d'achat, prix de vente, valeur totale du stock et seuils d'alerte.
Carnet de dettes clients : Enregistrement automatique des ventes à crédit, suivi des remboursements partiels et relance client en un clic sur WhatsApp.

🔐 Sécurité & Gestion des Rôles
Connexion adaptée au contexte local : Authentification par numéro de téléphone (`+226`) et récupération sécurisée.
Séparation des accès (RBAC & RLS Supabase) :
   Gérant : Accès complet (bénéfices, modification des stocks/prix, création des comptes caissiers).
   Caissier : Accès restreint à la caisse, à la consultation du stock et à l'encaissement des dettes.

🛠️ Stack Technique
Frontend : Flutter (3.50.0) & Dart (Android + Windows Desktop)
Backend & Sécurité : Supabase (PostgreSQL, Auth, Row Level Security)
Outils & Packages : `supabase_flutter`, `pdf`, `printing`, `qr_flutter`, `share_plus`

🚀 Installation en local

1. Cloner le dépôt :
   ```bash
   git clone https://github.com/Rosbi2000/boutik-pro.git
   ```
2. Installer les dépendances :
   ```bash
   flutter pub get
   ```
3. Configurer vos identifiants Supabase dans `lib/main.dart` et lancer l'application :
   ```bash
   flutter run
   ```
