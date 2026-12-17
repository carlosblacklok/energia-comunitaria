import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'config.dart';
import 'dashboard_page.dart';
import 'main.dart' show garantirPerfil;

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _senha = TextEditingController();
  bool _criarConta = false, _carregando = false;
  String? _erro;

  Future<void> _enviar() async {
    setState(() { _carregando = true; _erro = null; });
    try {
      final auth = FirebaseAuth.instance;
      if (_criarConta) {
        final c = await auth.createUserWithEmailAndPassword(
            email: _email.text.trim(), password: _senha.text);
        await garantirPerfil(c.user!, deviceIdPadrao);
      } else {
        await auth.signInWithEmailAndPassword(
            email: _email.text.trim(), password: _senha.text);
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _erro = _traduz(e.code));
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  String _traduz(String code) => switch (code) {
        'invalid-email' => 'E-mail inválido.',
        'user-not-found' || 'wrong-password' || 'invalid-credential' =>
          'E-mail ou senha incorretos.',
        'email-already-in-use' => 'Este e-mail já está cadastrado.',
        'weak-password' => 'A senha precisa ter ao menos 6 caracteres.',
        _ => 'Não foi possível entrar. Tente novamente.',
      };

  void _abrirDemo() => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const DashboardPage(demo: true)),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(children: [
                  const Icon(Icons.bolt, size: 72, color: Color(0xFFFFB300)),
                  const SizedBox(height: 8),
                  Text('Energia Comunitária',
                      style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                        labelText: 'E-mail', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _senha,
                    obscureText: true,
                    decoration: const InputDecoration(
                        labelText: 'Senha', border: OutlineInputBorder()),
                  ),
                  if (_erro != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(_erro!,
                          style: TextStyle(color: Theme.of(context).colorScheme.error)),
                    ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: _carregando ? null : _enviar,
                      child: Text(_criarConta ? 'Criar conta' : 'Entrar'),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _criarConta = !_criarConta),
                    child: Text(_criarConta
                        ? 'Já tenho conta'
                        : 'Não tenho conta. Cadastrar'),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _abrirDemo,
                      icon: const Icon(Icons.play_circle_outline),
                      label: const Text('Ver demonstração (sem cadastro)'),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}
