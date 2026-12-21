import 'dart:convert';
import 'package:home_widget/home_widget.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'ofensiva_helper.dart';

class SincroniaFoco {
  /// Garante a conclusao da tarefa no Supabase + atualizacao dos 2 widgets + XP + ofensiva.
  static Future<void> concluirSessao({
    required SupabaseClient supabase,
    required dynamic tarefa,
    required int minutosRegistrar,
    required int xpGanho,
    required bool concluidoTotal,
  }) async {
    final userId = supabase.auth.currentUser?.id;

    // 1. Atualiza a tarefa no Supabase (tempo focado + concluida)
    if (tarefa != null) {
      final int tarefaId = (tarefa['id'] as num).toInt();
      final int tempoAtual = ((tarefa['tempo_focado_minutos'] ?? 0) as num).toInt();

      final Map<String, dynamic> updateData = {
        'tempo_focado_minutos': tempoAtual + minutosRegistrar,
      };
      if (concluidoTotal) {
        updateData['concluida'] = true;
      }

      await supabase
          .from('tarefas')
          .update(updateData)
          .eq('id', tarefaId);

      // 2. Atualiza o cache local do widget de lista imediatamente
      if (concluidoTotal) {
        try {
          final rawJson = await HomeWidget.getWidgetData<String>(
                'tarefas_hoje',
                defaultValue: '[]',
              ) ??
              '[]';
          final List<dynamic> lista = jsonDecode(rawJson);
          for (final item in lista) {
            if (item['id'] == tarefaId) {
              item['concluida'] = true;
              break;
            }
          }
          await HomeWidget.saveWidgetData<String>(
            'tarefas_hoje',
            jsonEncode(lista),
          );
        } catch (_) {}
      }
    }

    // 3. Atualiza XP e ofensiva do usuario
    if (userId != null && xpGanho > 0) {
      final perfil = await supabase
          .from('perfis')
          .select('xp_semanal')
          .eq('id', userId)
          .single();
      final xpAtual = ((perfil['xp_semanal'] ?? 0) as num).toInt();
      await supabase
          .from('perfis')
          .update({'xp_semanal': xpAtual + xpGanho})
          .eq('id', userId);

      await registrarAtividadeOfensiva(supabase);
    }

    // 4. Notifica os dois widgets Android
    try {
      await HomeWidget.updateWidget(androidName: 'BeProudWidgetProvider');
      await HomeWidget.updateWidget(androidName: 'BeProudPomodoroWidgetProvider');
    } catch (_) {}
  }
}

