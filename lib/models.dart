class Breed {
  const Breed({
    required this.id,
    required this.name,
    required this.description,
    this.origin = '',
    this.temperament = '',
    this.lifeSpan = '',
    this.facts = const {},
  });

  final String id;
  final String name;
  final String description;
  final String origin;
  final String temperament;
  final String lifeSpan;
  final Map<String, String> facts;

  factory Breed.fromJson(Map<String, dynamic> json) {
    const mainFields = {
      'id',
      'name',
      'description',
      'origin',
      'temperament',
      'life_span',
      'species_id',
      'reference_image_id',
    };
    final facts = <String, String>{};
    for (final entry in json.entries) {
      if (mainFields.contains(entry.key) || entry.value == null) {
        continue;
      }
      if (entry.key == 'weight' && entry.value is Map) {
        final weight = entry.value as Map;
        if (weight['metric'] != null) {
          facts['Вес, кг'] = weight['metric'].toString();
        }
        if (weight['imperial'] != null) {
          facts['Вес, фунты'] = weight['imperial'].toString();
        }
      } else if (entry.value is String ||
          entry.value is num ||
          entry.value is bool) {
        final value = entry.value.toString().trim();
        if (value.isNotEmpty) {
          facts[_labels[entry.key] ?? entry.key.replaceAll('_', ' ')] = value;
        }
      }
    }
    return Breed(
      id: _requiredString(json, 'id'),
      name: _requiredString(json, 'name'),
      description: _requiredString(json, 'description'),
      origin: _optionalString(json, 'origin'),
      temperament: _optionalString(json, 'temperament'),
      lifeSpan: _optionalString(json, 'life_span'),
      facts: Map.unmodifiable(facts),
    );
  }
}

class Cat {
  const Cat({required this.id, required this.imageUrl, required this.breed});

  final String id;
  final String imageUrl;
  final Breed breed;

  factory Cat.fromJson(Map<String, dynamic> json) {
    final breeds = json['breeds'];
    if (breeds is! List ||
        breeds.isEmpty ||
        breeds.first is! Map<String, dynamic>) {
      throw const FormatException('Нет породы');
    }
    final imageUrl = _requiredString(json, 'url');
    final uri = Uri.tryParse(imageUrl);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const FormatException('Неверный адрес изображения');
    }
    return Cat(
      id: _requiredString(json, 'id'),
      imageUrl: imageUrl,
      breed: Breed.fromJson(breeds.first as Map<String, dynamic>),
    );
  }
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Неверное поле $key');
  }
  return value;
}

String _optionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return '';
  }
  if (value is! String) {
    throw FormatException('Неверное поле $key');
  }
  return value;
}

const _labels = {
  'alt_names': 'Другие названия',
  'breed_group': 'Группа пород',
  'history': 'История',
  'adaptability': 'Адаптивность (0–5)',
  'affection_level': 'Ласковость (0–5)',
  'child_friendly': 'Отношение к детям (0–5)',
  'dog_friendly': 'Отношение к собакам (0–5)',
  'energy_level': 'Активность (0–5)',
  'grooming': 'Уход за шерстью (0–5)',
  'health_issues': 'Склонность к болезням (0–5)',
  'intelligence': 'Интеллект (0–5)',
  'shedding_level': 'Линька (0–5)',
  'social_needs': 'Потребность в общении (0–5)',
  'stranger_friendly': 'Отношение к незнакомцам (0–5)',
  'vocalisation': 'Разговорчивость (0–5)',
  'experimental': 'Экспериментальная порода (0/1)',
  'hairless': 'Без шерсти (0/1)',
  'natural': 'Естественная порода (0/1)',
  'rare': 'Редкая порода (0/1)',
  'rex': 'Кудрявая шерсть (0/1)',
  'suppressed_tail': 'Короткий хвост (0/1)',
  'short_legs': 'Короткие лапы (0/1)',
  'hypoallergenic': 'Гипоаллергенность (0/1)',
  'indoor': 'Домашнее содержание (0/1)',
  'lap': 'Любит сидеть на коленях (0/1)',
  'wikipedia_url': 'Wikipedia',
  'vetstreet_url': 'Vetstreet',
  'vcahospitals_url': 'VCA Hospitals',
  'cfa_url': 'CFA',
  'country_code': 'Код страны',
  'country_codes': 'Коды стран',
};
