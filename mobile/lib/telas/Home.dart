import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'exportador_import.dart';
import '../controles/controle_acessibilidade.dart';
import 'package:prever/telas/widgets/relatos_proximos.dart';
import 'package:prever/services/relatos_proximos_service.dart';

class Home extends StatefulWidget {
  final bool ativa;
  final ValueChanged<RelatoProximo>? onAbrirRelato;
  final Function(int) onChangePage;
  const Home({
    super.key,
    required this.title,
    required this.onChangePage,
    this.ativa = true,
    this.onAbrirRelato,
  });

  final String title;

  @override
  State<Home> createState() => _Home_State();
}

Future<void> Criar_SOS(
  BuildContext context, {
  required String usuarioId,
  required String localizacao,
  required String data,
  required String origem,
}) async {
  final supabase = Supabase.instance.client;

  try {
    await supabase.from('Relato').insert({
      'rel_cid_id': usuarioId,
      'rel_tipo_desastre': "SOS",
      'rel_descricao': "Auxílio",
      'rel_localizacao': localizacao,
      'rel_data_hora': data,
    });
  } catch (e) {
    debugPrint('Erro ao criar SOS: $e');
    // Verifica se o contexto ainda está montado antes de usar
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Erro ao enviar SOS. Tente novamente.'),
          duration: Duration(seconds: 3),
        ),
      );
    }
  }
}

//Message box para avisar que o relato foi enviado, ficou redundante.

class _Home_State extends State<Home> {
  bool _sosEnviado = false;
  bool _sosEnviando = false;

  final _SOSvalidateController = TextEditingController();

  final supabase = Supabase.instance.client;

  @override
  void dispose() {
    _SOSvalidateController.dispose();
    super.dispose();
  }

  Future<String?> _validarCpf(String textoEntrada, String userId) async {
    final textoDigitado = textoEntrada.trim();
    final cpfDigitadoLimpo = textoDigitado.replaceAll(RegExp(r'[^0-9]'), '');
    final currentUser = supabase.auth.currentUser;

    final data = await supabase
        .from('Cidadao')
        .select('cid_cpf')
        .eq('cid_id', userId)
        .maybeSingle();

    final String cpfCompleto = (data?['cid_cpf'] ?? '').toString();
    final String cpfLimpo = cpfCompleto.replaceAll(RegExp(r'[^0-9]'), '');

    if (cpfLimpo.length >= 3) {
      if (cpfDigitadoLimpo.length < 3) {
        return 'Digite os três primeiros dígitos do CPF.';
      }
      final bool confere =
          cpfLimpo == cpfDigitadoLimpo ||
          (cpfDigitadoLimpo.length == 3 &&
              cpfLimpo.startsWith(cpfDigitadoLimpo));
      if (!confere) {
        return 'Os dígitos não conferem com o CPF cadastrado.';
      }
      return null;
    }

    // Fallback para contas sem CPF cadastrado (ex.: Login com Google OAuth).
    final emailPrefixo = (currentUser?.email ?? '').trim().toLowerCase();
    if (textoDigitado.length < 3 ||
        !emailPrefixo.startsWith(textoDigitado.substring(0, 3).toLowerCase())) {
      return 'Confirme com os 3 primeiros caracteres do seu e-mail cadastrado.';
    }

    if (data == null) {
      try {
        await supabase.from('Cidadao').insert({'cid_id': userId});
      } catch (_) {}
    }

    return null;
  }

