import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

class CatApiException implements Exception {
  const CatApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class CatApi {
  CatApi({
    http.Client? client,
    String? apiKey,
    String? baseUrl,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client(),
       _apiKey = apiKey ?? const String.fromEnvironment('CAT_API_KEY'),
       _baseUrl =
           baseUrl ??
           const String.fromEnvironment(
             'CAT_API_BASE_URL',
             defaultValue: 'https://api.thecatapi.com/v1',
           );

  final http.Client _client;
  final String _apiKey;
  final String _baseUrl;
  final Duration timeout;

  Future<Cat> fetchCat() async {
    final data = await _get('images/search', {'has_breeds': '1', 'limit': '1'});
    if (data is! List) {
      throw const CatApiException(
        'Сервис прислал неверные данные о коте. Попробуйте ещё раз.',
      );
    }
    if (data.isEmpty) {
      throw const CatApiException('Сервис не нашёл кота. Попробуйте ещё раз.');
    }
    final value = data.first;
    if (value is! Map<String, dynamic>) {
      throw const CatApiException(
        'Сервис прислал неверные данные о коте. Попробуйте ещё раз.',
      );
    }
    final breeds = value['breeds'];
    if (breeds is! List || breeds.isEmpty) {
      throw const CatApiException(
        'У этого кота не указана порода. Попробуйте загрузить другого.',
      );
    }
    try {
      return Cat.fromJson(value);
    } on FormatException {
      throw const CatApiException(
        'Не удалось прочитать данные о коте. Попробуйте ещё раз.',
      );
    }
  }

  Future<List<Breed>> fetchBreeds() async {
    final data = await _get('breeds');
    if (data is! List) {
      throw const CatApiException(
        'Не удалось прочитать каталог пород. Попробуйте ещё раз.',
      );
    }
    if (data.isEmpty) {
      throw const CatApiException(
        'Каталог пород пока пуст. Попробуйте ещё раз.',
      );
    }
    try {
      return data
          .map((entry) {
            if (entry is! Map<String, dynamic>) {
              throw const FormatException('Неверная порода');
            }
            return Breed.fromJson(entry);
          })
          .toList(growable: false);
    } on FormatException {
      throw const CatApiException(
        'Не удалось прочитать каталог пород. Попробуйте ещё раз.',
      );
    }
  }

  Future<Object?> _get(String path, [Map<String, String>? query]) async {
    if (_apiKey.trim().isEmpty) {
      throw const CatApiException(
        'Не указан ключ TheCatAPI. Добавьте CAT_API_KEY при сборке приложения.',
      );
    }
    final base = Uri.tryParse(_baseUrl.trim());
    if (base == null ||
        base.scheme != 'https' ||
        base.host.isEmpty ||
        base.hasQuery ||
        base.hasFragment) {
      throw const CatApiException(
        'Неверный адрес сервиса. Проверьте CAT_API_BASE_URL при сборке.',
      );
    }
    final uri = Uri.parse(
      '${_baseUrl.trim().replaceAll(RegExp(r'/+$'), '')}/$path',
    ).replace(queryParameters: query);
    try {
      final request = http.Request('GET', uri)
        ..followRedirects = false
        ..headers.addAll({
          'x-api-key': _apiKey.trim(),
          'Accept': 'application/json',
        });
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const CatApiException(
          'Сервис не принял ключ API. Проверьте ключ при сборке приложения.',
        );
      }
      if (response.statusCode == 429) {
        throw const CatApiException(
          'Слишком много запросов. Подождите немного и повторите.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw const CatApiException(
          'Сервис котов временно недоступен. Попробуйте ещё раз.',
        );
      }
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on CatApiException {
      rethrow;
    } on TimeoutException {
      throw const CatApiException(
        'Сервис отвечает слишком долго. Проверьте интернет и повторите.',
      );
    } on FormatException {
      throw const CatApiException(
        'Сервис прислал повреждённые данные. Попробуйте ещё раз.',
      );
    } on Exception {
      throw const CatApiException(
        'Не удалось подключиться. Проверьте интернет и повторите.',
      );
    }
  }

  void close() => _client.close();
}
