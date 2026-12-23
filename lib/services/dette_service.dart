import 'package:supabase_flutter/supabase_flutter.dart';

class DetteExceptionMessage implements Exception {
  const DetteExceptionMessage(this.message);

  final String message;

  @override
  String toString() => message;
}

class Dette {
  const Dette({
    required this.id,
    required this.createdAt,
    required this.boutiqueId,
    required this.clientNom,
    required this.clientTelephone,
    required this.montantInitial,
    required this.montantRestant,
    this.note,
  });

  final String id;
  final DateTime createdAt;
  final String boutiqueId;
  final String clientNom;
  final String clientTelephone;
  final double montantInitial;
  final double montantRestant;
  final String? note;

  bool get isSoldee => montantRestant <= 0;

  double get montantPaye =>
      (montantInitial - montantRestant).clamp(0, montantInitial);

  Dette copyWith({
    double? montantRestant,
    String? note,
  }) {
    return Dette(
      id: id,
      createdAt: createdAt,
      boutiqueId: boutiqueId,
      clientNom: clientNom,
      clientTelephone: clientTelephone,
      montantInitial: montantInitial,
      montantRestant: montantRestant ?? this.montantRestant,
      note: note ?? this.note,
    );
  }

  factory Dette.fromMap(Map<String, dynamic> map) {
    final DateTime parsedDate = map['created_at'] != null
        ? (DateTime.tryParse(map['created_at'].toString())?.toLocal() ??
            DateTime.now())
        : DateTime.now();

    return Dette(
      id: map['id'].toString(),
      createdAt: parsedDate,
      boutiqueId: (map['boutique_id'] ?? '').toString(),
      clientNom: (map['client_nom'] as String?)?.trim().isNotEmpty == true
          ? (map['client_nom'] as String).trim()
          : 'Client',
      clientTelephone: (map['client_telephone'] as String?) ?? '',
      montantInitial: _toDouble(map['montant_initial']),
      montantRestant: _toDouble(map['montant_restant']),
      note: map['note'] as String?,
    );
  }

  static double _toDouble(dynamic value, {double fallback = 0}) {
    if (value == null) return fallback;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString().replaceAll(',', '.')) ?? fallback;
  }
}

class DetteService {
  DetteService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  static const String _table = 'dettes';

  static String cleanPhone(String raw) {
    String digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('226') && digits.length > 8) {
      digits = digits.substring(3);
    }
    return digits;
  }

  static String formatPhoneBf(String raw) {
    final String tel = cleanPhone(raw);
    if (tel.length == 8) {
      return '+226 ${tel.substring(0, 2)} ${tel.substring(2, 4)} '
          '${tel.substring(4, 6)} ${tel.substring(6, 8)}';
    }
    if (raw.trim().isEmpty) return '+226 —';
    return raw.trim().startsWith('+226') ? raw.trim() : '+226 ${raw.trim()}';
  }

  /// Récupère les dettes actives (montant_restant > 0) triées par date décroissante.
  Future<List<Dette>> getDettes(String boutiqueId) async {
    try {
      final List<dynamic> rows = await _supabase
          .from(_table)
          .select()
          .eq('boutique_id', boutiqueId)
          .gt('montant_restant', 0)
          .order('created_at', ascending: false);

      return rows
          .whereType<Map<String, dynamic>>()
          .map(Dette.fromMap)
          .toList();
    } on PostgrestException catch (e) {
      throw DetteExceptionMessage(
        'Impossible de charger le carnet de dettes : ${e.message}',
      );
    } catch (_) {
      throw const DetteExceptionMessage(
        'Erreur réseau lors du chargement des dettes.',
      );
    }
  }

  /// Crée une nouvelle dette client dans la table `dettes`.
  Future<Dette> ajouterDette({
    required String boutiqueId,
    required String clientNom,
    required String clientTelephone,
    required double montant,
    String? note,
  }) async {
    final String nomClean = clientNom.trim();
    final String telClean = cleanPhone(clientTelephone);
    final String? noteClean =
        (note != null && note.trim().isNotEmpty) ? note.trim() : null;

    if (nomClean.isEmpty) {
      throw const DetteExceptionMessage(
        'Veuillez saisir le nom du client.',
      );
    }
    if (telClean.length != 8) {
      throw const DetteExceptionMessage(
        'Veuillez saisir un numéro +226 valide à 8 chiffres (ex: 70123456).',
      );
    }
    if (montant <= 0) {
      throw const DetteExceptionMessage(
        'Le montant du crédit doit être supérieur à 0 FCFA.',
      );
    }

    try {
      final Map<String, dynamic> inserted = await _supabase
          .from(_table)
          .insert(<String, dynamic>{
            'boutique_id': boutiqueId,
            'client_nom': nomClean,
            'client_telephone': telClean,
            'montant_initial': montant,
            'montant_restant': montant,
            'note': noteClean,
          })
          .select()
          .single();

      return Dette.fromMap(inserted);
    } on PostgrestException catch (e) {
      throw DetteExceptionMessage(
        'Erreur lors de l\'ajout de la dette : ${e.message}',
      );
    } on DetteExceptionMessage {
      rethrow;
    } catch (_) {
      throw const DetteExceptionMessage(
        'Erreur réseau. Impossible d\'enregistrer ce crédit.',
      );
    }
  }

  /// Soustrait le montant payé de `montant_restant` et retourne la dette mise à jour.
  Future<Dette> encaisserRemboursement(
    String detteId,
    double montantPaye,
    double montantActuel,
  ) async {
    if (montantPaye <= 0) {
      throw const DetteExceptionMessage(
        'Veuillez saisir un montant remboursé supérieur à 0 FCFA.',
      );
    }
    if (montantPaye > montantActuel) {
      throw const DetteExceptionMessage(
        'Le montant payé ne peut pas dépasser le solde restant dû.',
      );
    }

    final double nouveauRestant =
        (montantActuel - montantPaye).clamp(0, montantActuel);

    try {
      final Map<String, dynamic> updated = await _supabase
          .from(_table)
          .update(<String, dynamic>{'montant_restant': nouveauRestant})
          .eq('id', detteId)
          .select()
          .single();

      return Dette.fromMap(updated);
    } on PostgrestException catch (e) {
      throw DetteExceptionMessage(
        'Erreur lors de l\'encaissement : ${e.message}',
      );
    } on DetteExceptionMessage {
      rethrow;
    } catch (_) {
      throw const DetteExceptionMessage(
        'Erreur réseau. Impossible d\'enregistrer le remboursement.',
      );
    }
  }
}