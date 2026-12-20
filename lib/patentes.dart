import 'package:flutter/material.dart';

class PatenteInfo {
  final String nome;
  final int diasMinimos;
  final Color corPrimaria;
  final Color corSecundaria;
  final IconData icone;

  const PatenteInfo({
    required this.nome,
    required this.diasMinimos,
    required this.corPrimaria,
    required this.corSecundaria,
    required this.icone,
  });
}

const List<PatenteInfo> kPatentesBeProud = [
  PatenteInfo(
    nome: 'Iniciante',
    diasMinimos: 0,
    corPrimaria: Color(0xFF94A3B8),
    corSecundaria: Color(0xFF475569),
    icone: Icons.spa_outlined,
  ),
  PatenteInfo(
    nome: 'Bronze',
    diasMinimos: 3,
    corPrimaria: Color(0xFFD97706),
    corSecundaria: Color(0xFF92400E),
    icone: Icons.shield_outlined,
  ),
  PatenteInfo(
    nome: 'Prata',
    diasMinimos: 7,
    corPrimaria: Color(0xFFE2E8F0),
    corSecundaria: Color(0xFF64748B),
    icone: Icons.shield,
  ),
  PatenteInfo(
    nome: 'Ouro',
    diasMinimos: 14,
    corPrimaria: Color(0xFFFBBF24),
    corSecundaria: Color(0xFFB45309),
    icone: Icons.workspace_premium,
  ),
  PatenteInfo(
    nome: 'Platina',
    diasMinimos: 30,
    corPrimaria: Color(0xFF38BDF8),
    corSecundaria: Color(0xFF0284C7),
    icone: Icons.diamond_outlined,
  ),
  PatenteInfo(
    nome: 'Diamante',
    diasMinimos: 60,
    corPrimaria: Color(0xFFA78BFA),
    corSecundaria: Color(0xFF7C3AED),
    icone: Icons.auto_awesome,
  ),
];

PatenteInfo obterPatentePorDias(int diasSeguidos) {
  PatenteInfo atual = kPatentesBeProud.first;
  for (final p in kPatentesBeProud) {
    if (diasSeguidos >= p.diasMinimos) {
      atual = p;
    }
  }
  return atual;
}

class AvatarComMolduraPatente extends StatelessWidget {
  final String inicial;
  final int diasSeguidos;
  final double raio;

  const AvatarComMolduraPatente({
    super.key,
    required this.inicial,
    required this.diasSeguidos,
    this.raio = 36,
  });

  @override
  Widget build(BuildContext context) {
    final patente = obterPatentePorDias(diasSeguidos);
    final diametro = raio * 2;

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Container(
          width: diametro + 12,
          height: diametro + 12,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [patente.corPrimaria, patente.corSecundaria],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: patente.corPrimaria.withValues(alpha: 0.45),
                blurRadius: 12,
                spreadRadius: 1,
              ),
            ],
          ),
          padding: const EdgeInsets.all(4),
          child: CircleAvatar(
            radius: raio,
            backgroundColor: const Color(0xFF251742),
            child: Text(
              inicial.isNotEmpty ? inicial[0].toUpperCase() : 'B',
              style: TextStyle(
                fontSize: raio * 0.82,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        ),
        Positioned(
          bottom: -6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF160D28),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: patente.corPrimaria, width: 1.2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(patente.icone, size: 12, color: patente.corPrimaria),
                const SizedBox(width: 4),
                Text(
                  patente.nome,
                  style: TextStyle(
                    color: patente.corPrimaria,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
