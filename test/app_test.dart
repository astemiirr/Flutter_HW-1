import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:cat_tinder/cat_api.dart';
import 'package:cat_tinder/main.dart';
import 'package:cat_tinder/models.dart';
import 'package:cat_tinder/screens.dart';
import 'package:cat_tinder/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const firstBreed = Breed(
  id: 'abys',
  name: 'Abyssinian',
  description: 'Любопытный и активный кот.',
  origin: 'Egypt',
  lifeSpan: '14–15',
  temperament: 'Active, Curious',
  facts: {'Активность (0–5)': '5'},
);
const secondBreed = Breed(
  id: 'beng',
  name: 'Bengal',
  description: 'Общительная порода.',
  origin: 'United States',
);
const firstCat = Cat(
  id: 'first',
  imageUrl: 'https://example.test/first.jpg',
  breed: firstBreed,
);
const secondCat = Cat(
  id: 'second',
  imageUrl: 'https://example.test/second.jpg',
  breed: secondBreed,
);

class FakeCatApi extends CatApi {
  final catResults = Queue<Future<Cat> Function()>();
  final breedResults = Queue<Future<List<Breed>> Function()>();
  int catCalls = 0;
  int breedCalls = 0;
  bool closed = false;

  @override
  Future<Cat> fetchCat() {
    catCalls++;
    return catResults.isEmpty
        ? Future.value(firstCat)
        : catResults.removeFirst()();
  }

  @override
  Future<List<Breed>> fetchBreeds() {
    breedCalls++;
    return breedResults.isEmpty
        ? Future.value([firstBreed, secondBreed])
        : breedResults.removeFirst()();
  }

  @override
  void close() {
    closed = true;
    super.close();
  }
}

class FailingImageClient extends Fake implements HttpClient {
  int requests = 0;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    requests++;
    return FailingImageRequest();
  }
}

class FailingImageRequest extends Fake implements HttpClientRequest {
  @override
  Future<HttpClientResponse> close() async => FailingImageResponse();
}

class FailingImageResponse extends Fake implements HttpClientResponse {
  @override
  int get statusCode => 503;

  @override
  Future<T> drain<T>([T? futureValue]) async => futureValue as T;
}

void expectLikes(String number) => expect(
  find.descendant(
    of: find.byKey(const Key('like_counter')),
    matching: find.text(number),
  ),
  findsOneWidget,
);

