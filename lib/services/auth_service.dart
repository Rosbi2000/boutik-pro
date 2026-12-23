import 'package:supabase_flutter/supabase_flutter.dart';

class AuthExceptionMessage implements Exception {
  const AuthExceptionMessage(this.message);

  final String message;

  @override
  String toString() => message;
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.boutiqueId,
    required this.nomComplet,
    required this.telephone,
    required this.role,
    required this.nomBoutique,
  });

  final String id;
  final String boutiqueId;
  final String nomComplet;
  final String telephone;
  final String role;
  final String nomBoutique;

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    final dynamic boutique = map['boutiques'];
    final String boutiqueNom = boutique is Map<String, dynamic>
        ? (boutique['nom'] as String? ?? 'BoutikPro')
        : 'BoutikPro';

    return UserProfile(
      id: map['id'].toString(),
      boutiqueId: map['boutique_id'].toString(),
      nomComplet: (map['nom_complet'] as String?) ?? '',
      telephone: (map['telephone'] as String?) ?? '',
      role: (map['role'] as String?) ?? 'gerant',
      nomBoutique: boutiqueNom,
    );
  }
}

class AuthService {
  AuthService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  static String cleanPhone(String raw) {
    String digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('226') && digits.length > 8) {
      digits = digits.substring(3);
    }
    return digits;
  }

  static String phoneToEmail(String telephone) {
    final String tel = cleanPhone(telephone);
    if (tel.length != 8) {
      throw const AuthExceptionMessage(
        'Veuillez saisir un numéro valide à 8 chiffres (ex: 70123456).',
      );
    }
    return 'boutikpro.226$tel@gmail.com';
  }

  Future<UserProfile> registerGerant({
    required String nomBoutique,
    required String nomComplet,
    required String telephone,
    required String password,
    required String nomMere,
  }) async {
    final String boutiqueClean = nomBoutique.trim();
    final String nomClean = nomComplet.trim();
    final String telClean = cleanPhone(telephone);
    final String mereClean = nomMere.trim();

    if (boutiqueClean.isEmpty) {
      throw const AuthExceptionMessage('Veuillez saisir le nom de la boutique.');
    }
    if (nomClean.isEmpty) {
      throw const AuthExceptionMessage('Veuillez saisir votre nom complet.');
    }
    if (telClean.length != 8) {
      throw const AuthExceptionMessage(
        'Veuillez saisir un numéro valide à 8 chiffres (ex: 70123456).',
      );
    }
    if (password.length < 6) {
      throw const AuthExceptionMessage(
        'Le mot de passe doit contenir au moins 6 caractères.',
      );
    }
    if (mereClean.length < 2) {
      throw const AuthExceptionMessage(
        'Veuillez saisir le nom de votre mère.',
      );
    }

    final String email = phoneToEmail(telClean);

    try {
      final AuthResponse authResponse = await _supabase.auth.signUp(
        email: email,
        password: password,
      );

      final User? user = authResponse.user;
      if (user == null) {
        throw const AuthExceptionMessage(
          'Impossible de créer le compte utilisateur.',
        );
      }

      final Map<String, dynamic> boutique = await _supabase
          .from('boutiques')
          .insert(<String, dynamic>{'nom': boutiqueClean})
          .select('id, nom')
          .single();

      final String boutiqueId = boutique['id'].toString();

      await _supabase.from('profiles').insert(<String, dynamic>{
        'id': user.id,
        'boutique_id': boutiqueId,
        'nom_complet': nomClean,
        'telephone': telClean,
        'role': 'gerant',
        'nom_mere': mereClean,
      });

      return UserProfile(
        id: user.id,
        boutiqueId: boutiqueId,
        nomComplet: nomClean,
        telephone: telClean,
        role: 'gerant',
        nomBoutique: boutique['nom'].toString(),
      );
    } on AuthException catch (e) {
      throw AuthExceptionMessage(_formatAuthError(e));
    } on PostgrestException catch (e) {
      await _supabase.auth.signOut();
      throw AuthExceptionMessage('Erreur base de données : ${e.message}');
    } on AuthExceptionMessage {
      rethrow;
    } catch (_) {
      throw const AuthExceptionMessage(
        'Erreur réseau. Vérifiez votre connexion internet.',
      );
    }
  }

  Future<UserProfile> login({
    required String telephone,
    required String password,
    required String expectedRole,
  }) async {
    final String telClean = cleanPhone(telephone);
    if (telClean.length != 8) {
      throw const AuthExceptionMessage(
        'Veuillez saisir un numéro valide à 8 chiffres (ex: 70123456).',
      );
    }
    if (password.isEmpty) {
      throw const AuthExceptionMessage('Veuillez saisir votre mot de passe.');
    }
    if (expectedRole != 'gerant' && expectedRole != 'caissier') {
      throw const AuthExceptionMessage('Rôle invalide.');
    }

    final String email = phoneToEmail(telClean);

    try {
      final AuthResponse response = await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      final User? user = response.user;
      if (user == null) {
        throw const AuthExceptionMessage('Identifiants invalides.');
      }

      final Map<String, dynamic>? profileRow = await _supabase
          .from('profiles')
          .select('id, boutique_id, nom_complet, telephone, role, boutiques(nom)')
          .eq('id', user.id)
          .maybeSingle();

      if (profileRow == null) {
        await _supabase.auth.signOut();
        throw const AuthExceptionMessage(
          'Profil introuvable pour ce compte.',
        );
      }

      final String actualRole = (profileRow['role'] as String?) ?? '';
      if (actualRole != expectedRole) {
        await _supabase.auth.signOut();
        final String labelReel =
            actualRole == 'caissier' ? 'Caissier' : 'Gérant';
        final String labelChoisi =
            expectedRole == 'caissier' ? 'Caissier' : 'Gérant';
        throw AuthExceptionMessage(
          'Ce compte est un compte $labelReel. Veuillez sélectionner l\'onglet '
          '$labelReel au lieu de $labelChoisi.',
        );
      }

      return UserProfile.fromMap(profileRow);
    } on AuthException catch (e) {
      throw AuthExceptionMessage(_formatAuthError(e));
    } on PostgrestException catch (e) {
      throw AuthExceptionMessage('Erreur base de données : ${e.message}');
    } on AuthExceptionMessage {
      rethrow;
    } catch (_) {
      throw const AuthExceptionMessage(
        'Connexion impossible. Vérifiez votre réseau internet.',
      );
    }
  }

  Future<bool> verifyMotherName(String telephone, String nomMere) async {
    final String telClean = cleanPhone(telephone);
    final String mereClean = nomMere.trim();

    if (telClean.length != 8) {
      throw const AuthExceptionMessage(
        'Veuillez saisir un numéro valide à 8 chiffres (ex: 70123456).',
      );
    }
    if (mereClean.isEmpty) {
      throw const AuthExceptionMessage(
        'Veuillez saisir le nom de votre mère.',
      );
    }

    try {
      final dynamic result = await _supabase.rpc(
        'verify_mother_name',
        params: <String, dynamic>{
          'p_tel': telClean,
          'p_mere': mereClean,
        },
      );

      if (result is bool) return result;
      if (result is Map<String, dynamic>) {
        return result['valid'] == true || result['verified'] == true;
      }
      return false;
    } on PostgrestException catch (e) {
      throw AuthExceptionMessage('Erreur serveur : ${e.message}');
    } on AuthExceptionMessage {
      rethrow;
    } catch (_) {
      throw const AuthExceptionMessage(
        'Vérification impossible. Vérifiez votre connexion internet.',
      );
    }
  }

  Future<UserProfile?> getCurrentProfile() async {
    final User? user = _supabase.auth.currentUser;
    if (user == null) return null;

    try {
      final Map<String, dynamic>? profileRow = await _supabase
          .from('profiles')
          .select('id, boutique_id, nom_complet, telephone, role, boutiques(nom)')
          .eq('id', user.id)
          .maybeSingle();

      if (profileRow == null) return null;
      return UserProfile.fromMap(profileRow);
    } catch (_) {
      return null;
    }
  }

  Future<List<UserProfile>> getCaissiers(String boutiqueId) async {
    try {
      final List<dynamic> rows = await _supabase
          .from('profiles')
          .select('id, boutique_id, nom_complet, telephone, role, boutiques(nom)')
          .eq('boutique_id', boutiqueId)
          .eq('role', 'caissier')
          .order('nom_complet', ascending: true);

      return rows
          .whereType<Map<String, dynamic>>()
          .map(UserProfile.fromMap)
          .toList();
    } on PostgrestException catch (e) {
      throw AuthExceptionMessage(
        'Impossible de charger l\'équipe : ${e.message}',
      );
    } catch (_) {
      throw const AuthExceptionMessage(
        'Erreur réseau lors du chargement des caissiers.',
      );
    }
  }

  /// Crée un accès Caissier lié à la boutique du Gérant connecté sans
  /// déconnecter la session courante (via un client Auth isolé sans persistance).
  Future<UserProfile> createCaissier({
    required String boutiqueId,
    required String nomComplet,
    required String telephone,
    required String pin,
    String nomBoutique = 'BoutikPro',
    String nomMere = '',
  }) async {
    final String nomClean = nomComplet.trim();
    final String telClean = cleanPhone(telephone);
    final String pinClean = pin.trim();

    if (nomClean.isEmpty) {
      throw const AuthExceptionMessage(
        'Veuillez saisir le nom complet du caissier.',
      );
    }
    if (telClean.length != 8) {
      throw const AuthExceptionMessage(
        'Veuillez saisir un numéro +226 valide à 8 chiffres (ex: 76123456).',
      );
    }
    if (!RegExp(r'^\d{6}$').hasMatch(pinClean)) {
      throw const AuthExceptionMessage(
        'Le code PIN du caissier doit contenir exactement 6 chiffres.',
      );
    }

    final String email = phoneToEmail(telClean);

    // Client temporaire isolé pour ne pas écraser la session du Gérant.
    const String supabaseUrl = 'https://zcbmlnrbycyqeothjnwa.supabase.co';
    const String supabaseAnonKey =
        'sb_publishable_D9bbv3C-iL32PhcN2i26oA_wEEN491y';
    final SupabaseClient tempClient = SupabaseClient(
      supabaseUrl,
      supabaseAnonKey,
      authOptions: const AuthClientOptions(
        authFlowType: AuthFlowType.implicit,
      ),
    );

    try {
      final AuthResponse authResponse = await tempClient.auth.signUp(
        email: email,
        password: pinClean,
      );

      final User? newUser = authResponse.user;
      if (newUser == null) {
        throw const AuthExceptionMessage(
          'Impossible de créer le compte caissier.',
        );
      }

      // Insertion du profil avec le client principal du Gérant connecté.
      final Map<String, dynamic> insertedProfile = await _supabase
          .from('profiles')
          .insert(<String, dynamic>{
            'id': newUser.id,
            'boutique_id': boutiqueId,
            'nom_complet': nomClean,
            'telephone': telClean,
            'role': 'caissier',
            'nom_mere': nomMere.trim(),
          })
          .select('id, boutique_id, nom_complet, telephone, role, boutiques(nom)')
          .single();

      return UserProfile.fromMap(insertedProfile);
    } on AuthException catch (e) {
      throw AuthExceptionMessage(_formatAuthError(e));
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        throw const AuthExceptionMessage(
          'Ce numéro de téléphone est déjà attribué à un autre compte.',
        );
      }
      throw AuthExceptionMessage('Erreur base de données : ${e.message}');
    } on AuthExceptionMessage {
      rethrow;
    } catch (_) {
      throw const AuthExceptionMessage(
        'Erreur réseau. Impossible de créer l\'accès caissier.',
      );
    } finally {
      try {
        await tempClient.auth.signOut();
      } catch (_) {}
      await tempClient.dispose();
    }
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  String _formatAuthError(AuthException error) {
    final String msg = error.message.toLowerCase();
    if (msg.contains('invalid login credentials')) {
      return 'Numéro de téléphone ou mot de passe incorrect.';
    }
    if (msg.contains('user already registered') ||
        msg.contains('already exists')) {
      return 'Ce numéro de téléphone est déjà enregistré.';
    }
    if (msg.contains('email not confirmed')) {
      return 'Email non confirmé dans Supabase Auth.';
    }
    return error.message;
  }
}