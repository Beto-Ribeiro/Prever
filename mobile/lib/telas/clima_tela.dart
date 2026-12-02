import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'exportador_import.dart';
import 'clima_detalhe_tela.dart';
import 'icone_clima.dart';
import '../controles/controle_acessibilidade.dart';
import '../services/google_weather_service.dart';

class _EntradaCacheClima {
  final Map<String, dynamic> dados;
  final DateTime expiraEm;

  const _EntradaCacheClima(this.dados, this.expiraEm);

  bool get valido => DateTime.now().isBefore(expiraEm);
}

class ClimaTela extends StatefulWidget {
  final Function(int)? onChangePage;

  const ClimaTela({super.key, this.onChangePage});

  @override
  State<ClimaTela> createState() => _ClimaTelaState();
}

class _ClimaTelaState extends State<ClimaTela> {
  final TextEditingController cidadeController = TextEditingController();
  final GoogleWeatherService _weatherService = GoogleWeatherService();
  final List<Map<String, dynamic>> historicoClima = [];

  static final Map<String, _EntradaCacheClima> _cacheClima = {};
  static const Duration _ttlCache = Duration(minutes: 5);
  static const Duration _timeoutRede = Duration(seconds: 12);

  String get apiKey {
    final weatherKey = dotenv.env['GOOGLE_WEATHER_API_KEY']?.trim() ?? '';
    if (weatherKey.isNotEmpty) return weatherKey;
    return (dotenv.env['GOOGLE_MAPS_API_KEY'] ?? '').trim();
  }

  bool _carregandoLocalizacao = false;
  bool _carregandoBusca = false;

  @override
  void initState() {
    super.initState();
    buscarClimaPorLocalizacao();
  }

  @override
  void dispose() {
    cidadeController.dispose();
    super.dispose();
  }

  Map<String, dynamic> _paraMapaRegistro(ClimaResultado r) {
    return {
      'cidade': r.cidade,
      'temperatura': r.temperatura,
      'descricao': r.descricao,
      'id': r.tipoCondicao,
      'icone': r.icone,
      'previsao': r.previsaoHoraria,
      'sensacaoTermica': r.sensacaoTermica,
      'umidade': r.umidade,
      'vento': r.vento,
      'chanceChuva': r.chanceChuva,
    };
  }

