import 'dart:convert';
import 'package:http/http.dart' as http;

/// Resultado consolidado de clima atual e previsão horária retornado pelo
/// [GoogleWeatherService].
class ClimaResultado {
  final String cidade;
  final String temperatura;
  final String descricao;
  final String tipoCondicao;
  final String icone;
  final List<Map<String, String>> previsaoHoraria;
  final String? sensacaoTermica;
  final String? umidade;
  final String? vento;
  final String? chanceChuva;

  const ClimaResultado({
    required this.cidade,
    required this.temperatura,
    required this.descricao,
    required this.tipoCondicao,
    required this.icone,
    required this.previsaoHoraria,
    this.sensacaoTermica,
    this.umidade,
    this.vento,
    this.chanceChuva,
  });
}

/// Serviço para consulta de clima atual e previsão horária via Google Maps
/// Platform Weather API (`weather.googleapis.com/v1`), com geocodificação dupla
/// (Google Geocoding com fallback gratuito).
class GoogleWeatherService {
  static const String _weatherBaseUrl = 'https://weather.googleapis.com/v1';
  static const String _googleGeocodeUrl =
      'https://maps.googleapis.com/maps/api/geocode/json';
  static const String _openMeteoGeocodeUrl =
      'https://geocoding-api.open-meteo.com/v1/search';
  static const String _nominatimReverseUrl =
      'https://nominatim.openstreetmap.org/reverse';

  final http.Client _client;

  GoogleWeatherService({http.Client? client})
    : _client = client ?? http.Client();

  /// Busca clima e previsão horária para o nome de uma cidade.
  /// Retorna `null` se a cidade não for encontrada.
  Future<ClimaResultado?> buscarPorCidade(
    String cidade, {
    required String apiKey,
  }) async {
    final geo = await _geocodificarCidade(cidade, apiKey: apiKey);
    if (geo == null) return null;

    return buscarPorCoordenadas(
      lat: geo.lat,
      lon: geo.lon,
      apiKey: apiKey,
      nomeCidadeOverride: geo.nome,
    );
  }

  /// Busca clima atual e previsão horária diretamente por coordenadas.
  Future<ClimaResultado> buscarPorCoordenadas({
    required double lat,
    required double lon,
    required String apiKey,
    String? nomeCidadeOverride,
  }) async {
    final currentUri = Uri.parse(
      '$_weatherBaseUrl/currentConditions:lookup'
      '?key=${Uri.encodeQueryComponent(apiKey)}'
      '&location.latitude=$lat'
      '&location.longitude=$lon'
      '&unitsSystem=METRIC'
      '&languageCode=pt-BR',
    );

    final hourlyUri = Uri.parse(
      '$_weatherBaseUrl/forecast/hours:lookup'
      '?key=${Uri.encodeQueryComponent(apiKey)}'
      '&location.latitude=$lat'
      '&location.longitude=$lon'
      '&hours=6'
      '&unitsSystem=METRIC'
      '&languageCode=pt-BR',
    );

    final Future<http.Response> currentFuture = _client.get(currentUri);
    final Future<http.Response?> hourlyFuture = _client
        .get(hourlyUri)
        .then<http.Response?>((r) => r)
        .catchError((_) => null);
    final Future<String> cidadeFuture = nomeCidadeOverride != null
        ? Future.value(nomeCidadeOverride)
        : _geocodificacaoReversa(lat, lon, apiKey: apiKey);

    final currentResponse = await currentFuture;
    final hourlyResponse = await hourlyFuture;
    final cidade = await cidadeFuture;

    if (currentResponse.statusCode != 200) {
      throw Exception(
        _extrairMensagemErro(
          currentResponse.statusCode,
          currentResponse.body,
        ),
      );
    }

    final Map<String, dynamic> currentJson =
        jsonDecode(currentResponse.body) as Map<String, dynamic>;

    List<Map<String, String>> previsao = [];
    if (hourlyResponse != null && hourlyResponse.statusCode == 200) {
      try {
        final Map<String, dynamic> hourlyJson =
            jsonDecode(hourlyResponse.body) as Map<String, dynamic>;
        previsao = parseHourlyForecast(hourlyJson);
      } catch (_) {
        previsao = [];
      }
    }

    return parseCurrentConditions(
      currentJson,
      cidade: cidade,
      previsaoHoraria: previsao,
    );
  }

