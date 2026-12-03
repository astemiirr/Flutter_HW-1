import 'dart:async';
import 'dart:convert';

import 'package:cat_tinder/cat_api.dart';
import 'package:cat_tinder/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const breedJson = {
  'id': 'abys',
  'name': 'Abyssinian',
  'description': 'Любопытная и активная кошка.',
  'origin': 'Egypt',
  'temperament': 'Active, Curious',
  'life_span': '14 - 15',
  'weight': {'metric': '3 - 5', 'imperial': '7 - 10'},
  'energy_level': 5,
  'species_id': 1,
  'reference_image_id': 'test-reference-image',
  'breed_group': 'Shorthair',
  'history': 'An old breed with a documented history.',
  'wikipedia_url': 'https://en.wikipedia.org/wiki/Abyssinian_cat',
};

Map<String, Object> catJson() => {
  'id': 'cat-1',
  'url': 'https://cdn2.thecatapi.com/images/cat-1.jpg',
  'breeds': [breedJson],
};

http.Response jsonResponse(Object? value, [int status = 200]) => http.Response(
  jsonEncode(value),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Matcher apiError(String text) => isA<CatApiException>().having(
  (error) => error.message,
  'message',
  contains(text),
);

void main() {
  test('Кот и все сведения о породе читаются из JSON', () {
    final cat = Cat.fromJson(catJson());

    expect(cat.id, 'cat-1');
    expect(cat.imageUrl, 'https://cdn2.thecatapi.com/images/cat-1.jpg');
    expect(cat.breed.name, 'Abyssinian');
    expect(cat.breed.description, 'Любопытная и активная кошка.');
    expect(cat.breed.origin, 'Egypt');
    expect(cat.breed.temperament, 'Active, Curious');
    expect(cat.breed.lifeSpan, '14 - 15');
    expect(cat.breed.facts['Вес, кг'], '3 - 5');
    expect(cat.breed.facts['Вес, фунты'], '7 - 10');
    expect(cat.breed.facts['Активность (0–5)'], '5');
    expect(cat.breed.facts['Wikipedia'], breedJson['wikipedia_url']);
    expect(cat.breed.facts['Группа пород'], breedJson['breed_group']);
    expect(cat.breed.facts['История'], breedJson['history']);
    expect(cat.breed.facts.values, isNot(contains('1')));
    expect(
      cat.breed.facts.values,
      isNot(contains(breedJson['reference_image_id'])),
    );
  });

  test('Модель отвергает неверный тип обязательного поля', () {
    expect(
      () => Breed.fromJson({...breedJson, 'name': 7}),
      throwsFormatException,
    );
  });

  test(
    'Запрос кота передаёт ключ, фильтр пород и заданный базовый путь',
    () async {
      final api = CatApi(
        apiKey: 'test-key',
        baseUrl: 'https://example.test/proxy/v1/',
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.scheme, 'https');
          expect(request.url.host, 'example.test');
          expect(request.url.path, '/proxy/v1/images/search');
          expect(request.url.queryParameters['has_breeds'], '1');
          expect(request.headers['x-api-key'], 'test-key');
          expect(request.followRedirects, isFalse);
          return jsonResponse([catJson()]);
        }),
      );
      addTearDown(api.close);

      expect((await api.fetchCat()).breed.id, 'abys');
    },
  );

  test('Каталог запрашивается у /breeds и сохраняет порядок пород', () async {
    final api = CatApi(
      apiKey: 'test-key',
      client: MockClient((request) async {
        expect(request.url.toString(), 'https://api.thecatapi.com/v1/breeds');
        return jsonResponse([
          breedJson,
          {...breedJson, 'id': 'beng', 'name': 'Bengal'},
        ]);
      }),
    );
    addTearDown(api.close);

    final breeds = await api.fetchBreeds();
    expect(breeds.map((breed) => breed.name), ['Abyssinian', 'Bengal']);
  });

  test('Без ключа запрос не отправляется', () async {
    var requests = 0;
    final api = CatApi(
      apiKey: ' ',
      client: MockClient((_) async {
        requests++;
        return jsonResponse([catJson()]);
      }),
    );
    addTearDown(api.close);

    await expectLater(api.fetchCat(), throwsA(apiError('Не указан ключ')));
    expect(requests, 0);
  });

  test('Небезопасный базовый адрес отвергается до отправки запроса', () async {
    final api = CatApi(
      apiKey: 'test-key',
      baseUrl: 'http://example.test/v1',
      client: MockClient(
        (_) async => fail('HTTP-запрос не должен отправляться'),
      ),
    );
    addTearDown(api.close);

    await expectLater(api.fetchCat(), throwsA(apiError('Неверный адрес')));
  });

  for (final (status, message) in [
    (401, 'не принял ключ'),
    (403, 'не принял ключ'),
    (429, 'Слишком много запросов'),
    (500, 'временно недоступен'),
    (302, 'временно недоступен'),
  ]) {
    test('HTTP $status превращается в понятную ошибку', () async {
      final api = CatApi(
        apiKey: 'test-key',
        client: MockClient((_) async => jsonResponse({}, status)),
      );
      addTearDown(api.close);

      await expectLater(api.fetchCat(), throwsA(apiError(message)));
    });
  }

  test('Повреждённый JSON не принимается за успешный ответ', () async {
    final api = CatApi(
      apiKey: 'test-key',
      client: MockClient((_) async => http.Response('{broken', 200)),
    );
    addTearDown(api.close);

    await expectLater(api.fetchCat(), throwsA(apiError('повреждённые данные')));
  });

  for (final (data, message) in <(Object, String)>[
    ({'id': 'not-a-list'}, 'неверные данные'),
    ([], 'не нашёл кота'),
    (
      [
        {...catJson(), 'breeds': []},
      ],
      'не указана порода',
    ),
    (
      [
        {...catJson(), 'url': 'http://example.test/cat.jpg'},
      ],
      'прочитать данные',
    ),
  ]) {
    test('Неполный ответ кота: $message', () async {
      final api = CatApi(
        apiKey: 'test-key',
        client: MockClient((_) async => jsonResponse(data)),
      );
      addTearDown(api.close);

      await expectLater(api.fetchCat(), throwsA(apiError(message)));
    });
  }

  test('Пустой каталог и неверные записи возвращают ошибку', () async {
    for (final data in [
      [],
      [
        breedJson,
        {'id': 'bad'},
      ],
    ]) {
      final api = CatApi(
        apiKey: 'test-key',
        client: MockClient((_) async => jsonResponse(data)),
      );
      addTearDown(api.close);

      await expectLater(api.fetchBreeds(), throwsA(isA<CatApiException>()));
    }
  });

  test('Сетевая ошибка не попадает в интерфейс в техническом виде', () async {
    final api = CatApi(
      apiKey: 'test-key',
      client: MockClient(
        (_) async => throw http.ClientException('Network error'),
      ),
    );
    addTearDown(api.close);

    await expectLater(api.fetchCat(), throwsA(apiError('Проверьте интернет')));
  });

  test('Зависший запрос завершается по таймауту', () async {
    final response = Completer<http.Response>();
    final api = CatApi(
      apiKey: 'test-key',
      timeout: const Duration(milliseconds: 5),
      client: MockClient((_) => response.future),
    );
    addTearDown(api.close);

    await expectLater(api.fetchCat(), throwsA(apiError('слишком долго')));
    response.complete(jsonResponse([catJson()]));
  });
}
