// ============================================================
// FICHIER : lib/screens/stock/stock_screen.dart
// ============================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../main.dart';
import '../../models/article.dart';
import '../../services/auth_service.dart';
import '../../services/stock_service.dart';

class StockScreen extends StatefulWidget {
  const StockScreen({
    super.key,
    required this.profile,
    required this.articles,
    required this.isLoading,
    required this.errorMessage,
    required this.stockService,
    required this.initialLowStockOnly,
    required this.onLowStockFilterChanged,
    required this.onRefresh,
    required this.onArticlesChanged,
  });

  final UserProfile profile;
  final List<Article> articles;
  final bool isLoading;
  final String? errorMessage;
  final StockService stockService;
  final bool initialLowStockOnly;
  final ValueChanged<bool> onLowStockFilterChanged;
  final Future<void> Function() onRefresh;
  final ValueChanged<List<Article>> onArticlesChanged;

  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  bool get _isGerant => widget.profile.role == 'gerant';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Article> get _filteredArticles {
    final String q = _query.trim().toLowerCase();
    return widget.articles.where((Article a) {
      if (widget.initialLowStockOnly && !a.isLowStock) return false;
      if (q.isEmpty) return true;
      return a.nom.toLowerCase().contains(q) ||
          a.categorie.toLowerCase().contains(q) ||
          (a.codeBarres?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  Future<void> _openArticleModal({Article? article}) async {
    if (!_isGerant) return;

    final bool? changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        return _ArticleFormSheet(
          boutiqueId: widget.profile.boutiqueId,
          stockService: widget.stockService,
          existing: article,
          onSaved: (Article saved, {required bool isNew}) {
            final List<Article> next = List<Article>.from(widget.articles);
            if (isNew) {
              next.add(saved);
            } else {
              final int idx = next.indexWhere((Article a) => a.id == saved.id);
              if (idx >= 0) next[idx] = saved;
            }
            next.sort(
              (Article a, Article b) =>
                  a.nom.toLowerCase().compareTo(b.nom.toLowerCase()),
            );
            widget.onArticlesChanged(next);
          },
          onDeleted: (String id) {
            final List<Article> next =
                widget.articles.where((Article a) => a.id != id).toList();
            widget.onArticlesChanged(next);
          },
        );
      },
    );

    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            article == null ? 'Article ajouté au stock.' : 'Article mis à jour.',
          ),
          backgroundColor: BoutikColors.action,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<Article> filtered = _filteredArticles;
    final double totalStockValue = widget.articles.fold<double>(
      0,
      (double sum, Article a) => sum + a.valeurVente,
    );
    final int lowStockCount =
        widget.articles.where((Article a) => a.isLowStock).length;

    return Scaffold(
      backgroundColor: BoutikColors.background,
      floatingActionButton: _isGerant
          ? FloatingActionButton(
              onPressed: () => _openArticleModal(),
              backgroundColor: BoutikColors.action,
              foregroundColor: Colors.white,
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              tooltip: 'Ajouter un article',
              child: const Icon(Icons.add_rounded, size: 28),
            )
          : null,
      body: Column(
        children: <Widget>[
          // En-tête bleu ardoise Inventaire & Stock + badge rôle
          Container(
            width: double.infinity,
            color: BoutikColors.primary,
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.of(context).padding.top + 16,
              20,
              20,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Inventaire & Stock',
                    style: textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _isGerant
                        ? BoutikColors.action.withValues(alpha: 0.25)
                        : Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _isGerant
                          ? BoutikColors.action.withValues(alpha: 0.6)
                          : Colors.white.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Text(
                    _isGerant ? 'Gérant' : 'Caissier',
                    style: textTheme.labelSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: RefreshIndicator(
              color: BoutikColors.action,
              onRefresh: widget.onRefresh,
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  _isGerant ? 96 : 24,
                ),
                children: <Widget>[
                  // Carte résumé dynamique
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: BoutikColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: BoutikColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Valeur totale du stock (prix de vente)',
                          style: textTheme.bodySmall?.copyWith(
                            color: BoutikColors.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          formatFcfa(totalStockValue),
                          style: textTheme.headlineSmall?.copyWith(
                            color: BoutikColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Divider(
                          height: 1,
                          color: BoutikColors.border,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _SummaryStat(
                                label: 'Références',
                                value: '${widget.articles.length}',
                                valueColor: BoutikColors.primary,
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 28,
                              color: BoutikColors.border,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _SummaryStat(
                                label: 'Alertes stock faible',
                                value: '$lowStockCount',
                                valueColor: lowStockCount > 0
                                    ? BoutikColors.alert
                                    : BoutikColors.action,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Barre de recherche
                  TextField(
                    controller: _searchController,
                    onChanged: (String value) {
                      setState(() => _query = value);
                    },
                    decoration: InputDecoration(
                      hintText: 'Rechercher un article, catégorie ou code...',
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
                  const SizedBox(height: 12),

                  // Filtres rapides Tous / Stock faible
                  Row(
                    children: <Widget>[
                      _FilterButton(
                        label: 'Tous (${widget.articles.length})',
                        active: !widget.initialLowStockOnly,
                        activeColor: BoutikColors.primary,
                        onTap: () => widget.onLowStockFilterChanged(false),
                      ),
                      const SizedBox(width: 8),
                      _FilterButton(
                        label: 'Stock faible ($lowStockCount)',
                        active: widget.initialLowStockOnly,
                        activeColor: BoutikColors.alert,
                        onTap: () => widget.onLowStockFilterChanged(true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  if (!_isGerant) ...<Widget>[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: BoutikColors.infoBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: BoutikColors.infoBorder),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.lock_outline_rounded,
                            color: BoutikColors.infoText,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Lecture seule : seul le Gérant peut ajouter ou modifier des articles.',
                              style: textTheme.bodySmall?.copyWith(
                                color: BoutikColors.infoText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  if (widget.errorMessage != null) ...<Widget>[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFECACA)),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.error_outline_rounded,
                            color: BoutikColors.alert,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              widget.errorMessage!,
                              style: textTheme.bodySmall?.copyWith(
                                color: BoutikColors.alert,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  if (widget.isLoading && widget.articles.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: BoutikColors.action,
                        ),
                      ),
                    )
                  else if (filtered.isEmpty)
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
                            Icons.inventory_2_outlined,
                            color: BoutikColors.textMuted,
                            size: 36,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            widget.articles.isEmpty
                                ? 'Aucun article enregistré'
                                : 'Aucun résultat trouvé',
                            style: textTheme.titleSmall?.copyWith(
                              color: BoutikColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.articles.isEmpty && _isGerant
                                ? 'Appuyez sur le bouton + pour ajouter votre premier article.'
                                : 'Modifiez votre recherche ou le filtre sélectionné.',
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall?.copyWith(
                              color: BoutikColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...filtered.map(
                      (Article article) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ArticleCard(
                          article: article,
                          canEdit: _isGerant,
                          onTap: _isGerant
                              ? () => _openArticleModal(article: article)
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(
            color: BoutikColors.textMuted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: textTheme.titleMedium?.copyWith(
            color: valueColor,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({
    required this.label,
    required this.active,
    required this.activeColor,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? activeColor : BoutikColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? activeColor : BoutikColors.border,
            ),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: active ? Colors.white : BoutikColors.primary,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
      ),
    );
  }
}

class _ArticleCard extends StatelessWidget {
  const _ArticleCard({
    required this.article,
    required this.canEdit,
    this.onTap,
  });

  final Article article;
  final bool canEdit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool low = article.isLowStock;

    return Material(
      color: BoutikColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: low ? const Color(0xFFFECACA) : BoutikColors.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          article.nom,
                          style: textTheme.titleSmall?.copyWith(
                            color: BoutikColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          article.codeBarres != null &&
                                  article.codeBarres!.isNotEmpty
                              ? '${article.categorie} · ${article.codeBarres}'
                              : article.categorie,
                          style: textTheme.bodySmall?.copyWith(
                            color: BoutikColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: low
                          ? const Color(0xFFFEF2F2)
                          : const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: low
                            ? const Color(0xFFFECACA)
                            : const Color(0xFFA7F3D0),
                      ),
                    ),
                    child: Text(
                      '${article.quantite} en stock',
                      style: textTheme.labelSmall?.copyWith(
                        color: low ? BoutikColors.alert : BoutikColors.action,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Prix d\'achat',
                          style: textTheme.labelSmall?.copyWith(
                            color: BoutikColors.textMuted,
                          ),
                        ),
                        Text(
                          formatFcfa(article.prixAchat),
                          style: textTheme.bodySmall?.copyWith(
                            color: BoutikColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Prix de vente',
                          style: textTheme.labelSmall?.copyWith(
                            color: BoutikColors.textMuted,
                          ),
                        ),
                        Text(
                          formatFcfa(article.prixVente),
                          style: textTheme.bodySmall?.copyWith(
                            color: BoutikColors.action,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (canEdit)
                    const Icon(
                      Icons.edit_outlined,
                      size: 18,
                      color: BoutikColors.textMuted,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArticleFormSheet extends StatefulWidget {
  const _ArticleFormSheet({
    required this.boutiqueId,
    required this.stockService,
    this.existing,
    required this.onSaved,
    required this.onDeleted,
  });

  final String boutiqueId;
  final StockService stockService;
  final Article? existing;
  final void Function(Article saved, {required bool isNew}) onSaved;
  final ValueChanged<String> onDeleted;

  @override
  State<_ArticleFormSheet> createState() => _ArticleFormSheetState();
}

class _ArticleFormSheetState extends State<_ArticleFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nomCtrl;
  late final TextEditingController _catCtrl;
  late final TextEditingController _barcodeCtrl;
  late final TextEditingController _achatCtrl;
  late final TextEditingController _venteCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _seuilCtrl;

  bool _isSaving = false;
  String? _error;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final Article? e = widget.existing;
    _nomCtrl = TextEditingController(text: e?.nom ?? '');
    _catCtrl = TextEditingController(text: e?.categorie ?? 'Alimentation');
    _barcodeCtrl = TextEditingController(text: e?.codeBarres ?? '');
    _achatCtrl = TextEditingController(
      text: e != null ? e.prixAchat.toStringAsFixed(0) : '',
    );
    _venteCtrl = TextEditingController(
      text: e != null ? e.prixVente.toStringAsFixed(0) : '',
    );
    _qtyCtrl = TextEditingController(
      text: e != null ? e.quantite.toString() : '0',
    );
    _seuilCtrl = TextEditingController(
      text: e != null ? e.seuilAlerte.toString() : '5',
    );
  }

  @override
  void dispose() {
    _nomCtrl.dispose();
    _catCtrl.dispose();
    _barcodeCtrl.dispose();
    _achatCtrl.dispose();
    _venteCtrl.dispose();
    _qtyCtrl.dispose();
    _seuilCtrl.dispose();
    super.dispose();
  }

  void _quickRestock(int delta) {
    final int current = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
    final int updated = (current + delta) < 0 ? 0 : (current + delta);
    setState(() => _qtyCtrl.text = updated.toString());
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    final Article draft = Article(
      id: widget.existing?.id ?? '',
      boutiqueId: widget.boutiqueId,
      nom: _nomCtrl.text.trim(),
      categorie: _catCtrl.text.trim().isEmpty
          ? 'Général'
          : _catCtrl.text.trim(),
      codeBarres:
          _barcodeCtrl.text.trim().isEmpty ? null : _barcodeCtrl.text.trim(),
      prixAchat: double.tryParse(_achatCtrl.text.replaceAll(',', '.')) ?? 0,
      prixVente: double.tryParse(_venteCtrl.text.replaceAll(',', '.')) ?? 0,
      quantite: int.tryParse(_qtyCtrl.text.trim()) ?? 0,
      seuilAlerte: int.tryParse(_seuilCtrl.text.trim()) ?? 5,
    );

    try {
      final Article saved = _isEdit
          ? await widget.stockService.updateArticle(draft)
          : await widget.stockService.addArticle(draft);
      widget.onSaved(saved, isNew: !_isEdit);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on StockExceptionMessage catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _confirmDelete() async {
    final Article? target = widget.existing;
    if (target == null) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Supprimer cet article ?'),
        content: Text(
          '« ${target.nom} » sera définitivement retiré de votre inventaire.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: BoutikColors.alert),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      await widget.stockService.deleteArticle(target.id);
      widget.onDeleted(target.id);
      if (!mounted) return;
      Navigator.of(context).pop(false);
    } on StockExceptionMessage catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: BoutikColors.border,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _isEdit ? 'Modifier / Réapprovisionner' : 'Nouvel article',
                  style: textTheme.titleMedium?.copyWith(
                    color: BoutikColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (_isEdit)
                IconButton(
                  tooltip: 'Supprimer',
                  onPressed: _isSaving ? null : _confirmDelete,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: BoutikColors.alert,
                  ),
                ),
              IconButton(
                tooltip: 'Fermer',
                onPressed: () => Navigator.of(context).pop(false),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const Divider(color: BoutikColors.border),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 14),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    TextFormField(
                      controller: _nomCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Nom de l\'article *',
                        hintText: 'Ex : Sac de riz 25kg',
                      ),
                      validator: (String? v) =>
                          (v == null || v.trim().isEmpty)
                              ? 'Champ requis'
                              : null,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextFormField(
                            controller: _catCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Catégorie',
                              hintText: 'Alimentation',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _barcodeCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Code-barres',
                              hintText: 'Optionnel',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextFormField(
                            controller: _achatCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: <TextInputFormatter>[
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Prix d\'achat (FCFA) *',
                            ),
                            validator: (String? v) =>
                                (v == null || v.trim().isEmpty)
                                    ? 'Requis'
                                    : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _venteCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: <TextInputFormatter>[
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Prix de vente (FCFA) *',
                            ),
                            validator: (String? v) =>
                                (v == null || v.trim().isEmpty)
                                    ? 'Requis'
                                    : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextFormField(
                            controller: _qtyCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: <TextInputFormatter>[
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Quantité *',
                            ),
                            validator: (String? v) =>
                                (v == null || v.trim().isEmpty)
                                    ? 'Requis'
                                    : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _seuilCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: <TextInputFormatter>[
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Seuil d\'alerte *',
                            ),
                            validator: (String? v) =>
                                (v == null || v.trim().isEmpty)
                                    ? 'Requis'
                                    : null,
                          ),
                        ),
                      ],
                    ),
                    if (_isEdit) ...<Widget>[
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Text(
                            'Réapprovisionner :',
                            style: textTheme.bodySmall?.copyWith(
                              color: BoutikColors.textMuted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(width: 8),
                          for (final int step in <int>[5, 10, 25]) ...<Widget>[
                            ActionChip(
                              label: Text('+$step'),
                              onPressed: () => _quickRestock(step),
                              side:
                                  const BorderSide(color: BoutikColors.border),
                              backgroundColor: BoutikColors.background,
                              labelStyle: textTheme.labelSmall?.copyWith(
                                color: BoutikColors.action,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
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
                      onPressed: _isSaving ? null : _save,
                      child: _isSaving
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _isEdit
                                  ? 'Enregistrer les modifications'
                                  : 'Ajouter au stock',
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