  /// Faz o parsing do payload JSON de `currentConditions:lookup`.
  static ClimaResultado parseCurrentConditions(
    Map<String, dynamic> json, {
    required String cidade,
    List<Map<String, String>> previsaoHoraria = const [],
  }) {
    final tempNum = (json['temperature'] as Map?)?['degrees'] as num?;
    final String temperatura = tempNum != null ? '${tempNum.round()}°' : '--°';

    final condition = json['weatherCondition'] as Map?;
    final String tipoCondicao = condition?['type']?.toString() ?? '';
    final String descricao =
        (condition?['description'] as Map?)?['text']?.toString() ?? '';

    final bool isDaytime = json['isDaytime'] != false;
    final String icone = isDaytime ? 'd' : 'n';

    final feelsNum = (json['feelsLikeTemperature'] as Map?)?['degrees'] as num?;
    final String? sensacaoTermica = feelsNum != null
        ? '${feelsNum.round()}°'
        : null;

    final humidityNum = json['relativeHumidity'] as num?;
    final String? umidade = humidityNum != null
        ? '${humidityNum.round()}%'
        : null;

    final windSpeedNum =
        ((json['wind'] as Map?)?['speed'] as Map?)?['value'] as num?;
    final String? vento = windSpeedNum != null
        ? '${windSpeedNum.round()} km/h'
        : null;

    final precipPercentNum =
        ((json['precipitation'] as Map?)?['probability'] as Map?)?['percent']
            as num?;
    final String? chanceChuva = precipPercentNum != null
        ? '${precipPercentNum.round()}%'
        : null;

    return ClimaResultado(
      cidade: cidade,
      temperatura: temperatura,
      descricao: descricao,
      tipoCondicao: tipoCondicao,
      icone: icone,
      previsaoHoraria: previsaoHoraria,
      sensacaoTermica: sensacaoTermica,
      umidade: umidade,
      vento: vento,
      chanceChuva: chanceChuva,
    );
  }

  /// Faz o parsing do payload JSON de `forecast/hours:lookup`, retornando até
  /// 4 horários futuros.
  static List<Map<String, String>> parseHourlyForecast(
    Map<String, dynamic> json,
  ) {
    final List<dynamic>? rawList = json['forecastHours'] as List<dynamic>?;
    if (rawList == null || rawList.isEmpty) return [];

    // O primeiro item costuma representar a hora corrente; se houver 5 ou mais
    // itens, pulamos o índice 0 para mostrar os próximos 4 horários.
    final int inicio = rawList.length >= 5 ? 1 : 0;
    final List<Map<String, String>> resultado = [];

    for (int i = inicio; i < rawList.length && resultado.length < 4; i++) {
      final item = rawList[i];
      if (item is! Map) continue;

      final String hora = _formatarHoraItem(item);
      final tempNum = (item['temperature'] as Map?)?['degrees'] as num?;
      final String temperatura = tempNum != null
          ? '${tempNum.round()}°'
          : '--°';

      final condition = item['weatherCondition'] as Map?;
      final String tipo = condition?['type']?.toString() ?? '';
      final String descricao =
          (condition?['description'] as Map?)?['text']?.toString() ?? '';
      final String icone = item['isDaytime'] == false ? 'n' : 'd';

      resultado.add({
        'hora': hora,
        'temperatura': temperatura,
        'descricao': descricao,
        'id': tipo,
        'icone': icone,
      });
    }

    return resultado;
  }

  static String _formatarHoraItem(Map<dynamic, dynamic> item) {
    final display = item['displayDateTime'] as Map?;
    final dynamic horasRaw = display?['hours'] ?? display?['hour'];
    if (horasRaw is num) {
      return '${horasRaw.toInt().toString().padLeft(2, '0')}h';
    }

    final String? startTime = (item['interval'] as Map?)?['startTime']
        ?.toString();
    if (startTime != null) {
      final parsed = DateTime.tryParse(startTime);
      if (parsed != null) {
        return '${parsed.toLocal().hour.toString().padLeft(2, '0')}h';
      }
    }

    return '--h';
  }

