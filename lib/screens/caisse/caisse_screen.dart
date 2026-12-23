// ============================================================
// FICHIER : lib/screens/caisse/caisse_screen.dart
// ============================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../main.dart';
import '../../models/article.dart';
import '../../services/auth_service.dart';
import '../../services/dette_service.dart';
import '../../services/vente_service.dart';
import 'receipt_screen.dart';

class CaisseScreen extends StatefulWidget {
  const CaisseScreen({
    super.key,
    required this.profile,
    required this.articles,
    required this.isLoadingStock,
    required this.venteService,
    this.detteService,
    required this.onRefreshStock,
    required this.onVenteEnregistree,
    this.onDetteAjoutee,
  });

  final UserProfile profile;
  final List<Article> articles;
  final bool isLoadingStock;
  final VenteService venteService;
  final DetteService? detteService;
  final Future<void> Function() onRefreshStock;
  final void Function(Vente vente, Map<String, int> vendus) onVenteEnregistree;
  final void Function(Dette dette)? onDetteAjoutee;

  @override
  State<CaisseScreen> createState() => _CaisseScreenState();
}

class _CaisseScreenState extends State<CaisseScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Map<String, int> _panier = <String, int>{};

  String _query = '';
  String _selectedCategory = 'Tous';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<String> get _categories {
    final Set<String> unique = <String>{'Tous'};
    for (final Article a in widget.articles) {
      if (a.categorie.trim().isNotEmpty) {
        unique.add(a.categorie.trim());
      }
    }
    return unique.toList();
  }

  List<Article> get _filteredArticles {
    final String q = _query.trim().toLowerCase();
    return widget.articles.where((Article a) {
      if (_selectedCategory != 'Tous' &&
          a.categorie.trim() != _selectedCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return a.nom.toLowerCase().contains(q) ||
          (a.codeBarres?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  int get _totalItemsInCart =>
      _panier.values.fold<int>(0, (int sum, int q) => sum + q);

  double get _totalAmount {
    double total = 0;
    for (final Article a in widget.articles) {
      final int qty = _panier[a.id] ?? 0;
      if (qty > 0) total += a.prixVente * qty;
    }
    return total;
  }

  void _increment(Article article) {
    final int current = _panier[article.id] ?? 0;
    if (current >= article.quantite) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Stock maximum atteint pour « ${article.nom} » (${article.quantite}).',
            ),
            backgroundColor: BoutikColors.alert,
            duration: const Duration(seconds: 2),
          ),
        );
      return;
    }
    setState(() => _panier[article.id] = current + 1);
  }

  void _decrement(Article article) {
    final int current = _panier[article.id] ?? 0;
    if (current <= 1) {
      setState(() => _panier.remove(article.id));
    } else {
      setState(() => _panier[article.id] = current - 1);
    }
  }

  void _clearCart() {
    if (_panier.isEmpty) return;
    setState(() => _panier.clear());
  }

  Future<void> _openCheckoutSheet() async {
    if (_panier.isEmpty) return;

    final _CheckoutResult? result = await showModalBottomSheet<_CheckoutResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        return _CheckoutSheet(
          profile: widget.profile,
          articles: widget.articles,
          panier: Map<String, int>.from(_panier),
          totalAmount: _totalAmount,
          totalItems: _totalItemsInCart,
          venteService: widget.venteService,
          detteService: widget.detteService ?? DetteService(),
        );
      },
    );

    if (result == null || !mounted) return;

    final Map<String, int> vendus = Map<String, int>.from(_panier);
    setState(() => _panier.clear());
    widget.onVenteEnregistree(result.vente, vendus);
    if (result.dette != null) {
      widget.onDetteAjoutee?.call(result.dette!);
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReceiptScreen(
          vente: result.vente,
          nomBoutique: widget.profile.nomBoutique,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<String> categories = _categories;
    final List<Article> filtered = _filteredArticles;
    final int cartCount = _totalItemsInCart;
    final double total = _totalAmount;

    if (!categories.contains(_selectedCategory)) {
      _selectedCategory = 'Tous';
    }

    return Scaffold(
      backgroundColor: BoutikColors.background,
      body: Column(
        children: <Widget>[
          // En-tête bleu ardoise 'Nouvelle Vente' + badge compteur
          Container(
            width: double.infinity,
            color: BoutikColors.primary,
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.of(context).padding.top + 16,
              16,
              18,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Nouvelle Vente',
                    style: textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (cartCount > 0)
                  TextButton(
                    onPressed: _clearCart,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white70,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: Size.zero,
                    ),
                    child: const Text('Vider'),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: cartCount > 0
                        ? BoutikColors.action
                        : Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.shopping_bag_outlined,
                        size: 15,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '$cartCount',
                        style: textTheme.labelMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Recherche & filtres catégorie
          Container(
            color: BoutikColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              children: <Widget>[
                TextField(
                  controller: _searchController,
                  onChanged: (String value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: 'Rechercher par nom ou code-barres...',
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: BoutikColors.textMuted,
                      size: 20,
                    ),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: BoutikColors.textMuted,
                            ),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: categories.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (BuildContext context, int index) {
                      final String cat = categories[index];
                      final bool active = cat == _selectedCategory;
                      return Material(
                        color: active
                            ? BoutikColors.primary
                            : BoutikColors.background,
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () =>
                              setState(() => _selectedCategory = cat),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: active
                                    ? BoutikColors.primary
                                    : BoutikColors.border,
                              ),
                            ),
                            child: Text(
                              cat,
                              style: textTheme.labelMedium?.copyWith(
                                color: active
                                    ? Colors.white
                                    : BoutikColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: BoutikColors.border),

          // Liste des articles
          Expanded(
            child: RefreshIndicator(
              color: BoutikColors.action,
              onRefresh: widget.onRefreshStock,
              child: widget.isLoadingStock && widget.articles.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: BoutikColors.action,
                      ),
                    )
                  : filtered.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(24),
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 32,
                              ),
                              decoration: BoxDecoration(
                                color: BoutikColors.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: BoutikColors.border),
                              ),
                              child: Column(
                                children: <Widget>[
                                  const Icon(
                                    Icons.search_off_rounded,
                                    color: BoutikColors.textMuted,
                                    size: 36,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Aucun article trouvé',
                                    style: textTheme.titleSmall?.copyWith(
                                      color: BoutikColors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Vérifiez le nom, le code-barres ou la catégorie sélectionnée.',
                                    textAlign: TextAlign.center,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: BoutikColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (BuildContext context, int index) {
                            final Article article = filtered[index];
                            final int qtyInCart = _panier[article.id] ?? 0;
                            final bool outOfStock = article.quantite <= 0;
                            final bool selected = qtyInCart > 0;
                            final bool atMax = qtyInCart >= article.quantite;

                            return Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: BoutikColors.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: selected
                                      ? BoutikColors.action
                                      : BoutikColors.border,
                                  width: selected ? 1.6 : 1,
                                ),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          article.nom,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.titleSmall?.copyWith(
                                            color: outOfStock
                                                ? BoutikColors.textMuted
                                                : BoutikColors.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          outOfStock
                                              ? '${article.categorie} · Rupture de stock'
                                              : '${article.categorie} · ${article.quantite} dispo',
                                          style: textTheme.bodySmall?.copyWith(
                                            color: outOfStock
                                                ? BoutikColors.alert
                                                : (article.isLowStock
                                                    ? BoutikColors.alert
                                                    : BoutikColors.textMuted),
                                            fontWeight:
                                                outOfStock || article.isLowStock
                                                    ? FontWeight.w600
                                                    : FontWeight.w400,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          formatFcfa(article.prixVente),
                                          style: textTheme.titleSmall?.copyWith(
                                            color: BoutikColors.action,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  if (outOfStock)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF2F2),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: const Color(0xFFFECACA),
                                        ),
                                      ),
                                      child: Text(
                                        'Épuisé',
                                        style: textTheme.labelSmall?.copyWith(
                                          color: BoutikColors.alert,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    )
                                  else if (!selected)
                                    Material(
                                      color: BoutikColors.action,
                                      borderRadius: BorderRadius.circular(12),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(12),
                                        onTap: () => _increment(article),
                                        child: const SizedBox(
                                          width: 44,
                                          height: 44,
                                          child: Icon(
                                            Icons.add_rounded,
                                            color: Colors.white,
                                            size: 24,
                                          ),
                                        ),
                                      ),
                                    )
                                  else
                                    Container(
                                      decoration: BoxDecoration(
                                        color: BoutikColors.action
                                            .withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: BoutikColors.action
                                              .withValues(alpha: 0.4),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          IconButton(
                                            onPressed: () =>
                                                _decrement(article),
                                            visualDensity:
                                                VisualDensity.compact,
                                            constraints: const BoxConstraints(
                                              minWidth: 38,
                                              minHeight: 38,
                                            ),
                                            icon: const Icon(
                                              Icons.remove_rounded,
                                              color: BoutikColors.primary,
                                              size: 20,
                                            ),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                            ),
                                            child: Text(
                                              '$qtyInCart',
                                              style: textTheme.titleSmall
                                                  ?.copyWith(
                                                color: BoutikColors.primary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          IconButton(
                                            onPressed: atMax
                                                ? null
                                                : () => _increment(article),
                                            visualDensity:
                                                VisualDensity.compact,
                                            constraints: const BoxConstraints(
                                              minWidth: 38,
                                              minHeight: 38,
                                            ),
                                            icon: Icon(
                                              Icons.add_rounded,
                                              color: atMax
                                                  ? BoutikColors.textMuted
                                                  : BoutikColors.action,
                                              size: 20,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ),

          // Bandeau fixe en bas : Total + Bouton vert Encaisser →
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: const BoxDecoration(
              color: BoutikColors.surface,
              border: Border(
                top: BorderSide(color: BoutikColors.border, width: 1),
              ),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        cartCount > 0
                            ? 'Total ($cartCount article${cartCount > 1 ? 's' : ''})'
                            : 'Total panier',
                        style: textTheme.bodySmall?.copyWith(
                          color: BoutikColors.textMuted,
                        ),
                      ),
                      Text(
                        formatFcfa(total),
                        style: textTheme.titleMedium?.copyWith(
                          color: BoutikColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 152,
                  child: ElevatedButton(
                    onPressed: cartCount > 0 ? _openCheckoutSheet : null,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    child: const Text('Encaisser →'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckoutResult {
  const _CheckoutResult({required this.vente, this.dette});

  final Vente vente;
  final Dette? dette;
}

class _CheckoutSheet extends StatefulWidget {
  const _CheckoutSheet({
    required this.profile,
    required this.articles,
    required this.panier,
    required this.totalAmount,
    required this.totalItems,
    required this.venteService,
    required this.detteService,
  });

  final UserProfile profile;
  final List<Article> articles;
  final Map<String, int> panier;
  final double totalAmount;
  final int totalItems;
  final VenteService venteService;
  final DetteService detteService;

  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  final TextEditingController _clientController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  String _modePaiement = 'Espèces';
  bool _isSubmitting = false;
  String? _error;

  static const List<Map<String, dynamic>> _modes = <Map<String, dynamic>>[
    <String, dynamic>{
      'label': 'Espèces',
      'icon': Icons.payments_outlined,
    },
    <String, dynamic>{
      'label': 'Orange Money',
      'icon': Icons.phone_android_rounded,
    },
    <String, dynamic>{
      'label': 'Moov Money',
      'icon': Icons.account_balance_wallet_outlined,
    },
    <String, dynamic>{
      'label': 'À crédit',
      'icon': Icons.menu_book_outlined,
    },
  ];

  bool get _isCredit => _modePaiement == 'À crédit';

  @override
  void dispose() {
    _clientController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _confirmSale() async {
    final String clientClean = _clientController.text.trim();
    final String telClean = DetteService.cleanPhone(_phoneController.text);

    if (_isCredit) {
      if (clientClean.isEmpty) {
        setState(() {
          _error = 'Veuillez saisir le nom du client pour une vente à crédit.';
        });
        return;
      }
      if (telClean.length != 8) {
        setState(() {
          _error =
              'Veuillez saisir un numéro +226 valide à 8 chiffres pour ce crédit.';
        });
        return;
      }
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      final Vente vente = await widget.venteService.enregistrerVente(
        boutiqueId: widget.profile.boutiqueId,
        vendeurNom: widget.profile.nomComplet.isNotEmpty
            ? widget.profile.nomComplet
            : (widget.profile.role == 'gerant' ? 'Gérant' : 'Caissier'),
        clientNom: clientClean,
        modePaiement: _modePaiement,
        stockArticles: widget.articles,
        panier: widget.panier,
      );

      Dette? createdDette;
      if (_isCredit) {
        createdDette = await widget.detteService.ajouterDette(
          boutiqueId: widget.profile.boutiqueId,
          clientNom: clientClean,
          clientTelephone: telClean,
          montant: vente.montantTotal,
          note: 'Vente à crédit — Ticket #${vente.numeroTicket}',
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(
        _CheckoutResult(vente: vente, dette: createdDette),
      );
    } on VenteExceptionMessage catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } on DetteExceptionMessage catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
      decoration: const BoxDecoration(
        color: BoutikColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: BoutikColors.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Finaliser l\'encaissement',
                    style: textTheme.titleMedium?.copyWith(
                      color: BoutikColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const Divider(color: BoutikColors.border),
            const SizedBox(height: 14),

            // Récap montant
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _isCredit
                    ? const Color(0xFFFEF2F2)
                    : BoutikColors.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _isCredit
                      ? const Color(0xFFFECACA)
                      : BoutikColors.border,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    '${widget.totalItems} article${widget.totalItems > 1 ? 's' : ''}'
                    '${_isCredit ? ' • À crédit' : ''}',
                    style: textTheme.bodyMedium?.copyWith(
                      color: _isCredit
                          ? BoutikColors.alert
                          : BoutikColors.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    formatFcfa(widget.totalAmount),
                    style: textTheme.titleLarge?.copyWith(
                      color: _isCredit
                          ? BoutikColors.alert
                          : BoutikColors.action,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Text(
              'Mode de paiement',
              style: textTheme.labelLarge?.copyWith(
                color: BoutikColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            for (final Map<String, dynamic> mode in _modes) ...<Widget>[
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _PaymentModeTile(
                  label: mode['label'] as String,
                  icon: mode['icon'] as IconData,
                  selected: _modePaiement == mode['label'],
                  isAlert: mode['label'] == 'À crédit',
                  onTap: () => setState(() {
                    _modePaiement = mode['label'] as String;
                    _error = null;
                  }),
                ),
              ),
            ],
            const SizedBox(height: 8),

            Text(
              _isCredit
                  ? 'Nom du client (obligatoire)'
                  : 'Nom du client (optionnel)',
              style: textTheme.labelLarge?.copyWith(
                color: BoutikColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _clientController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                hintText: 'Ex : Karim Sawadogo',
                prefixIcon: Icon(
                  Icons.person_outline_rounded,
                  color: _isCredit ? BoutikColors.alert : BoutikColors.action,
                  size: 20,
                ),
              ),
            ),

            if (_isCredit) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                'Téléphone +226 du client (obligatoire)',
                style: textTheme.labelLarge?.copyWith(
                  color: BoutikColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(8),
                ],
                decoration: const InputDecoration(
                  hintText: '70123456',
                  prefixIcon: Padding(
                    padding: EdgeInsets.only(left: 14, right: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          '+226',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: BoutikColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: BoutikColors.alert,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Cette vente sera ajoutée automatiquement au Carnet de Dettes.',
                        style: textTheme.labelSmall?.copyWith(
                          color: const Color(0xFF991B1B),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (_error != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: textTheme.bodySmall?.copyWith(
                  color: BoutikColors.alert,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 18),

            ElevatedButton(
              onPressed: _isSubmitting ? null : _confirmSale,
              style: _isCredit
                  ? ElevatedButton.styleFrom(
                      backgroundColor: BoutikColors.alert,
                      foregroundColor: Colors.white,
                    )
                  : null,
              child: _isSubmitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      _isCredit
                          ? 'Enregistrer à crédit • ${formatFcfa(widget.totalAmount)}'
                          : 'Valider • ${formatFcfa(widget.totalAmount)}',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentModeTile extends StatelessWidget {
  const _PaymentModeTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.isAlert = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final bool isAlert;

  @override
  Widget build(BuildContext context) {
    final Color activeColor =
        isAlert ? BoutikColors.alert : BoutikColors.action;
    return Material(
      color: selected
          ? activeColor.withValues(alpha: 0.08)
          : BoutikColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? activeColor : BoutikColors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                icon,
                size: 20,
                color: selected ? activeColor : BoutikColors.textMuted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: BoutikColors.primary,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                size: 20,
                color: selected ? activeColor : BoutikColors.border,
              ),
            ],
          ),
        ),
      ),
    );
  }
}