  Future<void> buscarClima() async {
    final cidadeBusca = cidadeController.text.trim();
    if (cidadeBusca.isEmpty || _carregandoBusca) return;
    if (apiKey.isEmpty) {
      _mostrarErro(
        'Chave da API de clima (GOOGLE_WEATHER_API_KEY) não configurada.',
      );
      return;
    }

    final chaveCache = 'cidade:${cidadeBusca.toLowerCase()}';
    final emCache = _cacheClima[chaveCache];
    if (emCache != null && emCache.valido) {
      _inserirMapaResultado(emCache.dados);
      return;
    }

    setState(() => _carregandoBusca = true);

    try {
      final resultado = await _weatherService
          .buscarPorCidade(cidadeBusca, apiKey: apiKey)
          .timeout(_timeoutRede);

      if (!mounted) return;

      if (resultado != null) {
        final registro = _paraMapaRegistro(resultado);
        _cacheClima[chaveCache] = _EntradaCacheClima(
          registro,
          DateTime.now().add(_ttlCache),
        );
        _inserirMapaResultado(registro);
      } else {
        _adicionarResultado(
          cidade: cidadeBusca,
          temperatura: '--°',
          descricao: 'Cidade não encontrada',
        );
      }
    } on TimeoutException {
      if (mounted) {
        _mostrarErro('Tempo esgotado ao consultar o clima. Tente novamente.');
      }
    } catch (_) {
      if (mounted) {
        _mostrarErro(
          'Erro ao consultar o clima. Verifique sua conexão ou chave da API.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _carregandoBusca = false);
      }
    }
  }

  Future<void> buscarClimaPorLocalizacao() async {
    if (apiKey.isEmpty || _carregandoLocalizacao) {
      if (apiKey.isEmpty) {
        _mostrarErro(
          'Chave da API de clima (GOOGLE_WEATHER_API_KEY) não configurada.',
        );
      }
      return;
    }

    setState(() => _carregandoLocalizacao = true);

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) _mostrarErro('Serviço de localização desativado');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (mounted) _mostrarErro('Permissão de localização negada');
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (mounted) _mostrarErro('Permissão permanentemente negada');
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
        ),
      ).timeout(_timeoutRede);

      final chaveCache =
          'geo:${position.latitude.toStringAsFixed(2)},${position.longitude.toStringAsFixed(2)}';
      final emCache = _cacheClima[chaveCache];
      if (emCache != null && emCache.valido) {
        if (mounted) {
          cidadeController.clear();
          _inserirMapaResultado(emCache.dados);
        }
        return;
      }

      final resultado = await _weatherService
          .buscarPorCoordenadas(
            lat: position.latitude,
            lon: position.longitude,
            apiKey: apiKey,
          )
          .timeout(_timeoutRede);

      if (!mounted) return;

      cidadeController.clear();
      final registro = _paraMapaRegistro(resultado);
      _cacheClima[chaveCache] = _EntradaCacheClima(
        registro,
        DateTime.now().add(_ttlCache),
      );
      _inserirMapaResultado(registro);
    } on TimeoutException {
      if (mounted) {
        _mostrarErro('Tempo esgotado ao consultar o clima da localização.');
      }
    } catch (_) {
      if (mounted) {
        _mostrarErro('Erro ao obter clima da localização');
      }
    } finally {
      if (mounted) {
        setState(() => _carregandoLocalizacao = false);
      }
    }
  }

  void _inserirMapaResultado(Map<String, dynamic> registro) {
    if (!mounted) return;
    setState(() {
      historicoClima.removeWhere(
        (item) =>
            (item['cidade'] as String? ?? '').isNotEmpty &&
            item['cidade'] == registro['cidade'],
      );
      historicoClima.insert(0, Map<String, dynamic>.from(registro));
      if (historicoClima.length > 20) {
        historicoClima.removeRange(20, historicoClima.length);
      }
    });
  }

  void _adicionarResultado({
    required String cidade,
    required String temperatura,
    required String descricao,
    String? id,
    String? icone,
    List<Map<String, String>>? previsao,
  }) {
    if (!mounted) return;
    setState(() {
      historicoClima.insert(0, {
        'cidade': cidade,
        'temperatura': temperatura,
        'descricao': descricao,
        'id': id ?? '',
        'icone': icone ?? '',
        'previsao': previsao ?? <Map<String, String>>[],
      });
      if (historicoClima.length > 20) {
        historicoClima.removeRange(20, historicoClima.length);
      }
    });
  }

  void _mostrarErro(String mensagem) {
    _adicionarResultado(
      cidade: '',
      temperatura: '--°',
      descricao: mensagem,
    );
  }

  void _abrirDetalhe(Map<String, dynamic> resultado) {
    final List<Map<String, String>> previsao =
        (resultado['previsao'] as List<Map<String, String>>?) ??
        <Map<String, String>>[];

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ClimaDetalheTela(
          cidade: resultado['cidade'] as String? ?? '',
          temperatura: resultado['temperatura'] as String? ?? '',
          descricao: resultado['descricao'] as String? ?? '',
          idAtual: resultado['id'] as String?,
          iconeAtual: resultado['icone'] as String?,
          previsaoHoraria: previsao.isNotEmpty ? previsao : null,
          sensacaoTermica: resultado['sensacaoTermica'] as String?,
          umidade: resultado['umidade'] as String?,
          vento: resultado['vento'] as String?,
          chanceChuva: resultado['chanceChuva'] as String?,
          onChangePage: widget.onChangePage,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final acessibilidade = context.watch<AccessibilityController>();

    return Scaffold(
      backgroundColor: acessibilidade.fundo,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 25),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: cidadeController,
                      decoration: InputDecoration(
                        hintText: 'Buscar por cidade',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _carregandoBusca
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                        ),
                      ),
                      onSubmitted: (_) => buscarClima(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _carregandoLocalizacao
                      ? const Padding(
                          padding: EdgeInsets.all(8.0),
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          ),
                        )
                      : IconButton(
                          icon: const Icon(Icons.location_on, size: 35),
                          onPressed: () {
                            cidadeController.clear();
                            buscarClimaPorLocalizacao();
                          },
                        ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                'Buscas recentes',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                  color: acessibilidade.corPrimaria,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 100),
                  itemCount: historicoClima.length,
                  itemBuilder: (context, index) {
                    final resultado = historicoClima[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 15),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(25),
                          onTap: () => _abrirDetalhe(resultado),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: acessibilidade.corSecundaria,
                              borderRadius: BorderRadius.circular(25),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        resultado['cidade'] as String? ?? '',
                                        style: TextStyle(
                                          fontSize: 18,
                                          color: acessibilidade.corPrimaria,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        resultado['temperatura'] as String? ??
                                            '',
                                        style: TextStyle(
                                          fontSize: 50,
                                          fontWeight: FontWeight.bold,
                                          color: acessibilidade.corPrimaria,
                                        ),
                                      ),
                                      Text(
                                        resultado['descricao'] as String? ?? '',
                                        style: TextStyle(
                                          fontSize: 18,
                                          color: acessibilidade.corPrimaria,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Icon(
                                  iconeParaClima(
                                    icone: resultado['icone'] as String?,
                                    id: resultado['id'] as String?,
                                    descricao:
                                        resultado['descricao'] as String?,
                                  ),
                                  size: 80,
                                  color: acessibilidade.corPrimaria,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