void main() {
  testWidgets('идентификаторы доступны на главной, вкладке и в ошибке', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      final api = FakeCatApi();
      await tester.pumpWidget(CatTinderApp(api: api));
      await tester.pumpAndSettle();
      for (final id in [
        'cat_card',
        'cat_breed_name',
        'like_counter',
        'breeds_tab',
      ]) {
        expect(find.bySemanticsIdentifier(id), findsOneWidget, reason: id);
      }
      await tester.ensureVisible(find.byKey(const Key('like_button')));
      for (final id in ['like_button', 'dislike_button']) {
        expect(find.bySemanticsIdentifier(id), findsOneWidget, reason: id);
      }
      await tester.tap(find.byKey(const Key('breeds_tab')));
      await tester.pumpAndSettle();
      expect(find.bySemanticsIdentifier('breeds_tab'), findsOneWidget);
      await tester.tap(find.text('Знакомства'));
      await tester.pumpAndSettle();
      api.catResults.add(
        () => Future.error(const CatApiException('Нет соединения.')),
      );
      await tester.ensureVisible(find.byKey(const Key('like_button')));
      await tester.tap(find.byKey(const Key('like_button')));
      await tester.pumpAndSettle();
      expect(find.bySemanticsIdentifier('retry_button'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('фото с ошибкой повторно загружается без нового кота и лайка', (
    tester,
  ) async {
    final imageClient = FailingImageClient();
    final previous = debugNetworkImageHttpClientProvider;
    debugNetworkImageHttpClientProvider = () => imageClient;
    try {
      final api = FakeCatApi();
      api.catResults.add(
        () => Future.value(
          const Cat(
            id: 'image-retry',
            imageUrl: 'https://example.test/retry.jpg',
            breed: firstBreed,
          ),
        ),
      );
      await tester.pumpWidget(CatTinderApp(api: api));
      await tester.pumpAndSettle();
      expect(find.text('Фото не загрузилось'), findsOneWidget);
      expect(imageClient.requests, 1);
      await tester.tap(find.text('Загрузить фото'));
      await tester.pumpAndSettle();
      expect(imageClient.requests, 2);
      expect(api.catCalls, 1);
      expectLikes('0');
      expect(find.text('Abyssinian'), findsOneWidget);
      expect(find.text('Фото не загрузилось'), findsOneWidget);
    } finally {
      debugNetworkImageHttpClientProvider = previous;
    }
  });

  testWidgets('быстрые действия принимают только один лайк', (tester) async {
    final api = FakeCatApi();
    await tester.pumpWidget(CatTinderApp(api: api));
    await tester.pumpAndSettle();
    final next = Completer<Cat>();
    api.catResults.add(() => next.future);

    final like = tester
        .widget<FilledButton>(find.byKey(const Key('like_button')))
        .onPressed!;
    final skip = tester
        .widget<OutlinedButton>(find.byKey(const Key('dislike_button')))
        .onPressed!;
    like();
    like();
    skip();
    await tester.pump();
    expect(api.catCalls, 2);
    expectLikes('1');
    expect(find.text('Ищем нового знакомого…'), findsOneWidget);

    next.complete(secondCat);
    await tester.pumpAndSettle();
    expect(find.text('Bengal'), findsOneWidget);
    expectLikes('1');
  });

  testWidgets('ошибка после лайка и повтор не добавляют второй лайк', (
    tester,
  ) async {
    final api = FakeCatApi();
    await tester.pumpWidget(CatTinderApp(api: api));
    await tester.pumpAndSettle();
    api.catResults.add(
      () => Future.error(const CatApiException('Нет соединения.')),
    );
    api.catResults.add(() => Future.value(secondCat));

    await tester.ensureVisible(find.byKey(const Key('like_button')));
    await tester.tap(find.byKey(const Key('like_button')));
    await tester.pumpAndSettle();
    expect(find.text('Нет соединения.'), findsOneWidget);
    expect(find.byKey(const Key('like_button')), findsNothing);
    expectLikes('1');
    await tester.tap(find.byKey(const Key('retry_button')));
    await tester.pumpAndSettle();
    expect(find.text('Bengal'), findsOneWidget);
    expectLikes('1');
    expect(api.catCalls, 3);
  });

  testWidgets('свайпы вправо и влево равнозначны кнопкам', (tester) async {
    final api = FakeCatApi();
    await tester.pumpWidget(CatTinderApp(api: api));
    await tester.pumpAndSettle();
    api.catResults.add(() => Future.value(secondCat));

    await tester.drag(find.byKey(const Key('cat_card')), const Offset(140, 0));
    await tester.pumpAndSettle();
    expectLikes('1');
    expect(find.text('Bengal'), findsOneWidget);
    await tester.drag(find.byKey(const Key('cat_card')), const Offset(-140, 0));
    await tester.pumpAndSettle();
    expectLikes('1');
    expect(find.text('Abyssinian'), findsOneWidget);
    expect(api.catCalls, 3);
  });

  testWidgets('детали используют того же кота, Back сохраняет состояние', (
    tester,
  ) async {
    final api = FakeCatApi();
    await tester.pumpWidget(CatTinderApp(api: api));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('cat_breed_name')));
    await tester.tap(find.byKey(const Key('cat_breed_name')));
    await tester.pumpAndSettle();

    final details = tester.widget<CatDetailsPage>(find.byType(CatDetailsPage));
    expect(identical(details.cat, firstCat), isTrue);
    expect(details.cat.imageUrl, firstCat.imageUrl);
    expect(find.text(firstBreed.description), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Abyssinian'), findsOneWidget);
    expectLikes('0');
    expect(api.catCalls, 1);
  });

  testWidgets(
    'детали дополняют факты только той же породы, сохраняя кота и фото',
    (tester) async {
      final api = FakeCatApi();
      final pending = Completer<List<Breed>>();
      api.breedResults.add(() => pending.future);
      await tester.pumpWidget(CatTinderApp(api: api));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('cat_breed_name')));
      await tester.tap(find.byKey(const Key('cat_breed_name')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Дополняем сведения…'), findsOneWidget);
      expect(find.text(firstBreed.description), findsOneWidget);

      pending.complete([
        const Breed(
          id: 'other',
          name: 'Abyssinian',
          description: 'Другая порода с похожим названием.',
          facts: {'Вес, кг': '99'},
        ),
        const Breed(
          id: 'abys',
          name: 'Название из каталога',
          description: 'Описание из каталога.',
          facts: {
            'Вес, кг': '3–5',
            'Активность (0–5)': '1',
            'История': 'История породы из каталога.',
          },
        ),
      ]);
      await tester.pumpAndSettle();
      final details = tester.widget<CatDetailsPage>(
        find.byType(CatDetailsPage),
      );
      final breed = tester
          .widget<BreedInformation>(find.byType(BreedInformation))
          .breed;
      final photo = tester.widget<CatPhoto>(find.byType(CatPhoto));
      expect(identical(details.cat, firstCat), isTrue);
      expect(photo.url, firstCat.imageUrl);
      expect(breed.name, firstBreed.name);
      expect(breed.description, firstBreed.description);
      expect(breed.facts['Вес, кг'], '3–5');
      expect(breed.facts['Активность (0–5)'], '5');
      expect(breed.facts['История'], 'История породы из каталога.');
      expect(api.catCalls, 1);
      expect(api.breedCalls, 1);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expectLikes('0');
    },
  );

  testWidgets('отказ дополнения и повтор сохраняют исходные сведения и лайки', (
    tester,
  ) async {
    final api = FakeCatApi();
    api.breedResults.add(
      () => Future.error(const CatApiException('Дополнение недоступно.')),
    );
    api.breedResults.add(
      () => Future.value([
        const Breed(
          id: 'abys',
          name: 'Abyssinian',
          description: 'Описание породы.',
          facts: {'Вес, кг': '3–5'},
        ),
      ]),
    );
    await tester.pumpWidget(CatTinderApp(api: api));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('like_button')));
    await tester.tap(find.byKey(const Key('like_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('cat_breed_name')));
    await tester.tap(find.byKey(const Key('cat_breed_name')));
    await tester.pumpAndSettle();
    expect(find.text('Дополнение недоступно.'), findsOneWidget);
    expect(
      tester.widget<CatPhoto>(find.byType(CatPhoto)).url,
      firstCat.imageUrl,
    );
    await tester.scrollUntilVisible(
      find.text(firstBreed.description),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text(firstBreed.description), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('details_retry_button')));
    await tester.tap(find.byKey(const Key('details_retry_button')));
    await tester.pumpAndSettle();
    expect(find.text('Дополнение недоступно.'), findsNothing);
    expect(
      tester
          .widget<BreedInformation>(find.byType(BreedInformation))
          .breed
          .facts['Вес, кг'],
      '3–5',
    );
    expect(api.catCalls, 2);
    expect(api.breedCalls, 2);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expectLikes('1');
    expect(find.text(firstBreed.name), findsOneWidget);
  });

  testWidgets(
    'без точного ID остаются исходные сведения, поздний ответ безопасен',
    (tester) async {
      final api = FakeCatApi();
      api.breedResults.add(
        () => Future.value([
          const Breed(
            id: 'ABYS',
            name: 'Abyssinian',
            description: 'ID не совпадает.',
            facts: {'Вес, кг': '99'},
          ),
        ]),
      );
      await tester.pumpWidget(CatTinderApp(api: api));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('cat_breed_name')));
      await tester.tap(find.byKey(const Key('cat_breed_name')));
      await tester.pumpAndSettle();
      expect(
        identical(
          tester.widget<BreedInformation>(find.byType(BreedInformation)).breed,
          firstBreed,
        ),
        isTrue,
      );
      expect(find.byKey(const Key('details_retry_button')), findsNothing);
      expect(find.text('Дополняем сведения…'), findsNothing);
      expect(api.breedCalls, 1);
      await tester.pageBack();
      await tester.pumpAndSettle();

      final pending = Completer<List<Breed>>();
      api.breedResults.add(() => pending.future);
      await tester.ensureVisible(find.byKey(const Key('cat_breed_name')));
      await tester.tap(find.byKey(const Key('cat_breed_name')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pageBack();
      await tester.pumpAndSettle();
      pending.complete([firstBreed]);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(api.closed, isFalse);
      expect(api.catCalls, 1);
      expectLikes('0');
    },
  );

  testWidgets('каталог, его детали и вкладки сохраняют кота и лайки', (
    tester,
  ) async {
    final api = FakeCatApi();
    await tester.pumpWidget(CatTinderApp(api: api));
    await tester.pumpAndSettle();
    api.catResults.add(() => Future.value(secondCat));
    await tester.ensureVisible(find.byKey(const Key('like_button')));
    await tester.tap(find.byKey(const Key('like_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('breeds_tab')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abyssinian'));
    await tester.pumpAndSettle();
    final details = tester.widget<BreedDetailsPage>(
      find.byType(BreedDetailsPage),
    );
    expect(identical(details.breed, firstBreed), isTrue);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Знакомства'));
    await tester.pumpAndSettle();
    expect(find.text('Bengal'), findsOneWidget);
    expectLikes('1');
    await tester.tap(find.byKey(const Key('breeds_tab')));
    await tester.pumpAndSettle();
    expect(find.text('Abyssinian'), findsOneWidget);
    expect(api.breedCalls, 1);
    expect(api.catCalls, 2);
  });

  testWidgets(
    'каталог показывает четыре характеристики, кот — полные сведения',
    (tester) async {
      const breed = Breed(
        id: 'mcoo',
        name: 'Maine Coon',
        description: 'Крупная длинношёрстная кошка.',
        origin: 'United States',
        lifeSpan: '12–15',
        temperament: 'Friendly',
        facts: {
          'Вес, кг': '5–8',
          'Активность (0–5)': '3',
          'Группа пород': 'Long-haired',
          'История': 'Порода происходит из штата Мэн.',
        },
      );
      await tester.pumpWidget(
        const MaterialApp(home: BreedDetailsPage(breed: breed)),
      );
      expect(find.text(breed.description), findsOneWidget);
      expect(find.byType(SelectableText), findsNWidgets(4));
      expect(find.text('Вес, кг'), findsOneWidget);
      expect(find.text('Активность (0–5)'), findsNothing);
      expect(find.text('История'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          home: CatDetailsPage(
            cat: Cat(id: 'mcoo', imageUrl: firstCat.imageUrl, breed: breed),
            api: FakeCatApi(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('История'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('История'), findsOneWidget);
      expect(find.text('Активность (0–5)'), findsOneWidget);
      expect(find.text('Группа пород'), findsOneWidget);
      expect(find.text(breed.facts['История']!), findsOneWidget);
    },
  );

  testWidgets('для неизвестных характеристик каталог пишет «Не указано»', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: BreedDetailsPage(breed: secondBreed)),
    );
    expect(find.byType(SelectableText), findsNWidgets(3));
    expect(find.text('Не указано'), findsNWidgets(2));
    expect(find.text('Вес, кг'), findsNothing);
  });

  testWidgets('ошибка каталога имеет повтор и не сбрасывает знакомство', (
    tester,
  ) async {
    final api = FakeCatApi();
    api.breedResults.add(
      () => Future.error(const CatApiException('Каталог недоступен.')),
    );
    await tester.pumpWidget(CatTinderApp(api: api));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('breeds_tab')));
    await tester.pumpAndSettle();
    expect(find.text('Каталог недоступен.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('retry_button')));
    await tester.pumpAndSettle();
    expect(find.text('Abyssinian'), findsOneWidget);
    await tester.tap(find.text('Знакомства'));
    await tester.pumpAndSettle();
    expect(find.text('Abyssinian'), findsOneWidget);
    expectLikes('0');
    expect(api.catCalls, 1);
    expect(api.breedCalls, 2);
  });

  testWidgets('длинный текст доступен в узком окне с крупным шрифтом', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final api = FakeCatApi();
    api.catResults.add(
      () => Future.value(
        Cat(
          id: 'long',
          imageUrl: firstCat.imageUrl,
          breed: Breed(
            id: 'long',
            name: 'Очень длинное название необыкновенно красивой породы',
            description: List.filled(20, firstBreed.description).join(' '),
            origin: firstBreed.origin,
            temperament: firstBreed.temperament,
            lifeSpan: firstBreed.lifeSpan,
            facts: {
              ...firstBreed.facts,
              'Ссылка': 'https://example.test/${List.filled(200, 'a').join()}',
            },
          ),
        ),
      ),
    );
    await tester.pumpWidget(CatTinderApp(api: api));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(const Key('like_button')));
    expect(
      tester.getCenter(find.byKey(const Key('like_button'))).dy,
      lessThan(520),
    );
    await tester.ensureVisible(find.byKey(const Key('cat_breed_name')));
    await tester.tap(find.byKey(const Key('cat_breed_name')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Активность (0–5)'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Ссылка'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'завершение запроса после закрытия не меняет уничтоженный экран',
    (tester) async {
      final api = FakeCatApi();
      final pending = Completer<Cat>();
      api.catResults.add(() => pending.future);
      await tester.pumpWidget(CatTinderApp(api: api));
      await tester.pumpWidget(const SizedBox.shrink());
      pending.complete(firstCat);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(api.closed, isFalse);
      api.close();
    },
  );
}
