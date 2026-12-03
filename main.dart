import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const VisitaSaudeApp());

class VisitaSaudeApp extends StatelessWidget {
  const VisitaSaudeApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'VisitaSaúde',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
        home: const Home(),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int i = 0;
  final pages = const [EnderecoPage(), ClimaPage(), MedicamentoPage()];
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Row(children: [Icon(Icons.add_box), SizedBox(width: 8), Text('VisitaSaúde')]),
        ),
        body: SafeArea(child: Padding(padding: const EdgeInsets.all(16), child: pages[i])),
        bottomNavigationBar: NavigationBar(
          selectedIndex: i,
          onDestinationSelected: (v) => setState(() => i = v),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home), label: 'Endereço'),
            NavigationDestination(icon: Icon(Icons.cloud_outlined), selectedIcon: Icon(Icons.cloud), label: 'Clima'),
            NavigationDestination(icon: Icon(Icons.medication_outlined), selectedIcon: Icon(Icons.medication), label: 'Medicamento'),
          ],
        ),
      );
}

/// Tela-modelo dos wireframes: ícone, título, subtítulo, campo, botão, card de resultado e fonte.
class ConsultaApi extends StatefulWidget {
  final IconData icon;
  final String titulo, subtitulo, hint, botao, fonte;
  final Future<String> Function(String) consulta;
  final String? aviso;
  const ConsultaApi({
    super.key, required this.icon, required this.titulo, required this.subtitulo,
    required this.hint, required this.botao, required this.fonte, required this.consulta, this.aviso,
  });
  @override
  State<ConsultaApi> createState() => _ConsultaApiState();
}

class _ConsultaApiState extends State<ConsultaApi> {
  final c = TextEditingController();
  String? resultado;
  bool loading = false;

  Future<void> buscar() async {
    setState(() => loading = true);
    try {
      resultado = await widget.consulta(c.text.trim());
    } catch (_) {
      resultado = 'Erro na consulta. Verifique a conexão.';
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => ListView(children: [
        Icon(widget.icon, size: 64),
        Text(widget.titulo, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
        Text(widget.subtitulo, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        TextField(controller: c, decoration: InputDecoration(hintText: widget.hint, border: const OutlineInputBorder())),
        const SizedBox(height: 12),
        FilledButton(onPressed: loading ? null : buscar, child: Text(widget.botao)),
        const SizedBox(height: 16),
        if (loading) const Center(child: CircularProgressIndicator()),
        if (resultado != null && !loading)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(resultado!),
                if (widget.aviso != null) ...[
                  const Divider(),
                  Row(children: [
                    const Icon(Icons.warning_amber),
                    const SizedBox(width: 8),
                    Expanded(child: Text(widget.aviso!)),
                  ]),
                ],
                const SizedBox(height: 8),
                Text('Fonte: ${widget.fonte}', style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
          ),
      ]);
}

// Tela 1 – ViaCEP
class EnderecoPage extends StatelessWidget {
  const EnderecoPage({super.key});
  @override
  Widget build(BuildContext context) => ConsultaApi(
        icon: Icons.location_on,
        titulo: 'Endereço',
        subtitulo: 'Consulte o endereço pelo CEP',
        hint: 'Digite o CEP',
        botao: 'Consultar CEP',
        fonte: 'ViaCEP',
        consulta: (cep) async {
          final cepLimpo = cep.replaceAll(RegExp(r'\D'), '');
          if (cepLimpo.length != 8) return 'Informe um CEP com 8 dígitos.';
          final r = await http.get(Uri.parse('https://viacep.com.br/ws/$cepLimpo/json/'));
          final j = jsonDecode(r.body);
          if (j['erro'] == true) return 'CEP não encontrado.';
          return 'Logradouro: ${j['logradouro']}\nBairro: ${j['bairro']}\nCidade/UF: ${j['localidade']}/${j['uf']}';
        },
      );
}

// Tela 2 – Open-Meteo (geocoding + previsão)
class ClimaPage extends StatelessWidget {
  const ClimaPage({super.key});
  @override
  Widget build(BuildContext context) => ConsultaApi(
        icon: Icons.wb_cloudy,
        titulo: 'Clima',
        subtitulo: 'Confira as condições do tempo',
        hint: 'Local da visita (ex.: Santo André)',
        botao: 'Consultar clima',
        fonte: 'Open-Meteo',
        consulta: (local) async {
          if (local.isEmpty) return 'Informe o local da visita.';
          final g = jsonDecode((await http.get(Uri.parse(
                  'https://geocoding-api.open-meteo.com/v1/search?name=${Uri.encodeComponent(local)}&count=1&language=pt')))
              .body);
          if (g['results'] == null) return 'Local não encontrado.';
          final lat = g['results'][0]['latitude'], lon = g['results'][0]['longitude'];
          final w = jsonDecode((await http.get(Uri.parse(
                  'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon'
                  '&current=temperature_2m,relative_humidity_2m&daily=precipitation_probability_max&forecast_days=1&timezone=auto')))
              .body);
          final t = w['current']['temperature_2m'];
          final chuva = w['daily']['precipitation_probability_max'][0];
          final alerta = t >= 32 ? '\n\n⚠ Atenção: calor intenso na região!' : '';
          return 'Temperatura: $t °C\nUmidade: ${w['current']['relative_humidity_2m']}%\nPrevisão de chuva: $chuva%$alerta';
        },
      );
}

// Tela 3 – openFDA (nomes em português mapeados para o genérico em inglês)
class MedicamentoPage extends StatelessWidget {
  const MedicamentoPage({super.key});
  static const mapa = {
    'paracetamol': 'acetaminophen', 'ibuprofeno': 'ibuprofen', 'amoxicilina': 'amoxicillin',
    'omeprazol': 'omeprazole', 'losartana': 'losartan', 'metformina': 'metformin',
  };
  @override
  Widget build(BuildContext context) => ConsultaApi(
        icon: Icons.medication,
        titulo: 'Medicamentos',
        subtitulo: 'Consulte informações sobre medicamentos',
        hint: 'Nome do medicamento',
        botao: 'Buscar',
        fonte: 'openFDA',
        aviso: 'Confirme em fonte oficial e com profissional responsável.',
        consulta: (nome) async {
          if (nome.isEmpty) return 'Informe o nome do medicamento.';
          final q = mapa[nome.toLowerCase()] ?? nome.toLowerCase();
          final r = await http.get(Uri.parse('https://api.fda.gov/drug/label.json?search=openfda.generic_name:"$q"&limit=1'));
          final j = jsonDecode(r.body);
          if (j['results'] == null) return 'Medicamento não encontrado.';
          final ind = (j['results'][0]['indications_and_usage'] ?? ['Sem dados']).first as String;
          return 'Nome genérico: $nome\nInformações/indicações (em inglês):\n${ind.length > 350 ? '${ind.substring(0, 350)}...' : ind}';
        },
      );
}
