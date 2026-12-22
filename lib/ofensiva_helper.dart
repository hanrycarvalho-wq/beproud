import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> registrarAtividadeOfensiva(SupabaseClient client, {int xpExtra = 0}) async {
  try {
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;

    final perfil = await client
        .from('perfis')
        .select('xp_semanal, dias_seguidos, streak_atual, maior_streak, ultima_atividade')
        .eq('id', userId)
        .single();

    final agora = DateTime.now();
    final hojeStr = '${agora.year.toString().padLeft(4, '0')}-${agora.month.toString().padLeft(2, '0')}-${agora.day.toString().padLeft(2, '0')}';
    final ontem = agora.subtract(const Duration(days: 1));
    final ontemStr = '${ontem.year.toString().padLeft(4, '0')}-${ontem.month.toString().padLeft(2, '0')}-${ontem.day.toString().padLeft(2, '0')}';

    final ultima = (perfil['ultima_atividade'] ?? '').toString();
    int streak = (perfil['streak_atual'] ?? perfil['dias_seguidos'] ?? 0) as int;
    int maior = (perfil['maior_streak'] ?? streak) as int;
    final xpAtual = (perfil['xp_semanal'] ?? 0) as int;

    if (ultima == hojeStr) {
      // Já pontuou hoje, garante pelo menos 1
      if (streak < 1) streak = 1;
    } else if (ultima == ontemStr) {
      // Fez ontem e fez hoje -> incrementa a ofensiva!
      streak = (streak < 1 ? 1 : streak) + 1;
    } else {
      // Quebrou a sequência ou primeira atividade
      streak = 1;
    }

    if (streak > maior) maior = streak;

    await client.from('perfis').update({
      'xp_semanal': xpAtual + xpExtra,
      'dias_seguidos': streak,
      'streak_atual': streak,
      'maior_streak': maior,
      'ultima_atividade': hojeStr,
    }).eq('id', userId);
  } catch (_) {}
}


