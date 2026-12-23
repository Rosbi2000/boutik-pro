import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/article.dart';

class VenteExceptionMessage implements Exception {
  const VenteExceptionMessage(this.message);
 
  final String message;

  @override
  String toString() => message;
}

class LigneVente {
  const LigneVente({
    required this.articleId,
    required this.nom,
    required this.quantite,
    required this.prixAchat,
    required this.prixVente,
  });

  final String articleId;
  final String nom;
  final int quantite;
  final double prixAchat;
  final double prixVente;

  double get sousTotal => prixVente * quantite;

  double get benefice => (prixVente - prixAchat) * quantite;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'article_id': articleId,
      'nom': nom,
      'quantite': quantite,
      'prix_achat': prixAchat,
      'prix_vente': prixVente,
      'sous_total': sousTotal,
      'benefice': benefice,
    };
  }

  factory LigneVente.fromMap(Map<String, dynamic> map) {
    return LigneVente(
      articleId: (map['article_id'] ?? map['id'] ?? '').toString(),
      nom: (map['nom'] as String?) ?? 'Article',
      quantite: _toInt(map['quantite'], fallback: 1),
      prixAchat: _toDouble(map['prix_achat']),
      prixVente: _toDouble(map['prix_vente']),
    );
  }

  static double _toDouble(dynamic value, {double fallback = 0}) {
    if (value == null) return fallback;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString().replaceAll(',', '.')) ?? fallback;
  }

  static int _toInt(dynamic value, {int fallback = 0}) {
    if (value == null) return fallback;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString()) ?? fallback;
  }
}

class Vente {
  const Vente({
    required this.id,
    required this.createdAt,
    required this.numeroTicket,
    required this.boutiqueId,
    required this.vendeurNom,
    this.clientNom,
    required this.modePaiement,
    required this.montantTotal,
    required this.beneficeTotal,
    required this.articles,
  });

  final String id;
  final DateTime createdAt;
  final String numeroTicket;
  final String boutiqueId;
  final String vendeurNom;
  final String? clientNom;
  final String modePaiement;
  final double montantTotal;
  final double beneficeTotal;
  final List<LigneVente> articles;

  factory Vente.fromMap(Map<String, dynamic> map) {
    final dynamic rawArticles = map['articles'];
    final List<LigneVente> parsedArticles = rawArticles is List
        ? rawArticles
            .whereType<Map<String, dynamic>>()
            .map(LigneVente.fromMap)
            .toList()
        : <LigneVente>[];

    final DateTime parsedDate = map['created_at'] != null
        ? (DateTime.tryParse(map['created_at'].toString())?.toLocal() ??
            DateTime.now())
        : DateTime.now();

    return Vente(
      id: map['id'].toString(),
      createdAt: parsedDate,
      numeroTicket: (map['numero_ticket'] ?? '0000').toString(),
      boutiqueId: (map['boutique_id'] ?? '').toString(),
      vendeurNom: (map['vendeur_nom'] as String?) ?? '',
      clientNom: map['client_nom'] as String?,
      modePaiement: (map['mode_paiement'] as String?) ?? 'Espèces',
      montantTotal: LigneVente._toDouble(map['montant_total']),
      beneficeTotal: LigneVente._toDouble(map['benefice_total']),
      articles: parsedArticles,
    );
  }
}

class VenteService {
  VenteService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  static const String _ventesTable = 'ventes';
  static const String _articlesTable = 'articles';

  /// Enregistre la vente dans `ventes`, récupère la ligne créée avec son
  /// `numero_ticket`, puis déduit automatiquement la quantité vendue dans
  /// la table `articles`.
  Future<Vente> enregistrerVente({
    required String boutiqueId,
    required String vendeurNom,
    String? clientNom,
    required String modePaiement,
    required List<Article> stockArticles,
    required Map<String, int> panier,
  }) async {
    if (panier.isEmpty) {
      throw const VenteExceptionMessage('Le panier est vide.');
    }

    final Map<String, Article> articleById = <String, Article>{
      for (final Article a in stockArticles) a.id: a,
    };

    final List<LigneVente> lignes = <LigneVente>[];
    double montantTotal = 0;
    double beneficeTotal = 0;

    for (final MapEntry<String, int> entry in panier.entries) {
      if (entry.value <= 0) continue;
      final Article? article = articleById[entry.key];
      if (article == null) {
        throw const VenteExceptionMessage(
          'Un article du panier est introuvable dans le stock.',
        );
      }
      if (entry.value > article.quantite) {
        throw VenteExceptionMessage(
          'Stock insuffisant pour « ${article.nom} » (${article.quantite} dispo).',
        );
      }

      final LigneVente ligne = LigneVente(
        articleId: article.id,
        nom: article.nom,
        quantite: entry.value,
        prixAchat: article.prixAchat,
        prixVente: article.prixVente,
      );

      lignes.add(ligne);
      montantTotal += ligne.sousTotal;
      beneficeTotal += ligne.benefice;
    }

    if (lignes.isEmpty) {
      throw const VenteExceptionMessage('Aucun article valide dans le panier.');
    }

    final String? cleanClient =
        (clientNom != null && clientNom.trim().isNotEmpty)
            ? clientNom.trim()
            : null;

    try {
      final Map<String, dynamic> insertedRow = await _supabase
          .from(_ventesTable)
          .insert(<String, dynamic>{
            'boutique_id': boutiqueId,
            'vendeur_nom': vendeurNom,
            'client_nom': cleanClient,
            'mode_paiement': modePaiement,
            'montant_total': montantTotal,
            'benefice_total': beneficeTotal,
            'articles': lignes.map((LigneVente l) => l.toMap()).toList(),
          })
          .select()
          .single();

      // Déduit automatiquement la quantité vendue de chaque article.
      for (final LigneVente ligne in lignes) {
        final Article article = articleById[ligne.articleId]!;
        final int nouvelleQuantite =
            (article.quantite - ligne.quantite).clamp(0, 1 << 30);

        await _supabase
            .from(_articlesTable)
            .update(<String, dynamic>{'quantite': nouvelleQuantite})
            .eq('id', article.id);
      }

      return Vente.fromMap(insertedRow);
    } on PostgrestException catch (e) {
      throw VenteExceptionMessage(
        'Erreur lors de l\'enregistrement de la vente : ${e.message}',
      );
    } on VenteExceptionMessage {
      rethrow;
    } catch (_) {
      throw const VenteExceptionMessage(
        'Erreur réseau. Impossible d\'enregistrer la vente pour le moment.',
      );
    }
  }

  /// Récupère les ventes du jour (depuis 00:00 heure locale) pour alimenter
  /// les statistiques réelles du Tableau de bord.
  Future<List<Vente>> getVentesDuJour(String boutiqueId) async {
    final DateTime now = DateTime.now();
    final DateTime startOfDay =
        DateTime(now.year, now.month, now.day).toUtc();

    try {
      final List<dynamic> rows = await _supabase
          .from(_ventesTable)
          .select()
          .eq('boutique_id', boutiqueId)
          .gte('created_at', startOfDay.toIso8601String())
          .order('created_at', ascending: false);

      return rows
          .whereType<Map<String, dynamic>>()
          .map(Vente.fromMap)
          .toList();
    } on PostgrestException catch (e) {
      throw VenteExceptionMessage(
        'Impossible de charger les ventes du jour : ${e.message}',
      );
    } catch (_) {
      throw const VenteExceptionMessage(
        'Erreur réseau lors du chargement des ventes du jour.',
      );
    }
  }
}
