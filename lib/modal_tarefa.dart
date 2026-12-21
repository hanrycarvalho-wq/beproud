import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'categorias.dart';

class ModalTarefa extends StatefulWidget {
  final dynamic tarefaExistente;
  final VoidCallback aoSalvar;

  const ModalTarefa({
    super.key,
    this.tarefaExistente,
    required this.aoSalvar,
  });

  @override
  State<ModalTarefa> createState() => _ModalTarefaState();
}

class _ModalTarefaState extends State<ModalTarefa> {
  int _blocos = 1;
  final _supabase = Supabase.instance.client;
  final _tituloController = TextEditingController();
  final _tempoController = TextEditingController();
  final _buscaCategoriaController = TextEditingController();

  String _buscaCategoria = '';
  String _unidadeTempo = 'min'; // 'min' ou 'h'
  String _categoria = 'Estudo';
  String _prioridade = 'Média';
  String _recorrencia = 'nenhuma'; // 'nenhuma', 'diaria', 'uteis', 'personalizada'
  List<int> _diasSemana = []; // 1=Seg ... 7=Dom
  DateTime? _prazo;
  bool _publica = false;
  bool _salvando = false;

  final _prioridades = ['Baixa', 'Média', 'Alta'];
  final _mapaDias = const [
    {'dia': 1, 'label': 'Seg'},
    {'dia': 2, 'label': 'Ter'},
    {'dia': 3, 'label': 'Qua'},
    {'dia': 4, 'label': 'Qui'},
    {'dia': 5, 'label': 'Sex'},
    {'dia': 6, 'label': 'Sáb'},
    {'dia': 7, 'label': 'Dom'},
  ];

  bool get _modoEdicao => widget.tarefaExistente != null;

  @override
  void initState() {
    super.initState();
    if (_modoEdicao) {
      final t = widget.tarefaExistente;
      _tituloController.text = t['titulo'] ?? '';
      _categoria = kCategoriasBeProud.contains(t['categoria']) ? t['categoria'] : 'Estudo';
      _prioridade = _prioridades.contains(t['prioridade']) ? t['prioridade'] : 'Média';
      _publica = t['publica'] == true;
      _recorrencia = (t['recorrencia'] ?? 'nenhuma').toString();
      if (t['dias_semana'] is List) {
        _diasSemana = (t['dias_semana'] as List).map((e) => e as int).toList();
      }
      if (t['prazo'] != null) {
        _prazo = DateTime.tryParse(t['prazo'].toString());
      }
      final est = t['tempo_estimado_minutos'];
      if (est != null && est is int && est > 0) {
        if (est % 60 == 0) {
          _tempoController.text = (est ~/ 60).toString();
          _unidadeTempo = 'h';
        } else {
          _tempoController.text = est.toString();
          _unidadeTempo = 'min';
        }
      }
    }
  }

  @override
  void dispose() {
    _tituloController.dispose();
    _tempoController.dispose();
    _buscaCategoriaController.dispose();
    super.dispose();
  }

  Future<void> _selecionarPrazo() async {
    final agora = DateTime.now();
    final escolhida = await showDatePicker(
      context: context,
      initialDate: _prazo ?? agora,
      firstDate: DateTime(agora.year - 1),
      lastDate: DateTime(agora.year + 5),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFF8B5CF6),
              onPrimary: Colors.white,
              surface: Color(0xFF251742),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (escolhida != null) {
      setState(() => _prazo = escolhida);
    }
  }

