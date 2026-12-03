import 'package:flutter/material.dart';

import 'cat_api.dart';
import 'models.dart';
import 'widgets.dart';

class DiscoverPage extends StatefulWidget {
  const DiscoverPage({
    super.key,
    required this.api,
    required this.cat,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.onChoice,
  });
  final CatApi api;
  final Cat? cat;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;
  final ValueChanged<bool> onChoice;

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  double _drag = 0;

  void _openDetails(Cat cat) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (context) => CatDetailsPage(cat: cat, api: widget.api),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (widget.loading) {
      return const LoadingView(message: 'Ищем нового знакомого…');
    }
    final error = widget.error;
    if (error != null) {
      return ErrorView(message: error, onRetry: widget.onRetry);
    }
    final cat = widget.cat;
    if (cat == null) {
      return ErrorView(message: 'Кот пока не найден.', onRetry: widget.onRetry);
    }
    return ContentWidth(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              identifier: 'cat_card',
              button: true,
              label: 'Подробнее о коте: ${cat.breed.name}',
              child: GestureDetector(
                key: const Key('cat_card'),
                onHorizontalDragStart: (_) => _drag = 0,
                onHorizontalDragUpdate: (details) => _drag += details.delta.dx,
                onHorizontalDragEnd: (details) {
                  final speed = details.primaryVelocity ?? 0;
                  if (_drag.abs() >= 70 || speed.abs() >= 300) {
                    widget.onChoice(_drag.abs() >= 70 ? _drag > 0 : speed > 0);
                  }
                  _drag = 0;
                },
                onTap: () => _openDetails(cat),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: const Color(0xffe6e2d9)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CatPhoto(url: cat.imageUrl, label: cat.breed.name),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              identifier: 'cat_breed_name',
                              container: true,
                              child: Text(
                                cat.breed.name,
                                key: const Key('cat_breed_name'),
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              cat.breed.origin.isEmpty
                                  ? 'Познакомимся поближе?'
                                  : cat.breed.origin,
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    identifier: 'dislike_button',
                    button: true,
                    child: OutlinedButton.icon(
                      key: const Key('dislike_button'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 52),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () => widget.onChoice(false),
                      icon: const Icon(Icons.close, size: 20),
                      label: const Text('Пропуск'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    identifier: 'like_button',
                    button: true,
                    child: FilledButton.icon(
                      key: const Key('like_button'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xffb64f3c),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () => widget.onChoice(true),
                      icon: const Icon(Icons.favorite_border, size: 20),
                      label: const Text('Лайк'),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Вправо — лайк · Влево — пропуск\nНажмите на фото, чтобы узнать больше',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _breedCountLabel(int count) {
  final lastTwo = count % 100;
  final lastOne = count % 10;
  var word = 'пород';

  if (lastTwo < 11 || lastTwo > 14) {
    if (lastOne == 1) {
      word = 'порода';
    } else if (lastOne >= 2 && lastOne <= 4) {
      word = 'породы';
    }
  }

  return '$count $word';
}

class BreedsPage extends StatelessWidget {
  const BreedsPage({
    super.key,
    required this.breeds,
    required this.loading,
    required this.error,
    required this.onRetry,
  });
  final List<Breed>? breeds;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (loading) return const LoadingView(message: 'Собираем каталог пород…');
    final message = error;
    if (message != null) return ErrorView(message: message, onRetry: onRetry);
    final items = breeds ?? const <Breed>[];
    return ContentWidth(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: items.length + 1,
        separatorBuilder: (context, index) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'У каждого свой характер',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_breedCountLabel(items.length)} · выберите, чтобы узнать больше',
                  ),
                ],
              ),
            );
          }
          final breed = items[index - 1];
          return Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: Color(0xffe6e2d9)),
            ),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 10,
              ),
              title: Text(
                breed.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: breed.origin.isEmpty ? null : Text(breed.origin),
              trailing: const Icon(Icons.arrow_forward_rounded, size: 20),
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (context) => BreedDetailsPage(breed: breed),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class CatDetailsPage extends StatefulWidget {
  const CatDetailsPage({super.key, required this.cat, required this.api});
  final Cat cat;
  final CatApi api;

  @override
  State<CatDetailsPage> createState() => _CatDetailsPageState();
}

class _CatDetailsPageState extends State<CatDetailsPage> {
  late Breed _breed;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _breed = widget.cat.breed;
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final breeds = await widget.api.fetchBreeds();
      if (!mounted) return;
      for (final breed in breeds) {
        final original = widget.cat.breed;
        if (breed.id != original.id) {
          continue;
        }
        setState(() {
          _breed = Breed(
            id: original.id,
            name: original.name,
            description: original.description,
            origin: original.origin.isEmpty ? breed.origin : original.origin,
            temperament: original.temperament.isEmpty
                ? breed.temperament
                : original.temperament,
            lifeSpan: original.lifeSpan.isEmpty
                ? breed.lifeSpan
                : original.lifeSpan,
            facts: {...breed.facts, ...original.facts},
          );
        });
        break;
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is CatApiException
            ? error.message
            : 'Не получилось загрузить дополнительные сведения.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('О коте')),
    body: SafeArea(
      child: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: CatPhoto(
                url: widget.cat.imageUrl,
                label: widget.cat.breed.name,
              ),
            ),
            const SizedBox(height: 24),
            if (_loading) ...[
              const Row(
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 12),
                  Expanded(child: Text('Дополняем сведения…')),
                ],
              ),
              const SizedBox(height: 20),
            ],
            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xfff9e9df),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Показаны исходные сведения'),
                    const SizedBox(height: 6),
                    Text(_error!),
                    const SizedBox(height: 6),
                    Semantics(
                      identifier: 'retry_button',
                      child: TextButton.icon(
                        key: const Key('details_retry_button'),
                        onPressed: _loadDetails,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Повторить'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
            BreedInformation(breed: _breed),
          ],
        ),
      ),
    ),
  );
}

class BreedDetailsPage extends StatelessWidget {
  const BreedDetailsPage({super.key, required this.breed});
  final Breed breed;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('О породе')),
    body: SafeArea(
      child: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [BreedInformation(breed: breed, compact: true)],
        ),
      ),
    ),
  );
}

class BreedInformation extends StatelessWidget {
  const BreedInformation({
    super.key,
    required this.breed,
    this.compact = false,
  });
  final Breed breed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weight = breed.facts['Вес, кг'];
    final facts = compact
        ? <String, String>{
            'Происхождение': breed.origin.isEmpty ? 'Не указано' : breed.origin,
            'Продолжительность жизни': breed.lifeSpan.isEmpty
                ? 'Не указано'
                : '${breed.lifeSpan} лет',
            'Характер': breed.temperament.isEmpty
                ? 'Не указано'
                : breed.temperament,
            if (weight != null && weight.isNotEmpty) 'Вес, кг': weight,
          }
        : <String, String>{
            if (breed.origin.isNotEmpty) 'Происхождение': breed.origin,
            if (breed.lifeSpan.isNotEmpty)
              'Продолжительность жизни': '${breed.lifeSpan} лет',
            if (breed.temperament.isNotEmpty) 'Характер': breed.temperament,
            ...breed.facts,
          };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(breed.name, style: theme.textTheme.headlineMedium),
        const SizedBox(height: 16),
        Text(breed.description, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 26),
        Text('Характеристики', style: theme.textTheme.titleLarge),
        const SizedBox(height: 10),
        for (final entry in facts.entries)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xffe6e2d9))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.key,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(entry.value),
              ],
            ),
          ),
      ],
    );
  }
}
