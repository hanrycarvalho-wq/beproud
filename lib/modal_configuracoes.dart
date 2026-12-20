import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart';

class ModalConfiguracoes extends StatefulWidget {
  final String nomeAtual;
  final bool ocultarProdutividade;
  final VoidCallback aoAtualizarPerfil;

  const ModalConfiguracoes({
    super.key,
    required this.nomeAtual,
    required this.ocultarProdutividade,
    required this.aoAtualizarPerfil,
  });

  @override
  State<ModalConfiguracoes> createState() => _ModalConfiguracoesState();
}

class _ModalConfiguracoesState extends State<ModalConfiguracoes> {
  final _supabase = Supabase.instance.client;
  late bool _ocultarProdutividade;
  bool _somPomodoro = true;
  bool _lembretes = true;

  @override
  void initState() {
    super.initState();
    _ocultarProdutividade = widget.ocultarProdutividade;
    _carregarPreferenciasLocais();
  }

  Future<void> _carregarPreferenciasLocais() async {
    try {
      final som = await HomeWidget.getWidgetData<bool>('cfg_som_pomodoro', defaultValue: true);
      final lemb = await HomeWidget.getWidgetData<bool>('cfg_lembretes', defaultValue: true);
      if (mounted) {
        setState(() {
          _somPomodoro = som ?? true;
          _lembretes = lemb ?? true;
        });
      }
    } catch (_) {}
  }

  Future<void> _alternarPrivacidade(bool novoValor) async {
    setState(() => _ocultarProdutividade = novoValor);
    try {
      final userId = _supabase.auth.currentUser!.id;
      await _supabase
          .from('perfis')
          .update({'ocultar_produtividade': novoValor})
          .eq('id', userId);
      widget.aoAtualizarPerfil();
    } catch (e) {
      if (mounted) {
        setState(() => _ocultarProdutividade = !novoValor);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _alternarSomPomodoro(bool valor) async {
    setState(() => _somPomodoro = valor);
    try {
      await HomeWidget.saveWidgetData<bool>('cfg_som_pomodoro', valor);
    } catch (_) {}
  }

  Future<void> _alternarLembretes(bool valor) async {
    setState(() => _lembretes = valor);
    try {
      await HomeWidget.saveWidgetData<bool>('cfg_lembretes', valor);
    } catch (_) {}
  }

  Future<void> _editarNome() async {
    final controller = TextEditingController(text: widget.nomeAtual);
    final novoNome = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF251742),
        title: const Text('Editar Nome', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Seu nome de exibição',
            hintStyle: const TextStyle(color: Colors.white38),
            filled: true,
            fillColor: const Color(0xFF160D28),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar', style: TextStyle(color: Color(0xFFE2D9F3))),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF8B5CF6)),
            child: const Text('Salvar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (novoNome != null && novoNome.isNotEmpty && novoNome != widget.nomeAtual) {
      try {
        final userId = _supabase.auth.currentUser!.id;
        await _supabase.from('perfis').update({'nome': novoNome}).eq('id', userId);
        widget.aoAtualizarPerfil();
        if (mounted) Navigator.pop(context);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao atualizar nome: $e'), backgroundColor: Colors.redAccent),
          );
        }
      }
    }
  }

  Future<void> _sair() async {
    await _supabase.auth.signOut();
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const TelaLogin()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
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
                const Text(
                  'Configurações',
                  style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Color(0xFFE2D9F3)),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Privacidade
            const Text(
              'PRIVACIDADE',
              style: TextStyle(color: Color(0xFFA78BFA), fontSize: 11, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF251742),
                borderRadius: BorderRadius.circular(14),
              ),
              child: SwitchListTile(
                value: _ocultarProdutividade,
                onChanged: _alternarPrivacidade,
                activeThumbColor: const Color(0xFF8B5CF6),
                secondary: const Icon(Icons.visibility_off_outlined, color: Color(0xFFA78BFA)),
                title: const Text(
                  'Ocultar produtividade',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Esconde métricas e bloqueia Ranking e Feed.',
                  style: TextStyle(color: Color(0xFFE2D9F3), fontSize: 12),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Preferências
            const Text(
              'PREFERÊNCIAS',
              style: TextStyle(color: Color(0xFFA78BFA), fontSize: 11, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF251742),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    value: _somPomodoro,
                    onChanged: _alternarSomPomodoro,
                    activeThumbColor: const Color(0xFF8B5CF6),
                    secondary: const Icon(Icons.volume_up_outlined, color: Color(0xFFA78BFA)),
                    title: const Text(
                      'Som ao finalizar Pomodoro',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Toca um alerta suave quando o tempo acabar.',
                      style: TextStyle(color: Color(0xFFE2D9F3), fontSize: 12),
                    ),
                  ),
                  const Divider(height: 1, color: Colors.white10),
                  SwitchListTile(
                    value: _lembretes,
                    onChanged: _alternarLembretes,
                    activeThumbColor: const Color(0xFF8B5CF6),
                    secondary: const Icon(Icons.notifications_outlined, color: Color(0xFFA78BFA)),
                    title: const Text(
                      'Lembretes diários',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Avisos para manter sua ofensiva ativa.',
                      style: TextStyle(color: Color(0xFFE2D9F3), fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Conta & App
            const Text(
              'CONTA E APP',
              style: TextStyle(color: Color(0xFFA78BFA), fontSize: 11, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF251742),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.person_outline, color: Color(0xFFA78BFA)),
                    title: const Text('Editar nome', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                    trailing: const Icon(Icons.chevron_right, color: Colors.white54),
                    onTap: _editarNome,
                  ),
                  const Divider(height: 1, color: Colors.white10),
                  const ListTile(
                    leading: Icon(Icons.info_outline, color: Color(0xFFA78BFA)),
                    title: Text('Sobre o BeProud', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                    subtitle: Text('Versão 1.0.0', style: TextStyle(color: Color(0xFFE2D9F3), fontSize: 12)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            OutlinedButton.icon(
              onPressed: _sair,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.redAccent,
                side: const BorderSide(color: Colors.redAccent),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.logout),
              label: const Text('Sair da Conta', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}
