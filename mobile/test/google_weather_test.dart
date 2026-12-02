import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prever/services/google_weather_service.dart';
import 'package:prever/telas/icone_clima.dart';

void main() {
  group('iconeParaClima - Google Weather types e legados', () {
    test('mapeia CLEAR de dia e de noite corretamente', () {
      expect(
        iconeParaClima(id: 'CLEAR', icone: 'd'),
        Icons.wb_sunny_outlined,
      );
      expect(
        iconeParaClima(id: 'CLEAR', icone: 'n'),
        Icons.nights_stay,
      );
      expect(
        iconeParaClima(id: 'MOSTLY_CLEAR', icone: 'n'),
        Icons.nights_stay,
      );
    });

    test(
      'mapeia condições de nuvens, chuva, garoa, tempestade, neve e vento',
      () {
        expect(iconeParaClima(id: 'CLOUDY'), Icons.cloud_outlined);
        expect(iconeParaClima(id: 'PARTLY_CLOUDY'), Icons.cloud_outlined);
        expect(iconeParaClima(id: 'MOSTLY_CLOUDY'), Icons.cloud_outlined);
        expect(iconeParaClima(id: 'LIGHT_RAIN'), Icons.grain);
        expect(iconeParaClima(id: 'SCATTERED_SHOWERS'), Icons.grain);
        expect(iconeParaClima(id: 'RAIN'), Icons.water_drop);
        expect(iconeParaClima(id: 'HEAVY_RAIN'), Icons.water_drop);
        expect(iconeParaClima(id: 'THUNDERSTORM'), Icons.flash_on);
        expect(iconeParaClima(id: 'HEAVY_SNOW'), Icons.ac_unit);
        expect(iconeParaClima(id: 'WINDY'), Icons.air);
      },
    );

    test(
      'mantém compatibilidade com IDs numéricos legados e fallback de texto',
      () {
        expect(
          iconeParaClima(id: '800', icone: '01d'),
          Icons.wb_sunny_outlined,
        );
        expect(
          iconeParaClima(id: '800', icone: '01n'),
          Icons.nights_stay,
        );
        expect(iconeParaClima(id: '500'), Icons.water_drop);
        expect(iconeParaClima(descricao: 'céu limpo'), Icons.wb_sunny_outlined);
        expect(iconeParaClima(descricao: 'chuva forte'), Icons.water_drop);
      },
    );
  });

  group('GoogleWeatherService parsers', () {
    test(
      'parseCurrentConditions extrai temperatura, descrição, período e extras',
      () {
        final payload = <String, dynamic>{
          'isDaytime': false,
          'weatherCondition': {
            'type': 'PARTLY_CLOUDY',
            'description': {
              'text': 'Parcialmente nublado',
              'languageCode': 'pt-BR',
            },
          },
          'temperature': {'degrees': 22.6, 'unit': 'CELSIUS'},
          'feelsLikeTemperature': {'degrees': 24.2, 'unit': 'CELSIUS'},
          'relativeHumidity': 78,
          'wind': {
            'speed': {'value': 14.4, 'unit': 'KILOMETERS_PER_HOUR'},
          },
          'precipitation': {
            'probability': {'percent': 35, 'type': 'RAIN'},
          },
        };

        final resultado = GoogleWeatherService.parseCurrentConditions(
          payload,
          cidade: 'Taubaté',
        );

        expect(resultado.cidade, 'Taubaté');
        expect(resultado.temperatura, '23°');
        expect(resultado.descricao, 'Parcialmente nublado');
        expect(resultado.tipoCondicao, 'PARTLY_CLOUDY');
        expect(resultado.icone, 'n');
        expect(resultado.sensacaoTermica, '24°');
        expect(resultado.umidade, '78%');
        expect(resultado.vento, '14 km/h');
        expect(resultado.chanceChuva, '35%');
      },
    );

    test(
      'parseHourlyForecast pula a hora corrente quando há >= 5 itens e retorna até 4',
      () {
        final payload = <String, dynamic>{
          'forecastHours': [
            {
              'displayDateTime': {'hours': 15},
              'isDaytime': true,
              'temperature': {'degrees': 26.1},
              'weatherCondition': {
                'type': 'CLEAR',
                'description': {'text': 'Ensolarado'},
              },
            },
            {
              'displayDateTime': {'hours': 16},
              'isDaytime': true,
              'temperature': {'degrees': 25.4},
              'weatherCondition': {
                'type': 'PARTLY_CLOUDY',
                'description': {'text': 'Parcialmente nublado'},
              },
            },
            {
              'displayDateTime': {'hours': 17},
              'isDaytime': true,
              'temperature': {'degrees': 23.7},
              'weatherCondition': {
                'type': 'LIGHT_RAIN',
                'description': {'text': 'Chuva leve'},
              },
            },
            {
              'displayDateTime': {'hours': 18},
              'isDaytime': false,
              'temperature': {'degrees': 21.2},
              'weatherCondition': {
                'type': 'CLOUDY',
                'description': {'text': 'Nublado'},
              },
            },
            {
              'displayDateTime': {'hours': 19},
              'isDaytime': false,
              'temperature': {'degrees': 19.8},
              'weatherCondition': {
                'type': 'CLEAR',
                'description': {'text': 'Céu limpo'},
              },
            },
            {
              'displayDateTime': {'hours': 20},
              'isDaytime': false,
              'temperature': {'degrees': 18.5},
              'weatherCondition': {
                'type': 'CLEAR',
                'description': {'text': 'Céu limpo'},
              },
            },
          ],
        };

        final previsao = GoogleWeatherService.parseHourlyForecast(payload);

        expect(previsao.length, 4);
        expect(previsao[0]['hora'], '16h');
        expect(previsao[0]['temperatura'], '25°');
        expect(previsao[0]['id'], 'PARTLY_CLOUDY');
        expect(previsao[0]['icone'], 'd');
        expect(previsao[1]['hora'], '17h');
        expect(previsao[1]['id'], 'LIGHT_RAIN');
        expect(previsao[2]['hora'], '18h');
        expect(previsao[2]['icone'], 'n');
        expect(previsao[3]['hora'], '19h');
        expect(previsao[3]['temperatura'], '20°');
        expect(previsao[3]['icone'], 'n');
      },
    );
  });
}
