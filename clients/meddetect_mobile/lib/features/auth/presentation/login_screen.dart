import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/config/api_config.dart';
import '../../../core/widgets/meddetect_brand_logo.dart';
import '../../../core/widgets/mobile_ui_kit.dart';
import '../domain/auth_state.dart';
import '../domain/user_model.dart';
import 'auth_provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _routeByUser(UserModel? user) {
    if (user == null) return;
    if (user.isPatient) {
      context.go('/patient/home');
    } else {
      context.go('/dashboard');
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final auth = context.read<AuthProvider>();
    await auth.login(_emailController.text.trim(), _passwordController.text.trim());
    if (mounted && auth.isAuthenticated) {
      _routeByUser(auth.currentUser);
    }
  }

  void _fillAccount(String email, String password) {
    setState(() {
      _emailController.text = email;
      _passwordController.text = password;
    });
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthProvider>().state;
    final isBusy = authState.status == AuthStatus.loading;

    return Scaffold(
      backgroundColor: MobileColors.canvas,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Configurar servidor MedDetect',
            icon: const Icon(Icons.settings_outlined, color: MobileColors.inkSecondary),
            onPressed: () => _showServerDialog(context),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: MedDetectBrandLogo.icon(size: 64)),
                    const SizedBox(height: 16),
                    const Text(
                      'MedDetect',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: MobileColors.ink,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Inicia sesión con tu cuenta de paciente o profesional médico',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.5, color: MobileColors.inkSecondary, height: 1.4),
                    ),
                    const SizedBox(height: 28),

                    CleanCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: InputDecoration(
                              labelText: 'Correo electrónico',
                              hintText: 'usuario@meddetect.org',
                              prefixIcon: const Icon(Icons.mail_outline_rounded, size: 20),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Ingresa tu correo' : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            decoration: InputDecoration(
                              labelText: 'Contraseña',
                              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                  size: 20,
                                ),
                                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                              ),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Ingresa tu contraseña' : null,
                            onFieldSubmitted: (_) => _submit(),
                          ),
                          if (authState.errorMessage != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              authState.errorMessage!,
                              style: const TextStyle(fontSize: 12.5, color: MobileColors.danger),
                            ),
                          ],
                          const SizedBox(height: 18),
                          SizedBox(
                            height: 48,
                            child: ElevatedButton(
                              onPressed: isBusy ? null : _submit,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: MobileColors.primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              child: isBusy
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Text(
                                      'Iniciar sesión',
                                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),
                    const Text(
                      'Accesos registrados del sistema',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: MobileColors.inkMuted, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _fillAccount('paciente.carlos@meddetect.org', 'paciente123'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: MobileColors.ink,
                              side: const BorderSide(color: MobileColors.border),
                              backgroundColor: MobileColors.surface,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: const Text('Paciente', style: TextStyle(fontSize: 13)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _fillAccount('dra.valenzuela@meddetect.org', 'doctor123'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: MobileColors.ink,
                              side: const BorderSide(color: MobileColors.border),
                              backgroundColor: MobileColors.surface,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: const Text('Médico', style: TextStyle(fontSize: 13)),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),
                    AnimatedBuilder(
                      animation: ApiConfig.instance,
                      builder: (context, _) => Text(
                        'Servidor conectado: ${ApiConfig.instance.host}:${ApiConfig.instance.corePort}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 11.5, color: MobileColors.inkMuted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showServerDialog(BuildContext context) {
    final hostCtrl = TextEditingController(text: ApiConfig.instance.host);
    String? statusText;
    bool checking = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Servidor MedDetect', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: hostCtrl,
                decoration: const InputDecoration(
                  labelText: 'IP o Host del servidor',
                  hintText: '127.0.0.1 o 192.168.1.12',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  ActionChip(
                    label: const Text('USB (127.0.0.1)', style: TextStyle(fontSize: 11.5)),
                    onPressed: () => setDialogState(() => hostCtrl.text = '127.0.0.1'),
                  ),
                  ActionChip(
                    label: const Text('Wi-Fi (192.168.1.12)', style: TextStyle(fontSize: 11.5)),
                    onPressed: () => setDialogState(() => hostCtrl.text = '192.168.1.12'),
                  ),
                ],
              ),
              if (statusText != null) ...[
                const SizedBox(height: 10),
                Text(
                  statusText!,
                  style: TextStyle(
                    fontSize: 12,
                    color: statusText!.startsWith('Conectado') ? MobileColors.success : MobileColors.danger,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: checking
                  ? null
                  : () async {
                      setDialogState(() {
                        checking = true;
                        statusText = 'Comprobando conexión...';
                      });
                      final res = await ApiConfig.instance.checkBackendHealth(candidateHost: hostCtrl.text);
                      setDialogState(() {
                        checking = false;
                        statusText = res['ok'] == true
                            ? 'Conectado a ${res['host']}:8000'
                            : 'Sin respuesta en ${res['host']}:8000';
                      });
                    },
              child: const Text('Probar'),
            ),
            ElevatedButton(
              onPressed: () async {
                await ApiConfig.instance.setServerHost(hostCtrl.text);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: MobileColors.primary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }
}
