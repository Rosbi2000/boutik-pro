// ============================================================
// FICHIER : lib/screens/dettes/dettes_screen.dart
// ============================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../main.dart';
import '../../models/article.dart';
import '../../services/auth_service.dart';
import '../../services/dette_service.dart';

class DettesScreen extends StatefulWidget {
  const DettesScreen({
    super.key,
    required this.profile,
    required this.dettes,
    required this.isLoading,
    required this.errorMessage,
    required this.detteService,
    required this.onRefresh,
    required this.onDettesChanged,
  });

  final UserProfile profile;
  final List<Dette> dettes;
  final bool isLoading;
  final String? errorMessage;
  final DetteService detteService;
  final Future<void> Function() onRefresh;
  final void Function(List<Dette> updated) onDettesChanged;

  @override
  State<DettesScreen> createState() => _DettesScreenState();
}

class _DettesScreenState extends State<DettesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Dette> get _activeDettes =>
      widget.dettes.where((Dette d) => d.montantRestant > 0).toList();

  List<Dette> get _filteredDettes {
    final String q = _query.trim().toLowerCase();
    final String qDigits = DetteService.cleanPhone(_query);
    return _activeDettes.where((Dette d) {
      if (q.isEmpty) return true;
      final bool matchName = d.clientNom.toLowerCase().contains(q);
      final bool matchPhone = d.clientTelephone.toLowerCase().contains(q) ||
          (qDigits.isNotEmpty &&
              DetteService.cleanPhone(d.clientTelephone).contains(qDigits));
      return matchName || matchPhone;
    }).toList();
  }

  double get _totalARecouvrer => _activeDettes.fold<double>(
        0,
        (double sum, Dette d) => sum + d.montantRestant,
      );

  int get _clientsConcernes {
    final Set<String> keys = <String>{};
    for (final Dette d in _activeDettes) {
      final String tel = DetteService.cleanPhone(d.clientTelephone);
      keys.add(tel.isNotEmpty ? tel : d.clientNom.trim().toLowerCase());
    }
    return keys.length;
  }

  String _formatDate(DateTime dt) {
    final String day = dt.day.toString().padLeft(2, '0');
    final String month = dt.month.toString().padLeft(2, '0');
    return '$day/$month/${dt.year}';
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? BoutikColors.alert : BoutikColors.action,
        ),
      );
  }

  Future<void> _openAddCreditSheet() async {
    final Dette? created = await showModalBottomSheet<Dette>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        return _AddCreditSheet(
          boutiqueId: widget.profile.boutiqueId,
          detteService: widget.detteService,
        );
      },
    );

    if (created == null || !mounted) return;
    widget.onDettesChanged(<Dette>[created, ...widget.dettes]);
    _showMessage(
      'Crédit ajouté pour ${created.clientNom} (${formatFcfa(created.montantRestant)}).',
    );
  }

  Future<void> _openRepaymentDialog(Dette dette) async {
    final Dette? updated = await showDialog<Dette>(
      context: context,
      builder: (BuildContext ctx) {
        return _RepaymentDialog(
          dette: dette,
          detteService: widget.detteService,
        );
      },
    );

    if (updated == null || !mounted) return;

    final List<Dette> next = updated.montantRestant <= 0
        ? widget.dettes.where((Dette d) => d.id != updated.id).toList()
        : widget.dettes
            .map((Dette d) => d.id == updated.id ? updated : d)
            .toList();

    widget.onDettesChanged(next);

    if (updated.montantRestant <= 0) {
      _showMessage('Dette de ${updated.clientNom} entièrement soldée !');
    } else {
      _showMessage(
        'Paiement enregistré. Reste dû : ${formatFcfa(updated.montantRestant)}.',
      );
    }
  }

  Future<void> _shareWhatsAppReminder(Dette dette) async {
    final String shop = widget.profile.nomBoutique;
    final String reste = formatFcfa(dette.montantRestant);
    final String dateStr = _formatDate(dette.createdAt);
    final String message =
        'Bonjour ${dette.clientNom},\n\n'
        'Sauf erreur de notre part, vous avez un solde restant de $reste '
        'enregistré le $dateStr à la boutique $shop.\n\n'
        'Merci de bien vouloir passer régulariser votre compte dès que possible. '
        'Excellente journée à vous !\n'
        '— $shop';

    await Share.share(
      message,
      subject: 'Rappel de paiement - $shop',
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<Dette> filtered = _filteredDettes;
    final double totalDue = _totalARecouvrer;
    final int clientCount = _clientsConcernes;

    return Scaffold(
      backgroundColor: BoutikColors.background,
      body: Column(
        children: <Widget>[
          // En-tête bleu ardoise 'Carnet de Dettes' + bouton vert '+ Nouveau crédit'
          Container(
            width: double.infinity,
            color: BoutikColors.primary,
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.of(context).padding.top + 14,
              16,
              18,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Carnet de Dettes',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton.icon(
                  onPressed: _openAddCreditSheet,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: BoutikColors.action,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Nouveau crédit'),
                ),
              ],
            ),
          ),

          Expanded(
            child: RefreshIndicator(
              color: BoutikColors.action,
              onRefresh: widget.onRefresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: <Widget>[
                  // Carte résumé bordure rouge clair : Total à recouvrer
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFFECACA),
                        width: 1.2,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: BoutikColors.alert.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.account_balance_wallet_outlined,
                            color: BoutikColors.alert,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Total à recouvrer : ${formatFcfa(totalDue)}',
                                style: textTheme.titleMedium?.copyWith(
                                  color: BoutikColors.alert,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                clientCount == 0
                                    ? 'Aucun client avec un solde en attente'
                                    : '$clientCount client${clientCount > 1 ? 's' : ''} concerné${clientCount > 1 ? 's' : ''} • ${_activeDettes.length} dossier${_activeDettes.length > 1 ? 's' : ''}',
                                style: textTheme.bodySmall?.copyWith(
                                  color: const Color(0xFF991B1B),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Barre de recherche par nom ou téléphone
                  TextField(
                    controller: _searchController,
                    onChanged: (String value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: 'Rechercher par nom ou téléphone +226...',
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
                  const SizedBox(height: 14),

                  if (widget.errorMessage != null) ...<Widget>[
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 12),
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
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (widget.isLoading && widget.dettes.isEmpty)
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
                        vertical: 34,
                      ),
                      decoration: BoxDecoration(
                        color: BoutikColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: BoutikColors.border),
                      ),
                      child: Column(
                        children: <Widget>[
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: BoutikColors.action.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.menu_book_rounded,
                              color: BoutikColors.action,
                              size: 26,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _query.isNotEmpty
                                ? 'Aucun client trouvé'
                                : 'Aucune dette active',
                            style: textTheme.titleSmall?.copyWith(
                              color: BoutikColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _query.isNotEmpty
                                ? 'Essayez un autre nom ou numéro de téléphone.'
                                : 'Ajoutez un crédit manuellement ou choisissez « À crédit » lors d\'une vente en caisse.',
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
                      children: filtered.map((Dette dette) {
                        final bool hasPartial =
                            dette.montantRestant < dette.montantInitial;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Container(
                            padding: const EdgeInsets.all(15),
                            decoration: BoxDecoration(
                              color: BoutikColors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: BoutikColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            dette.clientNom,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style:
                                                textTheme.titleSmall?.copyWith(
                                              color: BoutikColors.primary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Row(
                                            children: <Widget>[
                                              const Icon(
                                                Icons.phone_outlined,
                                                size: 13,
                                                color: BoutikColors.textMuted,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                DetteService.formatPhoneBf(
                                                  dette.clientTelephone,
                                                ),
                                                style: textTheme.bodySmall
                                                    ?.copyWith(
                                                  color: BoutikColors.textMuted,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Depuis le ${_formatDate(dette.createdAt)}',
                                            style:
                                                textTheme.labelSmall?.copyWith(
                                              color: BoutikColors.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: <Widget>[
                                        Text(
                                          formatFcfa(dette.montantRestant),
                                          style:
                                              textTheme.titleMedium?.copyWith(
                                            color: BoutikColors.alert,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        if (hasPartial)
                                          Text(
                                            'sur ${formatFcfa(dette.montantInitial)}',
                                            style:
                                                textTheme.labelSmall?.copyWith(
                                              color: BoutikColors.textMuted,
                                            ),
                                          )
                                        else
                                          Text(
                                            'Reste dû',
                                            style:
                                                textTheme.labelSmall?.copyWith(
                                              color: BoutikColors.textMuted,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                                if (dette.note != null &&
                                    dette.note!.trim().isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 10),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: BoutikColors.background,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: BoutikColors.border,
                                      ),
                                    ),
                                    child: Text(
                                      dette.note!.trim(),
                                      style: textTheme.bodySmall?.copyWith(
                                        color: BoutikColors.textMuted,
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 13),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        onPressed: () =>
                                            _openRepaymentDialog(dette),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: BoutikColors.action,
                                          foregroundColor: Colors.white,
                                          minimumSize: const Size(0, 44),
                                          elevation: 0,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          textStyle:
                                              textTheme.labelLarge?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.payments_outlined,
                                          size: 18,
                                        ),
                                        label: const Text('Encaisser'),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () =>
                                            _shareWhatsAppReminder(dette),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: BoutikColors.primary,
                                          minimumSize: const Size(0, 44),
                                          side: const BorderSide(
                                            color: BoutikColors.border,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          textStyle:
                                              textTheme.labelLarge?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.share_outlined,
                                          size: 17,
                                          color: BoutikColors.action,
                                        ),
                                        label: const Text(
                                          'Relancer WhatsApp',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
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
      ),
    );
  }
}

class _AddCreditSheet extends StatefulWidget {
  const _AddCreditSheet({
    required this.boutiqueId,
    required this.detteService,
  });

  final String boutiqueId;
  final DetteService detteService;

  @override
  State<_AddCreditSheet> createState() => _AddCreditSheetState();
}

class _AddCreditSheetState extends State<_AddCreditSheet> {
  final TextEditingController _nomController = TextEditingController();
  final TextEditingController _telController = TextEditingController();
  final TextEditingController _montantController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  bool _isSaving = false;
  String? _error;

  @override
  void dispose() {
    _nomController.dispose();
    _telController.dispose();
    _montantController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final double montant = double.tryParse(
          _montantController.text.replaceAll(' ', '').replaceAll(',', '.'),
        ) ??
        0;

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      final Dette created = await widget.detteService.ajouterDette(
        boutiqueId: widget.boutiqueId,
        clientNom: _nomController.text,
        clientTelephone: _telController.text,
        montant: montant,
        note: _noteController.text,
      );

      if (!mounted) return;
      Navigator.of(context).pop(created);
    } on DetteExceptionMessage catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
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
                    'Nouveau crédit client',
                    style: textTheme.titleMedium?.copyWith(
                      color: BoutikColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _isSaving ? null : () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const Divider(color: BoutikColors.border),
            const SizedBox(height: 14),
            Text(
              'Nom complet du client',
              style: textTheme.labelLarge?.copyWith(
                color: BoutikColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _nomController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Ex : Issa Compaoré',
                prefixIcon: Icon(
                  Icons.person_outline_rounded,
                  color: BoutikColors.action,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Téléphone (+226)',
              style: textTheme.labelLarge?.copyWith(
                color: BoutikColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _telController,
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
            const SizedBox(height: 12),
            Text(
              'Montant du crédit (FCFA)',
              style: textTheme.labelLarge?.copyWith(
                color: BoutikColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _montantController,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              decoration: const InputDecoration(
                hintText: 'Ex : 25000',
                prefixIcon: Icon(
                  Icons.payments_outlined,
                  color: BoutikColors.alert,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Note / Motif (optionnel)',
              style: textTheme.labelLarge?.copyWith(
                color: BoutikColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _noteController,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Ex : 2 sacs de riz pris le matin',
              ),
            ),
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
              onPressed: _isSaving ? null : _submit,
              child: _isSaving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Enregistrer le crédit'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RepaymentDialog extends StatefulWidget {
  const _RepaymentDialog({
    required this.dette,
    required this.detteService,
  });

  final Dette dette;
  final DetteService detteService;

  @override
  State<_RepaymentDialog> createState() => _RepaymentDialogState();
}

class _RepaymentDialogState extends State<_RepaymentDialog> {
  late final TextEditingController _amountController;
  bool _isSubmitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: widget.dette.montantRestant.round().toString(),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final double montant = double.tryParse(
          _amountController.text.replaceAll(' ', '').replaceAll(',', '.'),
        ) ??
        0;

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      final Dette updated = await widget.detteService.encaisserRemboursement(
        widget.dette.id,
        montant,
        widget.dette.montantRestant,
      );

      if (!mounted) return;
      Navigator.of(context).pop(updated);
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

    return AlertDialog(
      backgroundColor: BoutikColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        'Encaisser un remboursement',
        style: textTheme.titleMedium?.copyWith(
          color: BoutikColors.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            widget.dette.clientNom,
            style: textTheme.titleSmall?.copyWith(
              color: BoutikColors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Reste à payer : ${formatFcfa(widget.dette.montantRestant)}',
            style: textTheme.bodySmall?.copyWith(
              color: BoutikColors.alert,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            autofocus: true,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            decoration: const InputDecoration(
              labelText: 'Montant remboursé (FCFA)',
              prefixIcon: Icon(
                Icons.payments_outlined,
                color: BoutikColors.action,
                size: 20,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              ActionChip(
                label: const Text('Tout solder'),
                backgroundColor: BoutikColors.action.withValues(alpha: 0.1),
                side: BorderSide(
                  color: BoutikColors.action.withValues(alpha: 0.35),
                ),
                labelStyle: const TextStyle(
                  color: BoutikColors.action,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
                onPressed: () {
                  _amountController.text =
                      widget.dette.montantRestant.round().toString();
                },
              ),
              if (widget.dette.montantRestant >= 2000)
                ActionChip(
                  label: const Text('Moitié'),
                  backgroundColor: BoutikColors.background,
                  side: const BorderSide(color: BoutikColors.border),
                  labelStyle: const TextStyle(
                    color: BoutikColors.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                  onPressed: () {
                    _amountController.text =
                        (widget.dette.montantRestant / 2).round().toString();
                  },
                ),
            ],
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
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
          child: const Text(
            'Annuler',
            style: TextStyle(color: BoutikColors.textMuted),
          ),
        ),
        ElevatedButton(
          onPressed: _isSubmitting ? null : _confirm,
          style: ElevatedButton.styleFrom(
            backgroundColor: BoutikColors.action,
            foregroundColor: Colors.white,
            minimumSize: const Size(120, 44),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Valider'),
        ),
      ],
    );
  }
}
