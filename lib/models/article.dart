class Article {
  const Article({
    required this.id,
    required this.boutiqueId,
    required this.nom,
    required this.categorie,
    this.codeBarres,
    required this.prixAchat,
    required this.prixVente,
    required this.quantite,
    required this.seuilAlerte,
  });

  final String id;
  final String boutiqueId;
  final String nom;
  final String categorie;
  final String? codeBarres;
  final double prixAchat;
  final double prixVente;
  final int quantite;
  final int seuilAlerte;

  bool get isLowStock => quantite <= seuilAlerte;

  double get valeurVente => prixVente * quantite;

  double get margeUnitaire => prixVente - prixAchat;

  factory Article.fromMap(Map<String, dynamic> map) {
    return Article(
      id: map['id'].toString(),
      boutiqueId: map['boutique_id'].toString(),
      nom: (map['nom'] as String?) ?? '',
      categorie: (map['categorie'] as String?) ?? 'Général',
      codeBarres: map['code_barres'] as String?,
      prixAchat: _toDouble(map['prix_achat']),
      prixVente: _toDouble(map['prix_vente']),
      quantite: _toInt(map['quantite']),
      seuilAlerte: _toInt(map['seuil_alerte'], fallback: 5),
    );
  }

  Map<String, dynamic> toMap({bool includeId = false}) {
    final String? cleanBarcode =
        (codeBarres != null && codeBarres!.trim().isNotEmpty)
            ? codeBarres!.trim()
            : null;

    final Map<String, dynamic> data = <String, dynamic>{
      'boutique_id': boutiqueId,
      'nom': nom.trim(),
      'categorie': categorie.trim().isEmpty ? 'Général' : categorie.trim(),
      'code_barres': cleanBarcode,
      'prix_achat': prixAchat,
      'prix_vente': prixVente,
      'quantite': quantite,
      'seuil_alerte': seuilAlerte,
    };

    if (includeId && id.isNotEmpty) {
      data['id'] = id;
    }

    return data;
  }

  Article copyWith({
    String? id,
    String? boutiqueId,
    String? nom,
    String? categorie,
    String? codeBarres,
    bool clearCodeBarres = false,
    double? prixAchat,
    double? prixVente,
    int? quantite,
    int? seuilAlerte,
  }) {
    return Article(
      id: id ?? this.id,
      boutiqueId: boutiqueId ?? this.boutiqueId,
      nom: nom ?? this.nom,
      categorie: categorie ?? this.categorie,
      codeBarres: clearCodeBarres ? null : (codeBarres ?? this.codeBarres),
      prixAchat: prixAchat ?? this.prixAchat,
      prixVente: prixVente ?? this.prixVente,
      quantite: quantite ?? this.quantite,
      seuilAlerte: seuilAlerte ?? this.seuilAlerte,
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

/// Formate un montant en FCFA avec séparateur de milliers (ex: 125 000 FCFA).
String formatFcfa(num amount) {
  final int rounded = amount.round();
  final bool negative = rounded < 0;
  final String digits = rounded.abs().toString();
  final StringBuffer buffer = StringBuffer();

  for (int i = 0; i < digits.length; i++) {
    final int reverseIndex = digits.length - i;
    buffer.write(digits[i]);
    if (reverseIndex > 1 && reverseIndex % 3 == 1) {
      buffer.write(' ');
    }
  }

  return '${negative ? '-' : ''}$buffer FCFA';
}
