import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TelaFeed extends StatefulWidget {
  const TelaFeed({super.key});

  @override
  State<TelaFeed> createState() => _TelaFeedState();
}

class _TelaFeedState extends State<TelaFeed> {
  final _supabase = Supabase.instance.client;
  var _atividades = [];
  final _aplaudidos = <int>{};
  bool _carregando = true;
  bool _privacidadeAtiva = false;

  @override
  void initState() {
    super.initState();
    _carregarFeed();
  }

  Future<void> _carregarFeed() async {
    setState(() => _carregando = true);
    try {
      final userId = _supabase.auth.currentUser!.id;

      // 0. Verifica se o usuário ocultou a própria produtividade
      final meuPerfil = await _supabase
          .from('perfis')
          .select('ocultar_produtividade')
          .eq('id', userId)
          .single();

      if (meuPerfil['ocultar_produtividade'] == true) {
        if (mounted) {
          setState(() {
            _privacidadeAtiva = true;
            _atividades = [];
          });
        }
        return;
      }

      _privacidadeAtiva = false;

      // 1. Busca IDs dos amigos aceitos + o próprio usuário
      final amizades = await _supabase
          .from('amizades')
          .select()
          .eq('status', 'aceito')
          .or('solicitante_id.eq.$userId,destinatario_id.eq.$userId');

      final idsVisiveis = <String>{userId};
      for (final a in amizades) {
        final sol = a['solicitante_id'].toString();
        final dest = a['destinatario_id'].toString();
        idsVisiveis.add(sol == userId ? dest : sol);
      }

      // 2. Busca nomes e filtra quem não ocultou produtividade
      final perfis = await _supabase
          .from('perfis')
          .select('id, nome, ocultar_produtividade')
          .inFilter('id', idsVisiveis.toList());

      final mapaNomes = <String, String>{};
      final idsPermitidos = <String>[];
      for (final p in perfis) {
        if (p['ocultar_produtividade'] != true) {
          final pid = p['id'].toString();
          mapaNomes[pid] = p['nome'] ?? 'Usuário';
          idsPermitidos.add(pid);
        }
      }

      if (idsPermitidos.isEmpty) {
        if (mounted) setState(() => _atividades = []);
        return;
      }

      // 3. Busca APENAS tarefas públicas de HOJE
      final agora = DateTime.now();
      final inicioHoje = DateTime(agora.year, agora.month, agora.day);

      final tarefasPublicas = await _supabase
          .from('tarefas')
          .select()
          .eq('publica', true)
          .inFilter('usuario_id', idsPermitidos)
          .gte('criada_em', inicioHoje.toUtc().toIso8601String())
          .order('criada_em', ascending: false)
          .limit(40);

      final listaMontada = tarefasPublicas.map((t) {
        final autorId = t['usuario_id'].toString();
        return {
          ...t,
          'autor_nome': autorId == userId
              ? '${mapaNomes[autorId] ?? 'Você'} (Você)'
              : (mapaNomes[autorId] ?? 'Amigo'),
          'sou_eu': autorId == userId,
        };
      }).toList();

      if (mounted) {
        setState(() => _atividades = listaMontada);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao carregar feed: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  String _tempoRelativo(String? iso) {
    if (iso == null) return 'Agora';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return 'Agora';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Agora mesmo';
    if (diff.inMinutes < 60) return 'Há ${diff.inMinutes} min';
    return 'Há ${diff.inHours} h';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Feed da Comunidade',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF251742),
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Atualizar feed',
            icon: const Icon(Icons.refresh, color: Color(0xFFA78BFA)),
            onPressed: _carregarFeed,
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF8B5CF6)))
          : _privacidadeAtiva
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: const Color(0xFF251742),
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.4)),
                          ),
                          child: const Icon(Icons.visibility_off_outlined, size: 48, color: Color(0xFFA78BFA)),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Feed oculto',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Você ativou a opção de ocultar sua produtividade.\n\nPara ver o Feed da Comunidade novamente, desative essa opção em Perfil > Configurações.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Color(0xFFE2D9F3), fontSize: 14),
                        ),
                        const SizedBox(height: 24),
                        OutlinedButton.icon(
                          onPressed: _carregarFeed,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFA78BFA),
                            side: const BorderSide(color: Color(0xFFA78BFA)),
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Verificar novamente'),
                        ),
                      ],
                    ),
                  ),
                )
              : _atividades.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.public, size: 64, color: Color(0xFF4C3575)),
                            SizedBox(height: 12),
                            Text(
                              'Nenhuma atividade pública hoje.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Color(0xFFE2D9F3), fontSize: 16),
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Ative a opção "Tarefa pública" ao criar uma tarefa de hoje para compartilhar aqui.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Color(0xFFA78BFA), fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _carregarFeed,
                      color: const Color(0xFF8B5CF6),
                      child: ListView.builder(
                        padding: const EdgeInsets.all(20),
                        itemCount: _atividades.length,
                        itemBuilder: (context, index) {
                          final item = _atividades[index];
                          final id = item['id'] as int;
                          final concluida = item['concluida'] == true;
                          final minutosFocados = (item['tempo_focado_minutos'] ?? 0) as int;
                          final aplaudiu = _aplaudidos.contains(id);

                          return Card(
                            color: const Color(0xFF251742),
                            margin: const EdgeInsets.only(bottom: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: concluida
                                    ? const Color(0xFF10B981).withValues(alpha: 0.4)
                                    : const Color(0xFF8B5CF6).withValues(alpha: 0.25),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 18,
                                        backgroundColor: const Color(0xFF8B5CF6),
                                        child: Text(
                                          (item['autor_nome'] as String)[0].toUpperCase(),
                                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item['autor_nome'],
                                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                                            ),
                                            Text(
                                              _tempoRelativo(item['criada_em']?.toString()),
                                              style: const TextStyle(color: Color(0xFFE2D9F3), fontSize: 11),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: concluida
                                              ? const Color(0xFF10B981).withValues(alpha: 0.2)
                                              : const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          concluida ? 'Concluída' : 'Em andamento',
                                          style: TextStyle(
                                            color: concluida ? const Color(0xFF10B981) : const Color(0xFFA78BFA),
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    item['titulo'],
                                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF160D28),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          item['categoria'] ?? 'Geral',
                                          style: const TextStyle(color: Color(0xFFA78BFA), fontSize: 12),
                                        ),
                                      ),
                                      if (minutosFocados > 0) ...[
                                        const SizedBox(width: 8),
                                        Row(
                                          children: [
                                            const Icon(Icons.timer, size: 14, color: Color(0xFFF59E0B)),
                                            const SizedBox(width: 4),
                                            Text(
                                              '$minutosFocados min focados',
                                              style: const TextStyle(color: Color(0xFFE2D9F3), fontSize: 12),
                                            ),
                                          ],
                                        ),
                                      ],
                                      const Spacer(),
                                      InkWell(
                                        onTap: () {
                                          setState(() {
                                            if (aplaudiu) {
                                              _aplaudidos.remove(id);
                                            } else {
                                              _aplaudidos.add(id);
                                            }
                                          });
                                        },
                                        borderRadius: BorderRadius.circular(20),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: aplaudiu ? const Color(0xFF8B5CF6) : const Color(0xFF160D28),
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                aplaudiu ? Icons.favorite : Icons.favorite_border,
                                                size: 15,
                                                color: aplaudiu ? Colors.white : const Color(0xFFA78BFA),
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                aplaudiu ? 'Apoiado!' : 'Apoiar',
                                                style: TextStyle(
                                                  color: aplaudiu ? Colors.white : const Color(0xFFE2D9F3),
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
