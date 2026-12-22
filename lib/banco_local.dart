import 'dart:async';
import 'dart:convert';
import 'package:home_widget/home_widget.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Mini banco de dados local (SharedPreferences via HomeWidget) para resposta instantanea.
/// O Supabase sincroniza por debaixo dos panos.
class BancoLocal {
  static const String _kTarefasHoje = 'tarefas_hoje';
  static const String _kTarefasData = 'tarefas_hoje_data';
  static const String _kTempoTotal = 'tarefas_hoje_tempo_total';

  static const String _kPomoRodando = 'pomo_rodando';
  static const String _kPomoDescanso = 'pomo_em_descanso';
  static const String _kPomoMinutos = 'pomo_minutos';
  static const String _kPomoSegRestantes = 'pomo_seg_restantes';
  static const String _kPomoFimMsStr = 'pomo_fim_ms_str';
  static const String _kPomoTarefaId = 'pomo_tarefa_id';
  static const String _kPomoTarefaTitulo = 'pomo_tarefa_titulo';

  static String dataHojeIso([DateTime? agora]) {
    final dt = agora ?? DateTime.now();
    return '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  /// Le as tarefas de hoje salvas localmente (0ms de espera).
  static Future<List<Map<String, dynamic>>> lerTarefasHoje() async {
    try {
      final raw = await HomeWidget.getWidgetData<String>(_kTarefasHoje, defaultValue: '[]') ?? '[]';
      final lista = jsonDecode(raw) as List<dynamic>;
      return lista.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  /// Salva a lista de tarefas de hoje localmente e ja atualiza os dois widgets.
  static Future<void> salvarTarefasHoje(List<dynamic> tarefasHoje) async {
    final hojeStr = dataHojeIso();
    final normalizadas = tarefasHoje.map((t) {
      final est = t['tempo_estimado_minutos'];
      final estTexto = t['tempo_estimado']?.toString() ??
          (est is int && est > 0
              ? (est >= 60 ? '${est ~/ 60}h${est % 60 > 0 ? ' ${est % 60}min' : ''}' : '${est}min')
              : '');
      return {
        'id': t['id'],
        'titulo': t['titulo'],
        'concluida': t['concluida'] == true,
        'tempo_estimado_minutos': est is int ? est : 0,
        'tempo_estimado': estTexto,
        'tempo_focado_minutos': (t['tempo_focado_minutos'] ?? 0) is int ? t['tempo_focado_minutos'] : 0,
      };
    }).toList();

    final tempoTotalPendentes = normalizadas
        .where((t) => t['concluida'] != true)
        .fold<int>(0, (soma, t) => soma + ((t['tempo_estimado_minutos'] ?? 0) as int));

    await HomeWidget.saveWidgetData<String>(_kTarefasData, hojeStr);
    await HomeWidget.saveWidgetData<int>(_kTempoTotal, tempoTotalPendentes);
    await HomeWidget.saveWidgetData<String>(_kTarefasHoje, jsonEncode(normalizadas));
    await atualizarWidgets();
  }

  /// Marca uma tarefa como concluida (ou pendente) localmente primeiro, e sincroniza no Supabase depois.
  static Future<void> alternarConclusaoLocalPrimeiro({
    required SupabaseClient supabase,
    required int tarefaId,
    required bool concluida,
    String? novoTitulo,
  }) async {
    final lista = await lerTarefasHoje();
    for (final item in lista) {
      if (item['id'] == tarefaId) {
        item['concluida'] = concluida;
        if (novoTitulo != null) item['titulo'] = novoTitulo;
        break;
      }
    }
    await salvarTarefasHoje(lista);

    // Sincronizacao em segundo plano com o Supabase
    unawaited(() async {
      try {
        final dados = <String, dynamic>{'concluida': concluida};
        if (novoTitulo != null) dados['titulo'] = novoTitulo;
        await supabase.from('tarefas').update(dados).eq('id', tarefaId);
      } catch (_) {}
    }());
  }

  /// Salva o estado completo do Pomodoro (incluindo descanso) e atualiza o widget Pomodoro.
  static Future<void> salvarEstadoPomodoro({
    required bool rodando,
    required bool emDescanso,
    required int minutos,
    required int segRestantes,
    required int fimMs,
    int? tarefaId,
    String? tarefaTitulo,
  }) async {
    await HomeWidget.saveWidgetData<bool>(_kPomoRodando, rodando);
    await HomeWidget.saveWidgetData<bool>(_kPomoDescanso, emDescanso);
    await HomeWidget.saveWidgetData<int>(_kPomoMinutos, minutos);
    await HomeWidget.saveWidgetData<int>(_kPomoSegRestantes, segRestantes);
    await HomeWidget.saveWidgetData<String>(_kPomoFimMsStr, fimMs.toString());
    if (tarefaId != null) {
      await HomeWidget.saveWidgetData<int>(_kPomoTarefaId, tarefaId);
    }
    if (tarefaTitulo != null) {
      await HomeWidget.saveWidgetData<String>(_kPomoTarefaTitulo, tarefaTitulo);
    }
    await atualizarWidgets();
  }

  /// Le o estado atual do Pomodoro (usado pelo app quando abre ou volta do segundo plano).
  static Future<Map<String, dynamic>> lerEstadoPomodoro() async {
    final rodando = await HomeWidget.getWidgetData<bool>(_kPomoRodando, defaultValue: false) ?? false;
    final emDescanso = await HomeWidget.getWidgetData<bool>(_kPomoDescanso, defaultValue: false) ?? false;
    final minutos = await HomeWidget.getWidgetData<int>(_kPomoMinutos, defaultValue: 25) ?? 25;
    final segRestantes = await HomeWidget.getWidgetData<int>(_kPomoSegRestantes, defaultValue: minutos * 60) ?? (minutos * 60);
    final fimMsStr = await HomeWidget.getWidgetData<String>(_kPomoFimMsStr, defaultValue: '0') ?? '0';
    final tarefaId = await HomeWidget.getWidgetData<int>(_kPomoTarefaId, defaultValue: -1) ?? -1;
    final tarefaTitulo = await HomeWidget.getWidgetData<String>(_kPomoTarefaTitulo, defaultValue: 'Foco livre') ?? 'Foco livre';

    return {
      'rodando': rodando,
      'em_descanso': emDescanso,
      'minutos': minutos,
      'seg_restantes': segRestantes,
      'fim_ms': int.tryParse(fimMsStr) ?? 0,
      'tarefa_id': tarefaId,
      'tarefa_titulo': tarefaTitulo,
    };
  }

  static Future<void> atualizarWidgets() async {
    try {
      await HomeWidget.updateWidget(androidName: 'BeProudWidgetProvider');
      await HomeWidget.updateWidget(androidName: 'BeProudPomodoroWidgetProvider');
    } catch (_) {}
  }
}