  Future<void> _salvarTarefa() async {
    final titulo = _tituloController.text.trim();
    if (titulo.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dê um título para a sua tarefa.'),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    if (_recorrencia == 'personalizada' && _diasSemana.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecione pelo menos um dia da semana para repetir.'),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    final valorTempo = int.tryParse(_tempoController.text.trim());
    final int? tempoEstimadoMin = (valorTempo != null && valorTempo > 0)
        ? (_unidadeTempo == 'h' ? valorTempo * 60 : valorTempo)
        : null;

    List<int>? diasParaSalvar;
    if (_recorrencia == 'uteis') {
      diasParaSalvar = [1, 2, 3, 4, 5];
    } else if (_recorrencia == 'personalizada') {
      diasParaSalvar = List<int>.from(_diasSemana)..sort();
    } else {
      diasParaSalvar = null;
    }

    setState(() => _salvando = true);
    try {
      final userId = _supabase.auth.currentUser!.id;
      final dados = {
        'usuario_id': userId,
        'titulo': titulo,
        'categoria': _categoria,
        'prioridade': _prioridade,
        'prazo': _prazo?.toIso8601String(),
        'publica': _publica,
        'tempo_estimado_minutos': tempoEstimadoMin,
        'recorrencia': _recorrencia,
        'dias_semana': diasParaSalvar,
      };

      if (_modoEdicao) {
        await _supabase
            .from('tarefas')
            .update(dados)
            .eq('id', widget.tarefaExistente['id']);
      } else {
        if (_blocos > 1) {
          final tituloBase = (dados['titulo'] ?? '').toString().trim();
          dados['titulo'] = '$tituloBase [0/$_blocos]';
        }
        await _supabase.from('tarefas').insert(dados);
      }

      widget.aoSalvar();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao salvar tarefa: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Color _corPrioridade(String p) {
    if (p == 'Alta') return const Color(0xFFEF4444);
    if (p == 'Média') return const Color(0xFFF59E0B);
    return const Color(0xFF10B981);
  }

  Widget _chipRecorrencia(String valor, String label) {
    final selecionada = _recorrencia == valor;
    return ChoiceChip(
      label: Text(label),
      selected: selecionada,
      onSelected: (_) => setState(() => _recorrencia = valor),
      selectedColor: const Color(0xFF8B5CF6),
      backgroundColor: const Color(0xFF251742),
      labelStyle: TextStyle(
        color: selecionada ? Colors.white : const Color(0xFFE2D9F3),
        fontWeight: selecionada ? FontWeight.bold : FontWeight.normal,
        fontSize: 12,
      ),
      side: BorderSide.none,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final termo = _buscaCategoria.trim().toLowerCase();
    final categoriasFiltradas = termo.isEmpty
        ? kCategoriasBeProud
        : kCategoriasBeProud.where((c) => c.toLowerCase().contains(termo)).toList();

    return Container(
      padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottomInset),
      decoration: const BoxDecoration(
        color: Color(0xFF1E1236),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFF4C3575),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _modoEdicao ? 'Editar Tarefa' : 'Nova Tarefa',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Color(0xFFE2D9F3)),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _tituloController,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'O que você precisa fazer?',
                labelStyle: const TextStyle(color: Color(0xFFE2D9F3)),
                hintText: 'Ex: Estudar IHC para a prova',
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: const Color(0xFF251742),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Categoria',
                  style: TextStyle(color: Color(0xFFE2D9F3), fontWeight: FontWeight.w600),
                ),
                Text(
                  'Selecionada: $_categoria',
                  style: const TextStyle(color: Color(0xFFA78BFA), fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _buscaCategoriaController,
              onChanged: (val) => setState(() => _buscaCategoria = val),
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Buscar categoria (ex: Treino, Lazer...)',
                hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                prefixIcon: const Icon(Icons.search, color: Color(0xFFA78BFA), size: 20),
                suffixIcon: _buscaCategoria.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Colors.white54, size: 18),
                        onPressed: () {
                          _buscaCategoriaController.clear();
                          setState(() => _buscaCategoria = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: const Color(0xFF251742),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 135),
              child: SingleChildScrollView(
                child: categoriasFiltradas.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Nenhuma categoria encontrada.',
                          style: TextStyle(color: Colors.white54, fontSize: 13),
                        ),
                      )
                    : Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: categoriasFiltradas.map((cat) {
                          final selecionada = _categoria == cat;
                          return ChoiceChip(
                            label: Text(cat),
                            selected: selecionada,
                            onSelected: (_) => setState(() => _categoria = cat),
                            selectedColor: const Color(0xFF8B5CF6),
                            backgroundColor: const Color(0xFF251742),
                            labelStyle: TextStyle(
                              color: selecionada ? Colors.white : const Color(0xFFE2D9F3),
                              fontWeight: selecionada ? FontWeight.bold : FontWeight.normal,
                              fontSize: 13,
                            ),
                            side: BorderSide.none,
                          );
                        }).toList(),
                      ),
              ),
            ),
            const SizedBox(height: 20),
            const Divider(height: 28, color: Colors.white12),
            const Text(
              'Prioridade',
              style: TextStyle(color: Color(0xFFE2D9F3), fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Row(
              children: _prioridades.map((prio) {
                final selecionada = _prioridade == prio;
                final cor = _corPrioridade(prio);
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: SizedBox(
                        width: double.infinity,
                        child: Text(prio, textAlign: TextAlign.center),
                      ),
                      selected: selecionada,
                      onSelected: (_) => setState(() => _prioridade = prio),
                      selectedColor: cor.withValues(alpha: 0.25),
                      backgroundColor: const Color(0xFF251742),
                      labelStyle: TextStyle(
                        color: selecionada ? cor : const Color(0xFFE2D9F3),
                        fontWeight: FontWeight.bold,
                      ),
                      side: BorderSide(
                        color: selecionada ? cor : Colors.transparent,
                        width: 1.5,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            const Divider(height: 28, color: Colors.white12),
            const Text(
              'Repetição',
              style: TextStyle(color: Color(0xFFE2D9F3), fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _chipRecorrencia('nenhuma', 'Não repetir'),
                _chipRecorrencia('diaria', 'Todo dia'),
                _chipRecorrencia('uteis', 'Seg a Sex'),
                _chipRecorrencia('personalizada', 'Personalizado'),
              ],
            ),
            if (_recorrencia == 'personalizada') ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _mapaDias.map((item) {
                  final dia = item['dia'] as int;
                  final label = item['label'] as String;
                  final ativo = _diasSemana.contains(dia);
                  return FilterChip(
                    label: Text(label),
                    selected: ativo,
                    onSelected: (sel) {
                      setState(() {
                        if (sel) {
                          _diasSemana.add(dia);
                        } else {
                          _diasSemana.remove(dia);
                        }
                      });
                    },
                    selectedColor: const Color(0xFF8B5CF6),
                    backgroundColor: const Color(0xFF251742),
                    checkmarkColor: Colors.white,
                    labelStyle: TextStyle(
                      color: ativo ? Colors.white : const Color(0xFFE2D9F3),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                    side: BorderSide.none,
                  );
                }).toList(),
              ),
            ],
            const Divider(height: 28, color: Colors.white12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _tempoController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Estimativa (opcional)',
                      labelStyle: const TextStyle(color: Color(0xFFE2D9F3)),
                      hintText: 'Ex: 30 ou 2',
                      hintStyle: const TextStyle(color: Colors.white38),
                      prefixIcon: const Icon(Icons.schedule, color: Color(0xFFA78BFA)),
                      filled: true,
                      fillColor: const Color(0xFF251742),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('min'),
                  selected: _unidadeTempo == 'min',
                  onSelected: (_) => setState(() => _unidadeTempo = 'min'),
                  selectedColor: const Color(0xFF8B5CF6),
                  backgroundColor: const Color(0xFF251742),
                  labelStyle: TextStyle(
                    color: _unidadeTempo == 'min' ? Colors.white : const Color(0xFFE2D9F3),
                    fontWeight: FontWeight.bold,
                  ),
                  side: BorderSide.none,
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: const Text('h'),
                  selected: _unidadeTempo == 'h',
                  onSelected: (_) => setState(() => _unidadeTempo = 'h'),
                  selectedColor: const Color(0xFF8B5CF6),
                  backgroundColor: const Color(0xFF251742),
                  labelStyle: TextStyle(
                    color: _unidadeTempo == 'h' ? Colors.white : const Color(0xFFE2D9F3),
                    fontWeight: FontWeight.bold,
                  ),
                  side: BorderSide.none,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF251742),
                borderRadius: BorderRadius.circular(14),
              ),
              child: SwitchListTile(
                value: _publica,
                onChanged: (val) => setState(() => _publica = val),
                activeThumbColor: const Color(0xFF8B5CF6),
                title: const Text(
                  'Tarefa pública',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Compartilhar conquista no Feed dos amigos',
                  style: TextStyle(color: Color(0xFFE2D9F3), fontSize: 12),
                ),
                secondary: const Icon(Icons.public, color: Color(0xFFA78BFA)),
              ),
            ),
            const SizedBox(height: 24),
            if (!_modoEdicao) ...[
              const SizedBox(height: 12),
              const Divider(height: 28, color: Colors.white12),
            const Text(
                'Fracionar em blocos (ex: Parte 1 de 3)',
                style: TextStyle(color: Color(0xFFE2D9F3), fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [1, 2, 3, 4, 5].map((qtd) {
                  final selecionado = _blocos == qtd;
                  return ChoiceChip(
                    label: Text(qtd == 1 ? '1x (Normal)' : '${qtd}x'),
                    selected: selecionado,
                    onSelected: (_) => setState(() => _blocos = qtd),
                    selectedColor: const Color(0xFF8B5CF6),
                    backgroundColor: const Color(0xFF251742),
                    labelStyle: TextStyle(
                      color: selecionado ? Colors.white : const Color(0xFFE2D9F3),
                      fontWeight: FontWeight.bold,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
            ],
            ElevatedButton(
              onPressed: _salvando ? null : _salvarTarefa,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF8B5CF6),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _salvando
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : Text(
                      _modoEdicao ? 'Salvar Alterações' : 'Criar Tarefa',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}




