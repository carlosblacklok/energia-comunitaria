import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'config.dart';
import 'demo_data.dart';
import 'models.dart';

Leitura _leituraDeDoc(QueryDocumentSnapshot<Map<String, dynamic>> d) {
  final m = d.data();
  return Leitura(
    (m['potenciaW'] as num).toDouble(),
    (m['correnteA'] as num).toDouble(),
    (m['tensaoV'] as num).toDouble(),
    (m['ts'] as Timestamp).toDate(),
  );
}

class DashboardPage extends StatefulWidget {
  final User? user;
  final bool demo;
  const DashboardPage({super.key, this.user, this.demo = false});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  DemoSimulator? _sim;
  Future<String>? _deviceId;
  Future<Map<String, dynamic>>? _resumo;

  @override
  void initState() {
    super.initState();
    if (widget.demo) {
      _sim = DemoSimulator(Cenario.normal);
    } else {
      _deviceId = _carregaDeviceId();
    }
  }

  @override
  void dispose() {
    _sim?.dispose();
    super.dispose();
  }

  Future<String> _carregaDeviceId() async {
    final doc = await FirebaseFirestore.instance
        .collection('usuarios')
        .doc(widget.user!.uid)
        .get();
    return (doc.data()?['deviceId'] as String?) ?? deviceIdPadrao;
  }

  Future<Map<String, dynamic>> _buscaResumo(String id) async {
    final r = await http
        .get(Uri.parse('$apiBase/api/dispositivos/$id/resumo'),
            headers: {'x-api-key': apiKey})
        .timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) throw Exception('API ${r.statusCode}');
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(widget.demo ? 'Demonstração' : 'Meu consumo'),
          actions: [
            if (!widget.demo)
              IconButton(
                tooltip: 'Sair',
                icon: const Icon(Icons.logout),
                onPressed: () => FirebaseAuth.instance.signOut(),
              ),
          ],
        ),
        body: widget.demo ? _corpoDemo() : _corpoReal(),
      );

  // ---- Modo demonstração: dados gerados no próprio app ----
  Widget _corpoDemo() {
    final sim = _sim!;
    return StreamBuilder<List<Leitura>>(
      stream: sim.stream,
      initialData: sim.leituras,
      builder: (context, snap) {
        final leituras = snap.data ?? sim.leituras;
        return _Painel(
          leituras: leituras,
          topo: [_FaixaDemo(sim: sim)],
          resumo: _ResumoValores(
            kwh: sim.kwhHoje,
            custo: sim.custoHoje,
            pico: sim.picoW,
          ),
        );
      },
    );
  }

  // ---- Modo real: leituras do Firestore e resumo da API ----
  Widget _corpoReal() => FutureBuilder<String>(
        future: _deviceId,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final id = snap.data!;
          _resumo ??= _buscaResumo(id);
          final resumo = _resumo!;
          final stream = FirebaseFirestore.instance
              .collection('dispositivos')
              .doc(id)
              .collection('leituras')
              .orderBy('ts', descending: true)
              .limit(40)
              .snapshots();
          return RefreshIndicator(
            onRefresh: () async =>
                setState(() => _resumo = _buscaResumo(id)),
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: stream,
              builder: (context, s) {
                if (s.hasError) {
                  return const Center(child: Text('Erro ao carregar leituras.'));
                }
                if (!s.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final leituras =
                    s.data!.docs.map(_leituraDeDoc).toList().reversed.toList();
                if (leituras.isEmpty) {
                  return ListView(children: const [
                    Padding(
                      padding: EdgeInsets.all(32),
                      child: Text('Aguardando as primeiras leituras do medidor...'),
                    ),
                  ]);
                }
                return _Painel(
                  leituras: leituras,
                  resumo: _CartaoResumo(resumo: resumo),
                );
              },
            ),
          );
        },
      );
}

class _FaixaDemo extends StatelessWidget {
  final DemoSimulator sim;
  const _FaixaDemo({required this.sim});

  @override
  Widget build(BuildContext context) => Card(
        color: Theme.of(context).colorScheme.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              Icon(Icons.info_outline, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Modo demonstração: os dados são simulados.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              for (final c in Cenario.values)
                ChoiceChip(
                  label: Text(c.nome),
                  selected: sim.cenario == c,
                  onSelected: (_) => sim.mudarCenario(c),
                ),
            ]),
            const SizedBox(height: 6),
            Text('Cenário: ${sim.cenario.descricao}'),
          ]),
        ),
      );
}

