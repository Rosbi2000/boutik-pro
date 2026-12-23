import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../main.dart';
import '../../services/auth_service.dart';
import '../main_navigation_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _boutiqueController = TextEditingController();
  final TextEditingController _nomController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _mereController = TextEditingController();
  final AuthService _authService = AuthService();

  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _boutiqueController.dispose();
    _nomController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _mereController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final UserProfile profile = await _authService.registerGerant(
        nomBoutique: _boutiqueController.text,
        nomComplet: _nomController.text,
        telephone: _phoneController.text,
        password: _passwordController.text,
        nomMere: _mereController.text,
      );

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => MainNavigationScreen(initialProfile: profile),
        ),
        (Route<dynamic> route) => false,
      );
    } on AuthExceptionMessage catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: BoutikColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Créer votre boutique',
                    style: textTheme.headlineSmall?.copyWith(
                      color: BoutikColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Créez votre espace Gérant pour démarrer avec BoutikPro.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: BoutikColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: BoutikColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: BoutikColors.border),
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _label(context, 'Nom de la boutique'),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _boutiqueController,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              hintText: 'Ex : Boutique Wend-Panga',
                              prefixIcon: Icon(
                                Icons.store_outlined,
                                color: BoutikColors.action,
                                size: 20,
                              ),
                            ),
                            validator: (String? value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Indiquez le nom de la boutique.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          _label(context, 'Nom complet du Gérant'),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _nomController,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              hintText: 'Ex : Moussa Ouédraogo',
                              prefixIcon: Icon(
                                Icons.person_outline_rounded,
                                color: BoutikColors.action,
                                size: 20,
                              ),
                            ),
                            validator: (String? value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Indiquez votre nom complet.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          _label(context, 'Numéro de téléphone (+226)'),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            inputFormatters: <TextInputFormatter>[
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(8),
                            ],
                            decoration: InputDecoration(
                              hintText: '70123456',
                              prefixIcon: Container(
                                margin: const EdgeInsets.only(right: 10),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                decoration: const BoxDecoration(
                                  border: Border(
                                    right: BorderSide(
                                      color: BoutikColors.border,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Text(
                                      '+226',
                                      style: textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: BoutikColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              prefixIconConstraints: const BoxConstraints(
                                minWidth: 0,
                                minHeight: 48,
                              ),
                            ),
                            validator: (String? value) {
                              if (value == null ||
                                  AuthService.cleanPhone(value).length != 8) {
                                return 'Saisissez 8 chiffres (ex: 70123456).';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          _label(context, 'Mot de passe'),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              hintText: 'Minimum 6 caractères',
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                                color: BoutikColors.action,
                                size: 20,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: BoutikColors.textMuted,
                                  size: 20,
                                ),
                                onPressed: () {
                                  setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  );
                                },
                              ),
                            ),
                            validator: (String? value) {
                              if (value == null || value.length < 6) {
                                return 'Au moins 6 caractères requis.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          _label(
                            context,
                            'Nom de votre mère (en cas d\'oubli)',
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _mereController,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submit(),
                            decoration: const InputDecoration(
                              hintText: 'Ex : Aminata',
                              prefixIcon: Icon(
                                Icons.verified_user_outlined,
                                color: BoutikColors.action,
                                size: 20,
                              ),
                            ),
                            validator: (String? value) {
                              if (value == null || value.trim().length < 2) {
                                return 'Renseignez le nom de votre mère.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 18),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: BoutikColors.infoBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: BoutikColors.infoBorder,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                const Icon(
                                  Icons.info_outline_rounded,
                                  color: BoutikColors.infoText,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Vous pourrez créer les comptes de vos '
                                    'caissiers (numéro + code PIN) depuis votre '
                                    'tableau de bord Gérant après inscription.',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: BoutikColors.infoText,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_errorMessage != null) ...<Widget>[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFFECACA),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  const Icon(
                                    Icons.error_outline_rounded,
                                    color: BoutikColors.alert,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _errorMessage!,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: BoutikColors.alert,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          ElevatedButton(
                            onPressed: _isLoading ? null : _submit,
                            child: _isLoading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Créer ma boutique →'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(BuildContext context, String text) {
    return Text(
      text,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: BoutikColors.primary,
            fontWeight: FontWeight.w600,
          ),
    );
  }
}
