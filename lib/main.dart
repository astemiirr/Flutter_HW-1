import 'package:flutter/material.dart';

import 'cat_api.dart';
import 'models.dart';
import 'screens.dart';

void main() => runApp(const CatTinderApp());

class CatTinderApp extends StatefulWidget {
  const CatTinderApp({super.key, this.api});

  final CatApi? api;

  @override
  State<CatTinderApp> createState() => _CatTinderAppState();
}

class _CatTinderAppState extends State<CatTinderApp> {
  late final CatApi _api;
  Cat? _cat;
  List<Breed>? _breeds;
  bool _catLoading = false;
  bool _breedsLoading = false;
  bool _breedsStarted = false;
  String? _catError;
  String? _breedsError;
  int _likes = 0;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? CatApi();
    _loadCat();
  }

  @override
  void dispose() {
    if (widget.api == null) _api.close();
    super.dispose();
  }

  String _message(Object error) => error is CatApiException
      ? error.message
      : 'Не получилось загрузить данные. Попробуйте ещё раз.';

  Future<void> _loadCat() async {
    if (_catLoading) return;
    setState(() {
      _catLoading = true;
      _catError = null;
    });
    try {
      final cat = await _api.fetchCat();
      if (!mounted) return;
      setState(() => _cat = cat);
    } catch (error) {
      if (!mounted) return;
      setState(() => _catError = _message(error));
    } finally {
      if (mounted) setState(() => _catLoading = false);
    }
  }

  void _chooseCat(bool like) {
    if (_catLoading || _catError != null || _cat == null) return;
    if (like) setState(() => _likes++);
    _loadCat();
  }

  Future<void> _loadBreeds() async {
    if (_breedsLoading) return;
    setState(() {
      _breedsStarted = true;
      _breedsLoading = true;
      _breedsError = null;
    });
    try {
      final breeds = await _api.fetchBreeds();
      if (!mounted) return;
      setState(() => _breeds = breeds);
    } catch (error) {
      if (!mounted) return;
      setState(() => _breedsError = _message(error));
    } finally {
      if (mounted) setState(() => _breedsLoading = false);
    }
  }

  void _selectTab(int tab) {
    setState(() => _tab = tab);
    if (tab == 1 && !_breedsStarted) _loadBreeds();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Мур — коты и породы',
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff24746a),
        primary: const Color(0xff24746a),
        surface: const Color(0xfffffbf4),
      ),
      scaffoldBackgroundColor: const Color(0xfffffbf4),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xfffffbf4),
        foregroundColor: Color(0xff252c2a),
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(fontWeight: FontWeight.w700),
        titleLarge: TextStyle(fontWeight: FontWeight.w700),
        bodyLarge: TextStyle(height: 1.5),
        bodyMedium: TextStyle(height: 1.45),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
      ),
    ),
    home: Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.pets, color: Color(0xffbd5b43)),
            SizedBox(width: 10),
            Text('Мур', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        actions: [
          Semantics(
            identifier: 'like_counter',
            label: 'Лайков: $_likes',
            child: Container(
              key: const Key('like_counter'),
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xfff9e9df),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.favorite,
                    size: 18,
                    color: Color(0xffac4938),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    '$_likes',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(
          index: _tab,
          children: [
            TickerMode(
              enabled: _tab == 0,
              child: DiscoverPage(
                api: _api,
                cat: _cat,
                loading: _catLoading,
                error: _catError,
                onRetry: _loadCat,
                onChoice: _chooseCat,
              ),
            ),
            TickerMode(
              enabled: _tab == 1,
              child: BreedsPage(
                breeds: _breeds,
                loading: _breedsLoading || !_breedsStarted,
                error: _breedsError,
                onRetry: _loadBreeds,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _selectTab,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.pets_outlined),
            selectedIcon: Icon(Icons.pets),
            label: 'Знакомства',
          ),
          Semantics(
            identifier: 'breeds_tab',
            key: const Key('breeds_tab'),
            child: const NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: 'Породы',
            ),
          ),
        ],
      ),
    ),
  );
}