class _Painel extends StatelessWidget {
  final List<Leitura> leituras;
  final Widget resumo;
  final List<Widget> topo;
  const _Painel({
    required this.leituras,
    required this.resumo,
    this.topo = const [],
  });

  @override
  Widget build(BuildContext context) {
    final atual = leituras.last;
    final alto = atual.potenciaW > limiteAlertaW;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        ...topo,
        if (alto) _alerta(context, atual.potenciaW),
        _CartaoAtual(l: atual),
        const SizedBox(height: 12),
        resumo,
        const SizedBox(height: 12),
        Text('Potência (W) - últimas leituras',
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        SizedBox(height: 220, child: _GraficoLinha(leituras: leituras)),
        const SizedBox(height: 16),
        Text('Dica de economia', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(_dica(atual.potenciaW)),
      ],
    );
  }

  Widget _alerta(BuildContext c, double w) => Card(
        color: Theme.of(c).colorScheme.errorContainer,
        child: ListTile(
          leading: const Icon(Icons.warning_amber_rounded),
          title: Text('Consumo alto: ${w.toStringAsFixed(0)} W'),
          subtitle: const Text('Verifique aparelhos como chuveiro e ferro ligados.'),
        ),
      );

  String _dica(double w) {
    if (w > limiteAlertaW) {
      return 'Evite usar o chuveiro elétrico nos horários de pico (18h às 21h) e use a posição "verão" quando possível.';
    }
    if (w < 150) {
      return 'Consumo baixo agora. Desligar aparelhos da tomada em vez de deixar em stand-by mantém assim.';
    }
    return 'Troque lâmpadas por LED e evite deixar a geladeira aberta: pequenas atitudes reduzem a conta no fim do mês.';
  }
}

class _CartaoAtual extends StatelessWidget {
  final Leitura l;
  const _CartaoAtual({required this.l});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Text('${l.potenciaW.toStringAsFixed(0)} W',
                style: Theme.of(context)
                    .textTheme
                    .displayMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const Text('consumo agora'),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              _info('Corrente', '${l.correnteA.toStringAsFixed(2)} A'),
              _info('Tensão', '${l.tensaoV.toStringAsFixed(0)} V'),
              _info('Atualizado',
                  '${l.ts.hour.toString().padLeft(2, '0')}:${l.ts.minute.toString().padLeft(2, '0')}'),
            ]),
          ]),
        ),
      );

  Widget _info(String t, String v) => Column(children: [
        Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
        Text(t, style: const TextStyle(fontSize: 12)),
      ]);
}

class _ResumoValores extends StatelessWidget {
  final double kwh, custo, pico;
  const _ResumoValores({
    required this.kwh,
    required this.custo,
    required this.pico,
  });

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _bloco('Hoje', '${kwh.toStringAsFixed(2)} kWh'),
            _bloco('Custo estimado', 'R\$ ${custo.toStringAsFixed(2)}'),
            _bloco('Pico', '${pico.toStringAsFixed(0)} W'),
          ]),
        ),
      );

  Widget _bloco(String t, String v) => Column(children: [
        Text(v, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        Text(t, style: const TextStyle(fontSize: 12)),
      ]);
}

class _CartaoResumo extends StatelessWidget {
  final Future<Map<String, dynamic>> resumo;
  const _CartaoResumo({required this.resumo});

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: resumo,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
            );
          }
          if (snap.hasError) {
            return const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Resumo indisponível (API offline).'),
              ),
            );
          }
          final r = snap.data!;
          return _ResumoValores(
            kwh: (r['kwhHoje'] as num).toDouble(),
            custo: (r['custoHoje'] as num).toDouble(),
            pico: (r['picoW'] as num).toDouble(),
          );
        },
      );
}

class _GraficoLinha extends StatelessWidget {
  final List<Leitura> leituras;
  const _GraficoLinha({required this.leituras});

  @override
  Widget build(BuildContext context) {
    final cor = Theme.of(context).colorScheme.primary;
    final spots = [
      for (var i = 0; i < leituras.length; i++)
        FlSpot(i.toDouble(), leituras[i].potenciaW),
    ];
    return LineChart(
      LineChartData(
        minY: 0,
        gridData: const FlGridData(drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
              sideTitles: SideTitles(showTitles: true, reservedSize: 44)),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: cor,
            barWidth: 3,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(show: true, color: cor.withOpacity(0.15)),
          ),
        ],
      ),
      duration: Duration.zero,
    );
  }
}
