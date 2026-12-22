import 'banco_local.dart';
import 'package:flutter/services.dart';
import 'sincronia_foco.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TelaFoco extends StatefulWidget {
  const TelaFoco({super.key});

  @override
  State<TelaFoco> createState() => _TelaFocoState();
}

class _TelaFocoState extends State<TelaFoco> with WidgetsBindingObserver {
  final _supabase = Supabase.instance.client;
  var _tarefasPendentes = [];
  dynamic _tarefaSelecionada;
  int _minutosEscolhidos = 25;
  int _segundosRestantes = 25 * 60;
  bool _rodando = false;
  bool _modoDescanso = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _inicializar();
  }

  Future<void> _inicializar() async {
    await _carregarTarefasPendentes();
    await _restaurarEstadoPomodoro();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _restaurarEstadoPomodoro();
      if (!_rodando) _carregarTarefasPendentes();
    }
  }

  Future<void> _restaurarEstadoPomodoro() async {
    try {
      final estado = await BancoLocal.lerEstadoPomodoro();
      final rodando = estado['rodando'] as bool;
      final emDescanso = estado['em_descanso'] as bool;
      final minutos = await HomeWidget.getWidgetData<int>('pomo_minutos', defaultValue: 25) ?? 25;
      final segSalvos = await HomeWidget.getWidgetData<int>('pomo_seg_restantes', defaultValue: minutos * 60) ?? (minutos * 60);
      final fimMsStr = await HomeWidget.getWidgetData<String>('pomo_fim_ms_str', defaultValue: '0') ?? '0';
      final fimMs = int.tryParse(fimMsStr) ?? 0;

      _timer?.cancel();

      if (rodando && fimMs > 0) {
        final agoraMs = DateTime.now().millisecondsSinceEpoch;
        final restante = ((fimMs - agoraMs) / 1000).ceil();

        if (restante > 0) {
          if (mounted) {
            setState(() {
              _minutosEscolhidos = minutos.clamp(5, 60);
              _segundosRestantes = restante;
              _rodando = true;
              _modoDescanso = emDescanso;
            });
          }
          _iniciarTickerLocal();
        } else {
          if (mounted) {
            setState(() {
              _minutosEscolhidos = minutos.clamp(5, 60);
              _segundosRestantes = 0;
              _rodando = false;
            _modoDescanso = emDescanso;
            });
          }
          await _finalizarSessaoFoco(concluidoTotal: true);
        }
      } else {
        if (mounted) {
          setState(() {
            _minutosEscolhidos = minutos.clamp(5, 60);
            _segundosRestantes = segSalvos > 0 ? segSalvos : (minutos * 60);
            _rodando = false;
            _modoDescanso = emDescanso;
          });
        }
      }
    } catch (_) {
      // Se houver algum dado antigo incompatível, não fecha o app
    }
  }

  Future<void> _salvarEstadoWidget({
    required bool rodando,
    required int minutos,
    required int segRestantes,
    required int fimMs,
  }) async {
    try {
      await BancoLocal.salvarEstadoPomodoro(
        rodando: rodando,
        emDescanso: _modoDescanso,
        minutos: minutos,
        segRestantes: segRestantes,
        fimMs: fimMs,
        tarefaId: _tarefaSelecionada != null ? (_tarefaSelecionada['id'] as num).toInt() : -1,
        tarefaTitulo: _tarefaSelecionada != null ? _tarefaSelecionada['titulo'].toString() : 'Foco livre',
      );
    } catch (_) {}
  }

  void _iniciarTickerLocal() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_segundosRestantes > 0) {
        if (mounted) setState(() => _segundosRestantes--);
      } else {
        _finalizarSessaoFoco(concluidoTotal: true);
      }
    });
  }

  bool _ehDeHojeOuRecorrenteHoje(dynamic t, DateTime agora, DateTime inicioHoje) {
    final criadaStr = t['criada_em']?.toString();
    final dt = criadaStr != null ? DateTime.tryParse(criadaStr)?.toLocal() : null;
    if (dt != null && !dt.isBefore(inicioHoje)) return true;

    final recorrencia = (t['recorrencia'] ?? 'nenhuma').toString();
    final diaSemanaHoje = agora.weekday;
    if (recorrencia == 'diaria') return true;
    if (recorrencia == 'uteis') return diaSemanaHoje >= 1 && diaSemanaHoje <= 5;
    if (recorrencia == 'personalizada' && t['dias_semana'] is List) {
      final dias = (t['dias_semana'] as List).map((e) => e as int).toList();
      return dias.contains(diaSemanaHoje);
    }
    return dt == null;
  }

  Future<void> _carregarTarefasPendentes() async {
    try {
      final userId = _supabase.auth.currentUser!.id;
      final dados = await _supabase
          .from('tarefas')
          .select()
          .eq('usuario_id', userId)
          .eq('concluida', false)
          .order('criada_em', ascending: false);

      final agora = DateTime.now();
      final inicioHoje = DateTime(agora.year, agora.month, agora.day);
      final apenasHoje = dados
          .where((t) => _ehDeHojeOuRecorrenteHoje(t, agora, inicioHoje))
          .toList();

      if (mounted) {
        setState(() {
          _tarefasPendentes = apenasHoje;
          if (_tarefasPendentes.isNotEmpty) {
            final aindaExiste = _tarefaSelecionada != null &&
                _tarefasPendentes.any((t) => t['id'] == _tarefaSelecionada['id']);
            if (!aindaExiste) {
              _tarefaSelecionada = _tarefasPendentes.first;
            }
          } else {
            _tarefaSelecionada = null;
          }
        });
      }
    } catch (_) {}
  }

  void _definirTempo(int minutos) {
    if (_rodando) return;
    setState(() {
      _minutosEscolhidos = minutos;
      _segundosRestantes = minutos * 60;
    });
    _salvarEstadoWidget(
      rodando: false,
      minutos: _minutosEscolhidos,
      segRestantes: _segundosRestantes,
      fimMs: 0,
    );
  }

  void _alternarTimer() {
    if (_rodando) {
      _timer?.cancel();
      setState(() => _rodando = false);
      _salvarEstadoWidget(
        rodando: false,
        minutos: _minutosEscolhidos,
        segRestantes: _segundosRestantes,
        fimMs: 0,
      );
    } else {
      if (_segundosRestantes <= 0) _segundosRestantes = _minutosEscolhidos * 60;
      final fimMs = DateTime.now().millisecondsSinceEpoch + (_segundosRestantes * 1000);
      setState(() => _rodando = true);
      _salvarEstadoWidget(
        rodando: true,
        minutos: _minutosEscolhidos,
        segRestantes: _segundosRestantes,
        fimMs: fimMs,
      );
      _iniciarTickerLocal();
    }
  }

  Future<void> _confirmarEncerramento() async {
    _timer?.cancel();
    setState(() => _rodando = false);

    final escolha = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1A102E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Encerrar bloco de foco?',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Seja honesto com você mesmo — o progresso real vale mais que o XP.',
                style: TextStyle(color: Color(0xFFB8A9D4), fontSize: 13),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.pop(ctx, 'concluir'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.verified_outlined),
                  label: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Encerrei genuinamente a tarefa', style: TextStyle(fontWeight: FontWeight.bold)),
                      Text(
                        'Cumpri o que me propus de verdade, sem pular etapas.',
                        style: TextStyle(fontSize: 11, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.pop(ctx, 'sem_concluir'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    side: const BorderSide(color: Colors.redAccent),
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.stop_circle_outlined),
                  label: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Encerrar sem concluir', style: TextStyle(fontWeight: FontWeight.bold)),
                      Text(
                        'Vou parar por aqui e tentar de novo depois.',
                        style: TextStyle(fontSize: 11, color: Colors.white60),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (escolha == 'concluir') {
      await _finalizarSessaoFoco(concluidoTotal: true);
    } else if (escolha == 'sem_concluir') {
      await _finalizarSessaoFoco(concluidoTotal: false);
    }
  }

  Future<void> _confirmarPularDescanso() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF251742),
        title: const Text('Pular descanso?', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Tem certeza de que quer pular o descanso? Pausas ajudam a manter o foco.',
          style: TextStyle(color: Color(0xFFE2D9F3)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Continuar descanso', style: TextStyle(color: Color(0xFFA78BFA))),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Sim, pular', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmar == true) {
      await HomeWidget.saveWidgetData<bool>('pomo_em_descanso', false);
      if (mounted) setState(() => _modoDescanso = false);
      _resetarTimer();
    }
  }

  void _resetarTimer() {
    _timer?.cancel();
    setState(() {
      _segundosRestantes = _minutosEscolhidos * 60;
      _rodando = false;
    });
    _salvarEstadoWidget(
      rodando: false,
      minutos: _minutosEscolhidos,
      segRestantes: _segundosRestantes,
      fimMs: 0,
    );
  }

  static const _canalSom = MethodChannel('com.example.beproud/som');

  Future<void> _tocarSomPomodoro() async {
    try {
      final somAtivo = await HomeWidget.getWidgetData<bool>('cfg_som_pomodoro', defaultValue: true) ?? true;
      if (!somAtivo) return;
      await _canalSom.invokeMethod('tocarPomodoro');
    } catch (_) {}
  }

  Future<void> _finalizarSessaoFoco({required bool concluidoTotal}) async {
    _timer?.cancel();
    setState(() => _rodando = false);

    final totalSegundos = _minutosEscolhidos * 60;
    final segundosDecorridos = concluidoTotal ? totalSegundos : (totalSegundos - _segundosRestantes);

    if (segundosDecorridos <= 0) {
      _resetarTimer();
      return;
    }

    final proporcao = (segundosDecorridos / totalSegundos).clamp(0.0, 1.0);
    final xpGanho = concluidoTotal ? 25 : (25 * proporcao).round();
    final minutosRegistrar = (segundosDecorridos / 60).ceil();
    if (concluidoTotal) _tocarSomPomodoro();

    try {
      final userId = _supabase.auth.currentUser!.id;

      if (_tarefaSelecionada != null) {
        final tempoAtual = (_tarefaSelecionada['tempo_focado_minutos'] ?? 0) as int;
        await _supabase
            .from('tarefas')
            .update({'tempo_focado_minutos': tempoAtual + minutosRegistrar, if (concluidoTotal) 'concluida': true}).eq('id', _tarefaSelecionada['id']);
      }

      if (xpGanho > 0) {
        final perfil = await _supabase
            .from('perfis')
            .select('xp_semanal')
            .eq('id', userId)
            .single();
        final xpAtual = (perfil['xp_semanal'] ?? 0) as int;
        await _supabase
            .from('perfis')
            .update({'xp_semanal': xpAtual + xpGanho})
            .eq('id', userId);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              concluidoTotal
                  ? 'Sessão concluída! +$minutosRegistrar min registrados e +$xpGanho XP!'
                  : 'Sessão encerrada! +$minutosRegistrar min registrados e +$xpGanho XP proporcionais.',
            ),
            backgroundColor: concluidoTotal ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
          ),
        );
      }

      await HomeWidget.updateWidget(androidName: 'BeProudWidgetProvider');
      await HomeWidget.updateWidget(androidName: 'BeProudPomodoroWidgetProvider');
      _resetarTimer();
      _carregarTarefasPendentes();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar sessão: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  String _formatarRelogio(int totalSegundos) {
    final min = (totalSegundos ~/ 60).toString().padLeft(2, '0');
    final seg = (totalSegundos % 60).toString().padLeft(2, '0');
    return '$min:$seg';
  }

  @override
  Widget build(BuildContext context) {
    final totalSegundos = _minutosEscolhidos * 60;
    final progresso = totalSegundos > 0 ? _segundosRestantes / totalSegundos : 0.0;
    final iniciou = _segundosRestantes < totalSegundos;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Modo Foco',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF251742),
        elevation: 0,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF251742),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: _tarefasPendentes.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'Foco livre (nenhuma tarefa pendente hoje)',
                            style: TextStyle(color: Color(0xFFE2D9F3)),
                          ),
                        )
                      : DropdownButtonHideUnderline(
                          child: DropdownButton<dynamic>(
                            value: _tarefaSelecionada,
                            isExpanded: true,
                            dropdownColor: const Color(0xFF251742),
                            icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFFA78BFA)),
                            style: const TextStyle(color: Colors.white, fontSize: 15),
                            items: _tarefasPendentes.map((t) {
                              return DropdownMenuItem<dynamic>(
                                value: t,
                                child: Text(
                                  'Focar em: ${t['titulo']}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: _rodando
                                ? null
                                : (nova) {
                                    setState(() => _tarefaSelecionada = nova);
                                    _salvarEstadoWidget(
                                      rodando: _rodando,
                                      minutos: _minutosEscolhidos,
                                      segRestantes: _segundosRestantes,
                                      fimMs: 0,
                                    );
                                  },
                          ),
                        ),
                ),
                const SizedBox(height: 36),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 240,
                      height: 240,
                      child: CircularProgressIndicator(
                        value: progresso,
                        strokeWidth: 14,
                        strokeCap: StrokeCap.round,
                        backgroundColor: Colors.white12,
                        color: const Color(0xFF8B5CF6),
                      ),
                    ),
                    Column(
                      children: [
                        Text(
                          _formatarRelogio(_segundosRestantes),
                          style: const TextStyle(
                            fontSize: 52,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _rodando ? 'Mantenha o foco!' : (iniciou ? 'Pausado' : 'Pronto para começar'),
                          style: const TextStyle(color: Color(0xFFA78BFA), fontSize: 14),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF251742),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Duração do foco',
                            style: TextStyle(color: Color(0xFFE2D9F3), fontSize: 14),
                          ),
                          Text(
                            '$_minutosEscolhidos min',
                            style: const TextStyle(
                              color: Color(0xFFA78BFA),
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: _minutosEscolhidos.toDouble(),
                        min: 5,
                        max: 60,
                        divisions: 11,
                        label: '$_minutosEscolhidos min',
                        activeColor: const Color(0xFF8B5CF6),
                        inactiveColor: Colors.white12,
                        onChanged: (_rodando || iniciou)
                            ? null
                            : (valor) => _definirTempo(valor.round()),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [15, 25, 45, 60].map((min) {
                    final ativo = _minutosEscolhidos == min;
                    return ChoiceChip(
                      label: Text('$min min'),
                      selected: ativo,
                      onSelected: iniciou ? null : (_) => _definirTempo(min),
                      selectedColor: const Color(0xFF8B5CF6),
                      backgroundColor: const Color(0xFF251742),
                      labelStyle: TextStyle(
                        color: ativo ? Colors.white : const Color(0xFFE2D9F3),
                        fontWeight: FontWeight.bold,
                      ),
                      side: BorderSide.none,
                    );
                  }).toList(),
                ),
                const SizedBox(height: 28),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _alternarTimer,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _rodando ? const Color(0xFFF59E0B) : const Color(0xFF8B5CF6),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      icon: Icon(_rodando ? Icons.pause : Icons.play_arrow, size: 26),
                      label: Text(
                        _rodando ? 'Pausar' : (iniciou ? 'Retomar' : 'Iniciar Foco'),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (iniciou) ...[
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        onPressed: _confirmarEncerramento,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          side: const BorderSide(color: Colors.redAccent),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        icon: const Icon(Icons.stop_circle_outlined, size: 22),
                        label: const Text(
                          'Encerrar',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}







