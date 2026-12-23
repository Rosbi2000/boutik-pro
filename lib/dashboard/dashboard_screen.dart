// ============================================================
// FICHIER : lib/screens/dashboard/dashboard_screen.dart
// ============================================================

import 'package:boutik_pro/screens/caisse/receipt_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../main.dart';
import '../../models/article.dart';
import '../../services/auth_service.dart';
import '../../services/vente_service.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.profile,
    required this.lowStockCount,
    required this.isLoadingAlerts,
    required this.ventesDuJour,
    required this.onRefresh,
    required this.onSignOut,
    required this.onNewSale,
    required this.onOpenStock,
    required this.onOpenDebts,
    this.authService,
  });

  final UserProfile profile;
  final int lowStockCount;
  final bool isLoadingAlerts;
  final List<Vente> ventesDuJour;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onSignOut;
  final VoidCallback onNewSale;
  final void Function({bool onlyLowStock}) onOpenStock;
  final VoidCallback onOpenDebts;
  final AuthService? authService;

  bool _isCreditSale(Vente vente) {
    final String normalized = vente.modePaiement.trim().toLowerCase();
    return normalized == 'à crédit' ||
        normalized == 'a credit' ||
        normalized.contains('crédit') ||
        normalized.contains('credit');
  }

  Future<void> _openTeamModal(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        return _TeamModalSheet(
          profile: profile,
          authService: authService ?? AuthService(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isGerant = profile.role == 'gerant';
    final bool hasAlert = lowStockCount > 0;

    final double totalVentes = ventesDuJour.fold<double>(
      0,
      (double sum, Vente v) => sum + v.montantTotal,
    );
    final double totalBenefice = ventesDuJour.fold<double>(
      0,
      (double sum, Vente v) => sum + v.beneficeTotal,
    );
    final List<Vente> dernieresVentes = ventesDuJour.take(4).toList();

    return Column(
      children: <Widget>[
        // En-tête bleu ardoise #0F172A
        Container(
          width: double.infinity,
          color: BoutikColors.primary,
          padding: EdgeInsets.fromLTRB(
            20,
            MediaQuery.of(context).padding.top + 14,
            12,
            20,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      profile.nomBoutique,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: BoutikColors.action.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: BoutikColors.action.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(
                            Icons.offline_pin_rounded,
                            color: Color(0xFF6EE7B7),
                            size: 14,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Mode Hors-ligne prêt',
                            style: textTheme.labelSmall?.copyWith(
                              color: const Color(0xFFD1FAE5),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (isGerant)
                IconButton(
                  tooltip: 'Gérer l\'équipe (Caissiers)',
                  onPressed: () => _openTeamModal(context),
                  icon: const Icon(
                    Icons.group_add_outlined,
                    color: Colors.white,
                  ),
                ),
              IconButton(
                tooltip: 'Se déconnecter',
                onPressed: onSignOut,
                icon: const Icon(
                  Icons.logout_rounded,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),

        // Corps scrollable
        Expanded(
          child: RefreshIndicator(
            color: BoutikColors.action,
            onRefresh: onRefresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: <Widget>[
                // Deux cartes KPI côte à côte
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _KpiCard(
                        label: 'Ventes du jour',
                        value: formatFcfa(totalVentes),
                        valueColor: BoutikColors.action,
                        icon: Icons.trending_up_rounded,
                        iconBg: BoutikColors.action.withValues(alpha: 0.1),
                        iconColor: BoutikColors.action,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: isGerant
                          ? _KpiCard(
                              label: 'Bénéfice net',
                              value: formatFcfa(totalBenefice),
                              valueColor: BoutikColors.primary,
                              icon: Icons.account_balance_wallet_outlined,
                              iconBg:
                                  BoutikColors.primary.withValues(alpha: 0.08),
                              iconColor: BoutikColors.primary,
                            )
                          : _KpiCard(
                              label: 'Profil',
                              value: 'Caissier',
                              valueColor: BoutikColors.primary,
                              icon: Icons.badge_outlined,
                              iconBg:
                                  BoutikColors.primary.withValues(alpha: 0.08),
                              iconColor: BoutikColors.primary,
                            ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Carte d'alerte dynamique stock faible
                Material(
                  color: hasAlert
                      ? const Color(0xFFFEF2F2)
                      : BoutikColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => onOpenStock(onlyLowStock: hasAlert),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: hasAlert
                              ? const Color(0xFFFECACA)
                              : BoutikColors.border,
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: hasAlert
                                  ? BoutikColors.alert.withValues(alpha: 0.12)
                                  : BoutikColors.action.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              hasAlert
                                  ? Icons.warning_amber_rounded
                                  : Icons.check_circle_outline_rounded,
                              color: hasAlert
                                  ? BoutikColors.alert
                                  : BoutikColors.action,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  isLoadingAlerts
                                      ? 'Vérification du stock...'
                                      : hasAlert
                                          ? 'Alerte stock faible'
                                          : 'Stock sous contrôle',
                                  style: textTheme.titleSmall?.copyWith(
                                    color: hasAlert
                                        ? BoutikColors.alert
                                        : BoutikColors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isLoadingAlerts
                                      ? 'Analyse des seuils en cours'
                                      : hasAlert
                                          ? '$lowStockCount article${lowStockCount > 1 ? 's' : ''} en stock faible (≤ seuil d\'alerte)'
                                          : 'Aucun article en rupture ou sous le seuil',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: hasAlert
                                        ? BoutikColors.alert
                                        : BoutikColors.textMuted,
                                    fontWeight: hasAlert
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: hasAlert
                                ? BoutikColors.alert
                                : BoutikColors.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Actions rapides
                Text(
                  'Actions rapides',
                  style: textTheme.titleMedium?.copyWith(
                    color: BoutikColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),

                _QuickActionButton(
                  label: 'Nouvelle vente',
                  subtitle: 'Ouvrir la caisse et enregistrer un ticket',
                  icon: Icons.add_shopping_cart_rounded,
                  backgroundColor: BoutikColors.action,
                  foregroundColor: Colors.white,
                  borderColor: BoutikColors.action,
                  onTap: onNewSale,
                ),
                const SizedBox(height: 10),
                _QuickActionButton(
                  label: 'Gérer le stock',
                  subtitle: 'Inventaire, alertes et réapprovisionnement',
                  icon: Icons.inventory_2_outlined,
                  backgroundColor: BoutikColors.surface,
                  foregroundColor: BoutikColors.primary,
                  borderColor: BoutikColors.border,
                  iconBg: BoutikColors.primary.withValues(alpha: 0.08),
                  iconColor: BoutikColors.primary,
                  onTap: () => onOpenStock(onlyLowStock: false),
                ),
                const SizedBox(height: 10),
                _QuickActionButton(
                  label: 'Carnet de dettes',
                  subtitle: 'Suivre les crédits et paiements clients',
                  icon: Icons.menu_book_outlined,
                  backgroundColor: BoutikColors.surface,
                  foregroundColor: BoutikColors.primary,
                  borderColor: BoutikColors.border,
                  iconBg: BoutikColors.action.withValues(alpha: 0.1),
                  iconColor: BoutikColors.action,
                  onTap: onOpenDebts,
                ),
                const SizedBox(height: 22),

                // Section Dernières ventes
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'Dernières ventes',
                      style: textTheme.titleMedium?.copyWith(
                        color: BoutikColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      ventesDuJour.isEmpty
                          ? 'Aujourd\'hui'
                          : '${ventesDuJour.length} ticket${ventesDuJour.length > 1 ? 's' : ''}',
                      style: textTheme.bodySmall?.copyWith(
                        color: BoutikColors.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                if (dernieresVentes.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 28,
                    ),
                    decoration: BoxDecoration(
                      color: BoutikColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: BoutikColors.border),
                    ),
                    child: Column(
                      children: <Widget>[
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: BoutikColors.background,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: BoutikColors.border),
                          ),
                          child: const Icon(
                            Icons.receipt_long_outlined,
                            color: BoutikColors.textMuted,
                            size: 24,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Aucune vente enregistrée',
                          style: textTheme.titleSmall?.copyWith(
                            color: BoutikColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Vos ventes du jour apparaîtront ici dès le premier encaissement.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall?.copyWith(
                            color: BoutikColors.textMuted,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Column(
                    children: dernieresVentes.map((Vente vente) {
                      final bool isCredit = _isCreditSale(vente);
                      final String clientLabel = (vente.clientNom != null &&
                              vente.clientNom!.trim().isNotEmpty)
                          ? vente.clientNom!.trim()
                          : 'Client comptant';
                      final String heure =
                          '${vente.createdAt.hour.toString().padLeft(2, '0')}:'
                          '${vente.createdAt.minute.toString().padLeft(2, '0')}';

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: BoutikColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ReceiptScreen(
                                    vente: vente,
                                    nomBoutique: profile.nomBoutique,
                                  ),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 13,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isCredit
                                      ? const Color(0xFFFECACA)
                                      : BoutikColors.border,
                                ),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: isCredit
                                          ? BoutikColors.alert
                                              .withValues(alpha: 0.1)
                                          : BoutikColors.action
                                              .withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: Icon(
                                      isCredit
                                          ? Icons.schedule_rounded
                                          : Icons.receipt_long_rounded,
                                      size: 20,
                                      color: isCredit
                                          ? BoutikColors.alert
                                          : BoutikColors.action,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          'Ticket #${vente.numeroTicket}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.titleSmall?.copyWith(
                                            color: BoutikColors.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${vente.modePaiement} • $clientLabel • $heure',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.bodySmall?.copyWith(
                                            color: isCredit
                                                ? BoutikColors.alert
                                                : BoutikColors.textMuted,
                                            fontWeight: isCredit
                                                ? FontWeight.w600
                                                : FontWeight.w400,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    formatFcfa(vente.montantTotal),
                                    style: textTheme.titleSmall?.copyWith(
                                      color: isCredit
                                          ? BoutikColors.alert
                                          : BoutikColors.action,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.valueColor,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
  });

  final String label;
  final String value;
  final Color valueColor;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BoutikColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BoutikColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(height: 12),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: BoutikColors.textMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleMedium?.copyWith(
              color: valueColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  const _QuickActionButton({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.borderColor,
    required this.onTap,
    this.iconBg,
    this.iconColor,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color borderColor;
  final Color? iconBg;
  final Color? iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isSolid = backgroundColor == BoutikColors.action;

    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBg ?? Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: iconColor ?? foregroundColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      label,
                      style: textTheme.titleSmall?.copyWith(
                        color: foregroundColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: isSolid
                            ? Colors.white.withValues(alpha: 0.85)
                            : BoutikColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_rounded,
                color: isSolid ? Colors.white : BoutikColors.textMuted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TeamModalSheet extends StatefulWidget {
  const _TeamModalSheet({
    required this.profile,
    required this.authService,
  });

  final UserProfile profile;
  final AuthService authService;

  @override
  State<_TeamModalSheet> createState() => _TeamModalSheetState();
}

class _TeamModalSheetState extends State<_TeamModalSheet> {
  final TextEditingController _nomController = TextEditingController();
  final TextEditingController _telController = TextEditingController();
  final TextEditingController _pinController = TextEditingController();

  List<UserProfile> _caissiers = <UserProfile>[];
  bool _isLoadingList = true;
  bool _isCreating = false;
  bool _obscurePin = true;
  String? _error;
  String? _success;

  @override
  void initState() {
    super.initState();
    _loadTeam();
  }

  @override
  void dispose() {
    _nomController.dispose();
    _telController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _loadTeam() async {
    try {
      final List<UserProfile> list =
          await widget.authService.getCaissiers(widget.profile.boutiqueId);
      if (!mounted) return;
      setState(() => _caissiers = list);
    } catch (_) {
      // Silencieux au chargement initial ; le formulaire reste disponible.
    } finally {
      if (mounted) {
        setState(() => _isLoadingList = false);
      }
    }
  }

  Future<void> _createCaissier() async {
    setState(() {
      _isCreating = true;
      _error = null;
      _success = null;
    });

    try {
      final UserProfile created = await widget.authService.createCaissier(
        boutiqueId: widget.profile.boutiqueId,
        nomComplet: _nomController.text,
        telephone: _telController.text,
        pin: _pinController.text,
        nomBoutique: widget.profile.nomBoutique,
      );

      if (!mounted) return;
      setState(() {
        _caissiers = <UserProfile>[created, ..._caissiers];
        _success =
            'Accès créé pour ${created.nomComplet} (+226 ${created.telephone}).';
        _nomController.clear();
        _telController.clear();
        _pinController.clear();
      });
    } on AuthExceptionMessage catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) {
        setState(() => _isCreating = false);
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
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: BoutikColors.action.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.group_add_outlined,
                    color: BoutikColors.action,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Équipe & Caissiers',
                        style: textTheme.titleMedium?.copyWith(
                          color: BoutikColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        widget.profile.nomBoutique,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: BoutikColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _isCreating ? null : () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const Divider(color: BoutikColors.border),
            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: BoutikColors.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: BoutikColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Créer un accès Caissier',
                    style: textTheme.titleSmall?.copyWith(
                      color: BoutikColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _nomController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nom complet',
                      hintText: 'Ex : Salif Kaboré',
                      prefixIcon: Icon(
                        Icons.person_outline_rounded,
                        color: BoutikColors.action,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _telController,
                    keyboardType: TextInputType.phone,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(8),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Téléphone (+226)',
                      hintText: '76123456',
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
                  const SizedBox(height: 10),
                  TextField(
                    controller: _pinController,
                    keyboardType: TextInputType.number,
                    obscureText: _obscurePin,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    decoration: InputDecoration(
                      labelText: 'Code PIN (6 chiffres)',
                      hintText: '••••••',
                      prefixIcon: const Icon(
                        Icons.pin_outlined,
                        color: BoutikColors.primary,
                        size: 20,
                      ),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _obscurePin = !_obscurePin),
                        icon: Icon(
                          _obscurePin
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 19,
                          color: BoutikColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: textTheme.bodySmall?.copyWith(
                        color: BoutikColors.alert,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (_success != null) ...<Widget>[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 16,
                            color: BoutikColors.action,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _success!,
                              style: textTheme.bodySmall?.copyWith(
                                color: BoutikColors.action,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _isCreating ? null : _createCaissier,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                    ),
                    child: _isCreating
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Créer le compte caissier'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),
            Text(
              'Caissiers de la boutique (${_caissiers.length})',
              style: textTheme.labelLarge?.copyWith(
                color: BoutikColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            if (_isLoadingList)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: CircularProgressIndicator(
                    color: BoutikColors.action,
                    strokeWidth: 2.4,
                  ),
                ),
              )
            else if (_caissiers.isEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: BoutikColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: BoutikColors.border),
                ),
                child: Text(
                  'Aucun caissier enregistré pour le moment.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(
                    color: BoutikColors.textMuted,
                  ),
                ),
              )
            else
              ..._caissiers.map((UserProfile c) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: BoutikColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: BoutikColors.border),
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: BoutikColors.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.badge_outlined,
                            size: 18,
                            color: BoutikColors.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                c.nomComplet,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: BoutikColors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '+226 ${c.telephone}',
                                style: textTheme.bodySmall?.copyWith(
                                  color: BoutikColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: BoutikColors.action.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Caissier',
                            style: textTheme.labelSmall?.copyWith(
                              color: BoutikColors.action,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}