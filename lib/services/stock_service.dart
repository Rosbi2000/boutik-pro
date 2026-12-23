import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/article.dart';

class StockExceptionMessage implements Exception {
  const StockExceptionMessage(this.message);

  final String message;

  @override
  String toString() => message;
}

class StockService {
  StockService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  static const String _table = 'articles';

  Future<List<Article>> getArticles(String boutiqueId) async {
    try {
      final List<dynamic> rows = await _supabase
          .from(_table)
          .select()
          .eq('boutique_id', boutiqueId)
          .order('nom', ascending: true);

      return rows
          .whereType<Map<String, dynamic>>()
          .map(Article.fromMap)
          .toList();
    } on PostgrestException catch (e) {
      throw StockExceptionMessage(
        'Impossible de charger le stock : ${e.message}',
      );
    } catch (_) {
      throw const StockExceptionMessage(
        'Erreur réseau lors du chargement de l\'inventaire.',
      );
    }
  }

  Future<Article> addArticle(Article article) async {
    try {
      final Map<String, dynamic> row = await _supabase
          .from(_table)
          .insert(article.toMap(includeId: false))
          .select()
          .single();

      return Article.fromMap(row);
    } on PostgrestException catch (e) {
      throw StockExceptionMessage(
        'Impossible d\'ajouter l\'article : ${e.message}',
      );
    } catch (_) {
      throw const StockExceptionMessage(
        'Erreur réseau lors de l\'ajout de l\'article.',
      );
    }
  }

  Future<Article> updateArticle(Article article) async {
    if (article.id.isEmpty) {
      throw const StockExceptionMessage('Identifiant d\'article manquant.');
    }

    try {
      final Map<String, dynamic> row = await _supabase
          .from(_table)
          .update(article.toMap(includeId: false))
          .eq('id', article.id)
          .select()
          .single();

      return Article.fromMap(row);
    } on PostgrestException catch (e) {
      throw StockExceptionMessage(
        'Impossible de modifier l\'article : ${e.message}',
      );
    } catch (_) {
      throw const StockExceptionMessage(
        'Erreur réseau lors de la mise à jour de l\'article.',
      );
    }
  }

  Future<void> deleteArticle(String id) async {
    if (id.isEmpty) {
      throw const StockExceptionMessage('Identifiant d\'article manquant.');
    }

    try {
      await _supabase.from(_table).delete().eq('id', id);
    } on PostgrestException catch (e) {
      throw StockExceptionMessage(
        'Impossible de supprimer l\'article : ${e.message}',
      );
    } catch (_) {
      throw const StockExceptionMessage(
        'Erreur réseau lors de la suppression de l\'article.',
      );
    }
  }
}