  Future<void> ValidacaoIdentidade(BuildContext context) async {
    _SOSvalidateController.clear();
    String? erroCpf;
    bool validando = false;

    final usuarioId = await showDialog<String>(
      context: context,
      barrierColor: Colors.black54,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, atualizarDialogo) => Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 25),
              width: 350,
              constraints: const BoxConstraints(minHeight: 300),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    mainAxisSize: MainAxisSize.max,
                    children: [
                      InkWell(
                        child: Icon(Icons.close),
                        onTap: () {
                          Navigator.pop(context);
                        },
                      ),
                    ],
                  ),
                  Text.rich(
                    TextSpan(
                      style: TextStyle(
                        fontSize: 20,
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                      ),
                      children: [
                        TextSpan(
                          text: "Insira os ",
                        ),

                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.red[900],
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              "TRÊS PRIMEIROS",
                              style: TextStyle(
                                fontSize: 20,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),

                        TextSpan(
                          text: " dígitos do seu CPF",
                        ),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),
                  Text(
                    "Precisamos confirmar sua identidade para emitir um alerta SOS",
                    style: TextStyle(fontSize: 12, color: Colors.black),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(
                    height: 25,
                  ),
                  SizedBox(
                    width: 200,
                    child: TextField(
                      textAlign: TextAlign.center,
                      textAlignVertical: TextAlignVertical.center,
                      controller: _SOSvalidateController,
                      maxLength: 14,
                      maxLines: 1,
                      enabled: !validando,
                      onChanged: (_) {
                        if (erroCpf != null) {
                          atualizarDialogo(() => erroCpf = null);
                        }
                      },
                      decoration: InputDecoration(
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.zero,
                        hintText: 'CPF...',
                        errorText: erroCpf,
                        errorMaxLines: 3,
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    mainAxisSize: MainAxisSize.max,
                    children: [
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red[900],
                        ),
                        onPressed: validando
                            ? null
                            : () async {
                                if (validando) return;
                                final userId = supabase.auth.currentUser?.id;
                                if (userId == null) {
                                  atualizarDialogo(
                                    () => erroCpf =
                                        'Entre na sua conta para enviar o SOS.',
                                  );
                                  return;
                                }
                                atualizarDialogo(() {
                                  validando = true;
                                  erroCpf = null;
                                });
                                String? erro;
                                try {
                                  erro = await _validarCpf(
                                    _SOSvalidateController.text,
                                    userId,
                                  );
                                } catch (_) {
                                  erro =
                                      'Não foi possível consultar o CPF. Tente novamente.';
                                }
                                if (!context.mounted ||
                                    ModalRoute.of(context)?.isCurrent != true) {
                                  return;
                                }
                                if (erro == null) {
                                  Navigator.pop(context, userId);
                                  return;
                                }
                                atualizarDialogo(() {
                                  validando = false;
                                  erroCpf = erro;
                                });
                              },
                        child: Text(
                          "Enviar",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (!mounted || usuarioId == null || _sosEnviando || _sosEnviado) return;

    setState(() {
      _sosEnviando = true;
    });
    _SOSvalidateController.clear();

    try {
      final Position posicao =
          await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
            ),
          ).timeout(
            const Duration(seconds: 12),
          );

      if (!mounted) return;

      final String pontoGeografico =
          'POINT(${posicao.longitude} ${posicao.latitude})';

      await Criar_SOS(
        this.context,
        usuarioId: usuarioId,
        localizacao: pontoGeografico,
        data: DateTime.now().toIso8601String(),
        origem: 'SOS',
      );

      if (mounted) {
        setState(() {
          _sosEnviado = true;
        });
      }
    } catch (e) {
      debugPrint('Erro ao obter localização para SOS: $e');
      if (mounted) {
        ScaffoldMessenger.of(this.context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível obter sua localização para enviar o SOS. Verifique o GPS.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _sosEnviando = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final acessibilidade = context.watch<AccessibilityController>();

    return Scaffold(
      backgroundColor: acessibilidade.fundo,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              mainAxisSize: MainAxisSize.max,
              children: [
                // Expanded é essencial aqui: ele diz ao
                // SingleChildScrollView exatamente quanto espaço vertical
                // está disponível. Sem isso, quando o conteúdo cresce
                // (letras grandes), ele extravasa por baixo da tela em
                // vez de rolar — foi essa a causa do "BOTTOM OVERFLOWED".
                Expanded(
                  child: SingleChildScrollView(
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.fromLTRB(0, 0, 0, 0),
                      child: Column(
                        children: [
                          // Reserva o espaço do avatar
                          // (ContainerPerfilSuperior tem height: 100) para
                          // o título nunca ficar atrás dele, mesmo com
                          // letras grandes.
                          SizedBox(height: 100),

                          // ── Título principal animado ──────────────────
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 500),
                            transitionBuilder: (child, animation) {
                              return FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, -0.2),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                ),
                              );
                            },
                            child: _sosEnviado
                                ? Container(
                                    key: const ValueKey('enviado'),
                                    width: double.infinity,
                                    alignment: Alignment.center,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    child: Text(
                                      "Auxílio solicitado!",
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 34,
                                        fontWeight: FontWeight.bold,
                                        color: acessibilidade.corPrimaria,
                                      ),
                                    ),
                                  )
                                : _sosEnviando
                                ? Column(
                                    key: const ValueKey('enviando'),
                                    children: [
                                      Container(
                                        width: double.infinity,
                                        alignment: Alignment.center,
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 16,
                                        ),
                                        child: Text(
                                          "Enviando SOS para",
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 34,
                                            fontWeight: FontWeight.bold,
                                            color: acessibilidade.corPrimaria,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        width: double.infinity,
                                        alignment: Alignment.center,
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 16,
                                        ),
                                        child: Text(
                                          "as autoridades",
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 34,
                                            fontWeight: FontWeight.bold,
                                            color: acessibilidade.corPrimaria,
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                : Column(
                                    key: const ValueKey('inicial'),
                                    children: [
                                      Container(
                                        width: double.infinity,
                                        alignment: Alignment.center,
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 16,
                                        ),
                                        child: Text(
                                          "Precisa de ajuda de",
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 34,
                                            fontWeight: FontWeight.bold,
                                            color: acessibilidade.corPrimaria,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        width: double.infinity,
                                        alignment: Alignment.center,
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 16,
                                        ),
                                        child: Text(
                                          "emergência?",
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 34,
                                            fontWeight: FontWeight.bold,
                                            color: acessibilidade.corPrimaria,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                          ),

                          // ── Subtítulo animado ──────────────────────────
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 400),
                            child: _sosEnviado
                                ? Container(
                                    key: const ValueKey('subEnviado'),
                                    width: double.infinity,
                                    alignment: Alignment.center,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 24,
                                    ),
                                    child: Text(
                                      "As autoridades estão a caminho",
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 18,
                                        color: acessibilidade.corSecundaria,
                                      ),
                                    ),
                                  )
                                : _sosEnviando
                                ? Container(
                                    key: const ValueKey('subEnviando'),
                                    width: double.infinity,
                                    alignment: Alignment.center,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 24,
                                    ),
                                    child: Text(
                                      "Por favor, aguarde alguns instantes.",
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 18,
                                        color: acessibilidade.corSecundaria,
                                      ),
                                    ),
                                  )
                                : Container(
                                    key: const ValueKey('subInicial'),
                                    width: double.infinity,
                                    alignment: Alignment.center,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 24,
                                    ),
                                    child: Text(
                                      "Pressione o botão abaixo para acioná-la",
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 18,
                                        color: acessibilidade.corSecundaria,
                                      ),
                                    ),
                                  ),
                          ),

                          SizedBox(height: 20),

                          // ── Botão SOS ───────────────────────────────────
                          AbsorbPointer(
                            absorbing: _sosEnviado,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(150),
                              onTap: _sosEnviado
                                  ? null
                                  : () => ValidacaoIdentidade(context),
                              child: Stack(
                                alignment: Alignment.center,
                                clipBehavior: Clip.none,
                                children: [
                                  AnimatedPositioned(
                                    duration: Duration(seconds: 2),
                                    curve: ElasticOutCurve(0.6),
                                    left: _sosEnviado ? -25 : 100,
                                    bottom: _sosEnviado ? -25 : 100,
                                    child: AnimatedContainer(
                                      duration: Duration(seconds: 1),
                                      curve: Curves.easeInOut,
                                      width: 70,
                                      height: 70,
                                      decoration: BoxDecoration(
                                        image: DecorationImage(
                                          image: AssetImage(
                                            "gfx/png/Image/chamadas.png",
                                          ),
                                        ),
                                        color: _sosEnviado
                                            ? Color.fromRGBO(
                                                80,
                                                80,
                                                80,
                                                0.4,
                                              )
                                            : _sosEnviando
                                            ? Colors.orangeAccent
                                            : acessibilidade.daltonismo
                                            ? Color(
                                                0xFFF4A261,
                                              ).withValues(alpha: 0.5)
                                            : Color.fromRGBO(
                                                200,
                                                0,
                                                0,
                                                0.5,
                                              ),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                                  // Anel externo — vermelho ou laranja (daltonismo)
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 600),
                                    curve: Curves.easeInOut,
                                    width: 300,
                                    height: 300,
                                    decoration: BoxDecoration(
                                      color: _sosEnviado
                                          ? Color.fromRGBO(
                                              80,
                                              80,
                                              80,
                                              0.4,
                                            )
                                          : _sosEnviando
                                          ? Colors.orangeAccent
                                          : acessibilidade.daltonismo
                                          ? Color(
                                              0xFFF4A261,
                                            ).withValues(alpha: 0.5)
                                          : Color.fromRGBO(
                                              200,
                                              0,
                                              0,
                                              0.5,
                                            ),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  // Círculo interno — vermelho ou laranja (daltonismo)
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 600),
                                    curve: Curves.easeInOut,
                                    width: 275,
                                    height: 275,
                                    decoration: BoxDecoration(
                                      color: _sosEnviado
                                          ? Color.fromRGBO(
                                              100,
                                              100,
                                              100,
                                              1,
                                            )
                                          : _sosEnviando
                                          ? Colors.orange
                                          : acessibilidade.daltonismo
                                          ? Color(0xFFF4A261)
                                          : Color.fromRGBO(225, 0, 0, 1),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  SvgPicture.asset(
                                    'gfx/svg/icons/btn_alert.svg',
                                    width: 225,
                                    colorFilter: _sosEnviado
                                        ? ColorFilter.mode(
                                            Color.fromRGBO(180, 180, 180, 1),
                                            BlendMode.srcIn,
                                          )
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // BOTÃO DO GUIA DE SOBREVIVÊNCIA
                          SizedBox(height: 40),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 30),
                            child: SizedBox(
                              width: double.infinity,
                              child: TextButton(
                                onPressed: () async {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => TelaSobrevivencia(),
                                    ),
                                  );
                                },
                                style: TextButton.styleFrom(
                                  backgroundColor: acessibilidade.corPrimaria,
                                  padding: EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(30),
                                  ),
                                ),
                                child: Text(
                                  'Acesse o Guia de Sobrevivência',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            height: 45,
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(18, 0, 18, 24),
                            child: RelatosProximos(
                              ativa: widget.ativa,
                              onAbrirRelato: widget.onAbrirRelato,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
