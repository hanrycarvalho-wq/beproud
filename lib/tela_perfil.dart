import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'modal_configuracoes.dart';
import 'patentes.dart';

class TelaPerfil extends StatefulWidget {
  const TelaPerfil({super.key});

  @override
  State<TelaPerfil> createState() => _TelaPerfilState();
}

class _TelaPerfilState extends State<TelaPerfil> {
  final _supabase = Supabase.instance.client;
  String _nome = '';
  String _email = '';
  int _xpSemanal = 0;
  int _diasSeguidos = 1;
  int _tarefasConcluidas = 0;
  int _totalTarefas = 0;
  int _minutosFocados = 0;
  bool _ocultarProdutividade = false;

  // Dados do Review Semanal (últimos 7 dias)
  int _semanaTotalTarefas = 0;
  int _semanaConcluidas = 0;
  int _semanaMinutosFocados = 0;
  Map<String, int> _tempoPorCategoria = {};

  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregarEstatisticas();
  }

  Future<void> _carregarEstatisticas() async {
    setState(() => _carregando = true);
    try {
      final user = _supabase.auth.currentUser!;
      final perfil = await _supabase
          .from('perfis')
          .select()
          .eq('id', user.id)
          .single();

      final tarefas = await _supabase
          .from('tarefas')
          .select('concluida, tempo_focado_minutos, criada_em, categoria')
          .eq('usuario_id', user.id);

      final limiteSemana = DateTime.now().subtract(const Duration(days: 7));

      int concluidas = 0;
      int minutos = 0;
      int semTotal = 0;
      int semConcluidas = 0;
      int semMinutos = 0;
      final Map<String, int> catTempo = {};

      for (final t in tarefas) {
        final ehConcluida = t['concluida'] == true;
        final tempo = (t['tempo_focado_minutos'] ?? 0) as int;

        if (ehConcluida) concluidas++;
        minutos += tempo;

        final criadaStr = t['criada_em']?.toString();
        final dt = criadaStr != null ? DateTime.tryParse(criadaStr)?.toLocal() : null;
        if (dt != null && !dt.isBefore(limiteSemana)) {
          semTotal++;
          if (ehConcluida) semConcluidas++;
          semMinutos += tempo;
          final cat = (t['categoria'] ?? 'Outros').toString();
          if (tempo > 0) catTempo[cat] = (catTempo[cat] ?? 0) + tempo;
        }
      }

      if (mounted) {
        setState(() {
          _nome = perfil['nome'] ?? 'Estudante';
          _email = perfil['email'] ?? (user.email ?? '');
          _xpSemanal = (perfil['xp_semanal'] ?? 0) as int;
          _diasSeguidos = (perfil['dias_seguidos'] ?? 1) as int;
          _ocultarProdutividade = perfil['ocultar_produtividade'] == true;
          _totalTarefas = tarefas.length;
          _tarefasConcluidas = concluidas;
          _minutosFocados = minutos;
          _semanaTotalTarefas = semTotal;
          _semanaConcluidas = semConcluidas;
          _semanaMinutosFocados = semMinutos;
          _tempoPorCategoria = catTempo;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao carregar perfil: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  void _abrirConfiguracoes() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ModalConfiguracoes(
        nomeAtual: _nome,
        ocultarProdutividade: _ocultarProdutividade,
        aoAtualizarPerfil: _carregarEstatisticas,
      ),
    );
  }

  Widget _cardMetrica(String titulo, String valor, IconData icone, Color cor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF251742),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icone, color: cor, size: 26),
          const SizedBox(height: 10),
          Text(
            valor,
            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 2),
          Text(titulo, style: const TextStyle(color: Color(0xFFE2D9F3), fontSize: 12)),
        ],
      ),
    );
  }

  Widget _badgeConquista(String titulo, String desc, IconData icone, bool desbloqueada) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF251742),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: desbloqueada ? const Color(0xFF8B5CF6) : Colors.transparent,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: desbloqueada ? const Color(0xFF8B5CF6) : const Color(0xFF160D28),
            child: Icon(icone, color: desbloqueada ? Colors.white : Colors.white24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: TextStyle(
                    color: desbloqueada ? Colors.white : Colors.white54,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(desc, style: const TextStyle(color: Color(0xFFE2D9F3), fontSize: 12)),
              ],
            ),
          ),
          Icon(
            desbloqueada ? Icons.verified : Icons.lock_outline,
            color: desbloqueada ? const Color(0xFF10B981) : Colors.white24,
            size: 20,
          ),
        ],
      ),
    );
  }

  Widget _itemReview(String label, String valor, IconData icone, Color cor) {
    return Expanded(
      child: Column(
        children: [
          Icon(icone, color: cor, size: 22),
          const SizedBox(height: 6),
          Text(
            valor,
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFE2D9F3), fontSize: 11),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nivel = (_xpSemanal ~/ 100) + 1;
    final progressoNivel = (_xpSemanal % 100) / 100.0;
    final patente = obterPatentePorDias(_diasSeguidos);
    final precisaoSemanal = _semanaTotalTarefas > 0
        ? ((_semanaConcluidas / _semanaTotalTarefas) * 100).round()
        : 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Meu Perfil',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF251742),
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Atualizar dados',
            icon: const Icon(Icons.refresh, color: Color(0xFFA78BFA)),
            onPressed: _carregarEstatisticas,
          ),
          IconButton(
            tooltip: 'Configurações',
            icon: const Icon(Icons.settings_outlined, color: Color(0xFFE2D9F3)),
            onPressed: _abrirConfiguracoes,
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF8B5CF6)))
          : RefreshIndicator(
              onRefresh: _carregarEstatisticas,
              color: const Color(0xFF8B5CF6),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF251742),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      children: [
                        AvatarComMolduraPatente(
                          inicial: _nome,
                          diasSeguidos: _diasSeguidos,
                          raio: 36,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          _nome,
                          style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(_email, style: const TextStyle(color: Color(0xFFE2D9F3), fontSize: 13)),
                        const SizedBox(height: 6),
                        Text(
                          'Patente ${patente.nome} • $_diasSeguidos ${_diasSeguidos == 1 ? 'dia seguido' : 'dias seguidos'}',
                          style: TextStyle(color: patente.corPrimaria, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                        if (!_ocultarProdutividade) ...[
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Nível $nivel', style: const TextStyle(color: Color(0xFFA78BFA), fontWeight: FontWeight.bold)),
                              Text(
                                '${_xpSemanal % 100} / 100 XP para o próximo nível',
                                style: const TextStyle(color: Color(0xFFE2D9F3), fontSize: 12),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: progressoNivel,
                              minHeight: 8,
                              backgroundColor: const Color(0xFF160D28),
                              color: const Color(0xFF8B5CF6),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  if (_ocultarProdutividade)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFF251742),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.3)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.visibility_off, color: Color(0xFFA78BFA), size: 28),
                          SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Produtividade oculta', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                SizedBox(height: 2),
                                Text(
                                  'Métricas, Ranking e Feed estão ocultos. Altere em Configurações (ícone de engrenagem acima).',
                                  style: TextStyle(color: Color(0xFFE2D9F3), fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFF251742),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.35)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.insights, color: Color(0xFF38BDF8), size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Review Semanal (últimos 7 dias)',
                                style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              _itemReview('Tempo focado', '$_semanaMinutosFocados min', Icons.timer, const Color(0xFF38BDF8)),
                              _itemReview('Tarefas feitas', '$_semanaConcluidas / $_semanaTotalTarefas', Icons.task_alt, const Color(0xFF10B981)),
                              _itemReview('Precisão', '$precisaoSemanal%', Icons.track_changes, const Color(0xFFF59E0B)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.35,
                      children: [
                        _cardMetrica('XP Semanal', '$_xpSemanal XP', Icons.bolt, const Color(0xFFA78BFA)),
                        _cardMetrica('Ofensiva', '$_diasSeguidos dias', Icons.local_fire_department, const Color(0xFFF59E0B)),
                        _cardMetrica('Concluídas', '$_tarefasConcluidas / $_totalTarefas', Icons.check_circle, const Color(0xFF10B981)),
                        _cardMetrica('Tempo Focado', '$_minutosFocados min', Icons.timer, const Color(0xFF38BDF8)),
                      ],
                    ),
                  ],

                  const SizedBox(height: 24),
                  const Text('Conquistas', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  _badgeConquista('Primeiro Passo', 'Conclua pelo menos 1 tarefa', Icons.star, _tarefasConcluidas >= 1),
                  _badgeConquista('Mente Focada', 'Acumule 25 minutos no Modo Foco', Icons.psychology, _minutosFocados >= 25),
                  _badgeConquista('Produtividade em Alta', 'Alcance 100 XP semanais', Icons.emoji_events, _xpSemanal >= 100),
                    // Tarefas
                    _badgeConquista('No Ritmo', 'Conclua 5 tarefas', Icons.task_alt, _tarefasConcluidas >= 5),
                    _badgeConquista('Executor', 'Conclua 15 tarefas', Icons.check_circle, _tarefasConcluidas >= 15),
                    _badgeConquista('Incansável', 'Conclua 30 tarefas', Icons.verified, _tarefasConcluidas >= 30),
                    _badgeConquista('Máquina de Fazer', 'Conclua 50 tarefas', Icons.military_tech, _tarefasConcluidas >= 50),
                    _badgeConquista('Centurião', 'Conclua 100 tarefas', Icons.workspace_premium, _tarefasConcluidas >= 100),
                    // Tempo de Foco
                    _badgeConquista('Imersão', 'Acumule 60 minutos no Modo Foco', Icons.timer, _minutosFocados >= 60),
                    _badgeConquista('Fluxo Profundo', 'Acumule 180 minutos (3h) de foco', Icons.self_improvement, _minutosFocados >= 180),
                    _badgeConquista('Maratonista', 'Acumule 300 minutos (5h) de foco', Icons.bolt, _minutosFocados >= 300),
                    _badgeConquista('Lenda do Foco', 'Acumule 600 minutos (10h) de foco', Icons.auto_awesome, _minutosFocados >= 600),
                    // Ofensiva (Dias seguidos)
                    _badgeConquista('Faísca', 'Alcance 3 dias seguidos de ofensiva', Icons.local_fire_department, _diasSeguidos >= 3),
                    _badgeConquista('Semana de Ouro', 'Alcance 7 dias seguidos de ofensiva', Icons.whatshot, _diasSeguidos >= 7),
                    _badgeConquista('Hábito de Aço', 'Alcance 14 dias seguidos de ofensiva', Icons.shield, _diasSeguidos >= 14),
                    _badgeConquista('Disciplina Pura', 'Alcance 30 dias seguidos de ofensiva', Icons.diamond_outlined, _diasSeguidos >= 30),
                    // XP Semanal
                    _badgeConquista('Elite Semanal', 'Alcance 300 XP semanais', Icons.trending_up, _xpSemanal >= 300),
                    _badgeConquista('Imparável', 'Alcance 500 XP semanais', Icons.rocket_launch, _xpSemanal >= 500),
                ],
              ),
            ),
    );
  }
}


