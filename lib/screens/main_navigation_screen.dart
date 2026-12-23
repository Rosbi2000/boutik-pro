import 'package:boutik_pro/dashboard/dashboard_screen.dart';
import 'package:boutik_pro/screens/stock/stock_screen.dart';
import 'package:flutter/material.dart';

import '../main.dart';
import '../models/article.dart';
import '../services/auth_service.dart';
import '../services/dette_service.dart';
import '../services/stock_service.dart';
import '../services/vente_service.dart';
import 'auth/login_screen.dart';
import 'caisse/caisse_screen.dart';
import 'dettes/dettes_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key, this.initialProfile});

  final UserProfile? initialProfile;

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  final AuthService _authService = AuthService();
  final StockService _stockService = StockService();
  final VenteService _venteService = VenteService();
  final DetteService _detteService = DetteService();

  UserProfile? _profile;
  List<Article> _articles = <Article>[];
  List<Vente> _ventesDuJour = <Vente>[];
  List<Dette> _dettes = <Dette>[];
  bool _isLoadingProfile = true;
  bool _isLoadingStock = false;
  bool _isLoadingDettes = false;
  String? _stockError;
  String? _dettesError;
  int _currentIndex = 0;
  bool _stockOnlyLowFilter = false;

  static const double _desktopBreakpoint = 768;
  static const double _extendedRailBreakpoint = 1050;
  static const double _contentMaxWidth = 1000;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    UserProfile? profile = widget.initialProfile;
    profile ??= await _authService.getCurrentProfile();

    if (!mounted) return;
    if (profile == null) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (Route<dynamic> route) => false,
      );
      return;
    }

    setState(() {
      _profile = profile;
      _isLoadingProfile = false;
    });

    await _refreshAll();
  }

  Future<void> _refreshAll() async {
    await Future.wait<void>(<Future<void>>[
      _loadArticles(),
      _loadVentesDuJour(),
      _loadDettes(),
    ]);
  }

  Future<void> _loadArticles() async {
    final UserProfile? profile = _profile;
    if (profile == null) return;

    setState(() {
      _isLoadingStock = true;
      _stockError = null;
    });

    try {
      final List<Article> items =
          await _stockService.getArticles(profile.boutiqueId);
      if (!mounted) return;
      setState(() => _articles = items);
    } on StockExceptionMessage catch (e) {
      if (!mounted) return;
      setState(() => _stockError = e.message);
    } finally {
      if (mounted) {
        setState(() => _isLoadingStock = false);
      }
    }
  }

  Future<void> _loadVentesDuJour() async {
    final UserProfile? profile = _profile;
    if (profile == null) return;

    try {
      final List<Vente> ventes =
          await _venteService.getVentesDuJour(profile.boutiqueId);
      if (!mounted) return;
      setState(() => _ventesDuJour = ventes);
    } catch (_) {
      // Conserve les données en mémoire si le réseau est momentanément indisponible.
    }
  }

  Future<void> _loadDettes() async {
    final UserProfile? profile = _profile;
    if (profile == null) return;

    setState(() {
      _isLoadingDettes = true;
      _dettesError = null;
    });

    try {
      final List<Dette> items =
          await _detteService.getDettes(profile.boutiqueId);
      if (!mounted) return;
      setState(() => _dettes = items);
    } on DetteExceptionMessage catch (e) {
      if (!mounted) return;
      setState(() => _dettesError = e.message);
    } finally {
      if (mounted) {
        setState(() => _isLoadingDettes = false);
      }
    }
  }

  void _onVenteEnregistree(Vente vente, Map<String, int> vendus) {
    setState(() {
      _ventesDuJour = <Vente>[vente, ..._ventesDuJour];
      _articles = _articles.map((Article article) {
        final int qtySold = vendus[article.id] ?? 0;
        if (qtySold <= 0) return article;
        final int remaining = (article.quantite - qtySold).clamp(0, 1 << 30);
        return article.copyWith(quantite: remaining);
      }).toList();
    });
  }

  void _onDetteAjoutee(Dette dette) {
    setState(() {
      _dettes = <Dette>[dette, ..._dettes];
    });
  }

  void _navigateToTab(int index, {bool onlyLowStock = false}) {
    setState(() {
      _currentIndex = index;
      if (index == 2) {
        _stockOnlyLowFilter = onlyLowStock;
      }
    });
  }

  Future<void> _handleSignOut() async {
    await _authService.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (Route<dynamic> route) => false,
    );
  }

  Widget _buildPages(UserProfile profile, int lowStockCount) {
    return IndexedStack(
      index: _currentIndex,
      children: <Widget>[
        DashboardScreen(
          profile: profile,
          lowStockCount: lowStockCount,
          isLoadingAlerts: _isLoadingStock,
          ventesDuJour: _ventesDuJour,
          authService: _authService,
          onRefresh: _refreshAll,
          onSignOut: _handleSignOut,
          onNewSale: () => _navigateToTab(1),
          onOpenStock: ({bool onlyLowStock = false}) =>
              _navigateToTab(2, onlyLowStock: onlyLowStock),
          onOpenDebts: () => _navigateToTab(3),
        ),
        CaisseScreen(
          profile: profile,
          articles: _articles,
          isLoadingStock: _isLoadingStock,
          venteService: _venteService,
          detteService: _detteService,
          onRefreshStock: _loadArticles,
          onVenteEnregistree: _onVenteEnregistree,
          onDetteAjoutee: _onDetteAjoutee,
        ),
        StockScreen(
          profile: profile,
          articles: _articles,
          isLoading: _isLoadingStock,
          errorMessage: _stockError,
          stockService: _stockService,
          initialLowStockOnly: _stockOnlyLowFilter,
          onLowStockFilterChanged: (bool value) {
            setState(() => _stockOnlyLowFilter = value);
          },
          onRefresh: _loadArticles,
          onArticlesChanged: (List<Article> updated) {
            setState(() => _articles = updated);
          },
        ),
        DettesScreen(
          profile: profile,
          dettes: _dettes,
          isLoading: _isLoadingDettes,
          errorMessage: _dettesError,
          detteService: _detteService,
          onRefresh: _loadDettes,
          onDettesChanged: (List<Dette> updated) {
            setState(() => _dettes = updated);
          },
        ),
      ],
    );
  }

  Widget _buildRailLeading(UserProfile profile, bool isExtended) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isGerant = profile.role == 'gerant';

    if (!isExtended) {
      return Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 20),
        child: Tooltip(
          message: 'BoutikPro • ${profile.nomBoutique}',
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: BoutikColors.action,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.storefront_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
      );
    }

    return Container(
      width: 224,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: BoutikColors.action,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'BoutikPro',
                      style: textTheme.titleMedium?.copyWith(
                        color: BoutikColors.action,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    Text(
                      profile.nomBoutique,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.1),
              ),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.verified_user_outlined,
                  size: 14,
                  color: Color(0xFF6EE7B7),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    isGerant ? 'Gérant' : 'Caissier',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Divider(
            height: 1,
            color: Colors.white.withValues(alpha: 0.1),
          ),
        ],
      ),
    );
  }

  Widget _buildRailTrailing(bool isExtended) {
    return Container(
      width: isExtended ? 224 : 72,
      padding: EdgeInsets.fromLTRB(
        isExtended ? 14 : 10,
        10,
        isExtended ? 14 : 10,
        18,
      ),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: Colors.white.withValues(alpha: 0.1),
            width: 1,
          ),
        ),
      ),
      child: isExtended
          ? SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: _handleSignOut,
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFFCA5A5),
                  backgroundColor: BoutikColors.alert.withValues(alpha: 0.12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  alignment: Alignment.centerLeft,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.logout_rounded, size: 20),
                label: const Text(
                  'Déconnexion',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            )
          : Center(
              child: Tooltip(
                message: 'Déconnexion',
                child: IconButton(
                  onPressed: _handleSignOut,
                  style: IconButton.styleFrom(
                    foregroundColor: const Color(0xFFFCA5A5),
                    backgroundColor: BoutikColors.alert.withValues(alpha: 0.12),
                    minimumSize: const Size(44, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.logout_rounded, size: 20),
                ),
              ),
            ),
    );
  }

  Widget _buildDesktopRail(UserProfile profile, bool isExtended) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Container(
      color: BoutikColors.primary,
      child: SafeArea(
        right: false,
        child: Column(
          children: <Widget>[
            Expanded(
              child: NavigationRail(
                backgroundColor: BoutikColors.primary,
                extended: isExtended,
                minWidth: 76,
                minExtendedWidth: 232,
                selectedIndex: _currentIndex,
                onDestinationSelected: (int index) => _navigateToTab(index),
                useIndicator: true,
                indicatorColor: BoutikColors.action.withValues(alpha: 0.24),
                indicatorShape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: _buildRailLeading(profile, isExtended),
                selectedIconTheme: const IconThemeData(
                  color: Color(0xFF6EE7B7),
                  size: 22,
                ),
                unselectedIconTheme: const IconThemeData(
                  color: Colors.white70,
                  size: 22,
                ),
                selectedLabelTextStyle: textTheme.labelLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelTextStyle: textTheme.labelLarge?.copyWith(
                  color: Colors.white70,
                  fontWeight: FontWeight.w500,
                ),
                destinations: const <NavigationRailDestination>[
                  NavigationRailDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: Text('Accueil'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.point_of_sale_outlined),
                    selectedIcon: Icon(Icons.point_of_sale_rounded),
                    label: Text('Caisse'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.inventory_2_outlined),
                    selectedIcon: Icon(Icons.inventory_2_rounded),
                    label: Text('Stock'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.menu_book_outlined),
                    selectedIcon: Icon(Icons.menu_book_rounded),
                    label: Text('Dettes'),
                  ),
                ],
              ),
            ),
            // Bouton Déconnexion fixé en bas de la barre latérale (évite tout
            // débordement ou erreur de hauteur infinie sur fenêtre réduite).
            _buildRailTrailing(isExtended),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileBottomBar(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: BoutikColors.surface,
        border: Border(
          top: BorderSide(color: BoutikColors.border, width: 1),
        ),
      ),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: BoutikColors.surface,
          indicatorColor: BoutikColors.action.withValues(alpha: 0.12),
          height: 68,
          elevation: 0,
          labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>(
            (Set<WidgetState> states) {
              final bool selected = states.contains(WidgetState.selected);
              return Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? BoutikColors.action
                        : BoutikColors.textMuted,
                  );
            },
          ),
          iconTheme: WidgetStateProperty.resolveWith<IconThemeData?>(
            (Set<WidgetState> states) {
              final bool selected = states.contains(WidgetState.selected);
              return IconThemeData(
                size: 24,
                color: selected ? BoutikColors.action : BoutikColors.textMuted,
              );
            },
          ),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (int index) => _navigateToTab(index),
          destinations: const <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Accueil',
            ),
            NavigationDestination(
              icon: Icon(Icons.point_of_sale_outlined),
              selectedIcon: Icon(Icons.point_of_sale_rounded),
              label: 'Caisse',
            ),
            NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2_rounded),
              label: 'Stock',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book_rounded),
              label: 'Dettes',
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingProfile || _profile == null) {
      return const Scaffold(
        backgroundColor: BoutikColors.background,
        body: Center(
          child: CircularProgressIndicator(color: BoutikColors.action),
        ),
      );
    }

    final UserProfile profile = _profile!;
    final int lowStockCount =
        _articles.where((Article a) => a.isLowStock).length;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final bool isWideScreen = width >= _desktopBreakpoint;
        final bool isExtendedRail = width >= _extendedRailBreakpoint;
        final Widget pages = _buildPages(profile, lowStockCount);

        if (isWideScreen) {
          return Scaffold(
            backgroundColor: BoutikColors.background,
            body: Row(
              children: <Widget>[
                _buildDesktopRail(profile, isExtendedRail),
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: BoutikColors.border,
                ),
                Expanded(
                  child: Container(
                    color: BoutikColors.background,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: _contentMaxWidth,
                        ),
                        child: pages,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: BoutikColors.background,
          body: pages,
          bottomNavigationBar: _buildMobileBottomBar(context),
        );
      },
    );
  }
}