  Future<({double lat, double lon, String nome})?> _geocodificarCidade(
    String cidade, {
    required String apiKey,
  }) async {
    // 1. Tenta Google Geocoding API
    try {
      final uri = Uri.parse(
        '$_googleGeocodeUrl'
        '?address=${Uri.encodeQueryComponent(cidade)}'
        '&key=${Uri.encodeQueryComponent(apiKey)}'
        '&language=pt-BR',
      );
      final resp = await _client.get(uri);
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final results = data['results'] as List<dynamic>?;
        if (data['status'] == 'OK' && results != null && results.isNotEmpty) {
          final first = results.first as Map<String, dynamic>;
          final loc =
              (first['geometry'] as Map?)?['location'] as Map<String, dynamic>?;
          final lat = (loc?['lat'] as num?)?.toDouble();
          final lon = (loc?['lng'] as num?)?.toDouble();
          if (lat != null && lon != null) {
            final nome = _extrairNomeCidadeGoogle(first) ?? cidade;
            return (lat: lat, lon: lon, nome: nome);
          }
        }
      }
    } catch (_) {}

    // 2. Fallback: Open-Meteo Geocoding API (sem necessidade de habilitação extra)
    try {
      final uri = Uri.parse(
        '$_openMeteoGeocodeUrl'
        '?name=${Uri.encodeQueryComponent(cidade)}'
        '&count=1'
        '&language=pt'
        '&format=json',
      );
      final resp = await _client.get(uri);
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final results = data['results'] as List<dynamic>?;
        if (results != null && results.isNotEmpty) {
          final first = results.first as Map<String, dynamic>;
          final lat = (first['latitude'] as num?)?.toDouble();
          final lon = (first['longitude'] as num?)?.toDouble();
          final nome = first['name']?.toString();
          if (lat != null && lon != null) {
            return (
              lat: lat,
              lon: lon,
              nome: (nome != null && nome.isNotEmpty) ? nome : cidade,
            );
          }
        }
      }
    } catch (_) {}

    return null;
  }

  Future<String> _geocodificacaoReversa(
    double lat,
    double lon, {
    required String apiKey,
  }) async {
    // 1. Tenta Google Geocoding API
    try {
      final uri = Uri.parse(
        '$_googleGeocodeUrl'
        '?latlng=$lat,$lon'
        '&key=${Uri.encodeQueryComponent(apiKey)}'
        '&language=pt-BR'
        '&result_type=locality|administrative_area_level_2',
      );
      final resp = await _client.get(uri);
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final results = data['results'] as List<dynamic>?;
        if (data['status'] == 'OK' && results != null && results.isNotEmpty) {
          final first = results.first as Map<String, dynamic>;
          final nome = _extrairNomeCidadeGoogle(first);
          if (nome != null && nome.isNotEmpty) return nome;
        }
      }
    } catch (_) {}

    // 2. Fallback: Nominatim (OpenStreetMap)
    try {
      final uri = Uri.parse(
        '$_nominatimReverseUrl'
        '?format=jsonv2'
        '&lat=$lat'
        '&lon=$lon'
        '&accept-language=pt-BR',
      );
      final resp = await _client.get(
        uri,
        headers: const {'User-Agent': 'PreverApp/1.0'},
      );
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final addr = data['address'] as Map<String, dynamic>?;
        final cidade =
            addr?['city'] ??
            addr?['town'] ??
            addr?['municipality'] ??
            addr?['village'] ??
            data['name'];
        if (cidade != null && cidade.toString().trim().isNotEmpty) {
          return cidade.toString().trim();
        }
      }
    } catch (_) {}

    return 'Localização atual';
  }

  static String? _extrairNomeCidadeGoogle(Map<String, dynamic> result) {
    final components = result['address_components'] as List<dynamic>?;
    if (components != null) {
      String? admin2;
      for (final comp in components) {
        if (comp is! Map) continue;
        final types =
            (comp['types'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const [];
        final name = comp['long_name']?.toString();
        if (name == null || name.isEmpty) continue;
        if (types.contains('locality')) {
          return name;
        }
        if (types.contains('administrative_area_level_2')) {
          admin2 ??= name;
        }
      }
      if (admin2 != null) return admin2;
    }

    final formatted = result['formatted_address']?.toString();
    if (formatted != null && formatted.isNotEmpty) {
      return formatted.split(',').first.trim();
    }
    return null;
  }

  static String _extrairMensagemErro(int statusCode, String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] is Map) {
        final msg = (decoded['error'] as Map)['message']?.toString();
        if (msg != null && msg.isNotEmpty) {
          return 'Erro na Google Weather API ($statusCode): $msg';
        }
      }
    } catch (_) {}
    return 'Erro na Google Weather API (código $statusCode)';
  }
}
