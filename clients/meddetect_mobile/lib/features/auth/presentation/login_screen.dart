import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/config/api_config.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/meddetect_brand_logo.dart';
import '../domain/auth_state.dart';
import '../domain/user_model.dart';
import 'auth_provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController(text: 'dra.valenzuela@meddetect.org');
  final _passwordController = TextEditingController(text: 'doctor123');
  bool _obscurePassword = true;
  String _selectedPresetId = 'doctor'; // 'doctor', 'admin', 'radiologist'

  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _applyPreset(String preset) {
    setState(() {
      _selectedPresetId = preset;
      if (preset == 'doctor') {
        _emailController.text = 'dra.valenzuela@meddetect.org';
        _passwordController.text = 'doctor123';
      } else if (preset == 'admin') {
        _emailController.text = 'admin.director@meddetect.org';
        _passwordController.text = 'admin123';
      } else if (preset == 'radiologist') {
        _emailController.text = 'dr.soto@meddetect.org';
        _passwordController.text = 'radio123';
      } else if (preset == 'patient') {
        _emailController.text = 'paciente.carlos@meddetect.org';
        _passwordController.text = 'paciente123';
      }
    });
  }

  void _routeByUser(UserModel? user) {
    if (user == null) return;
    if (user.isAdmin) {
      context.go('/admin');
    } else if (user.isLaboratory) {
      context.go('/lab/dashboard');
    } else if (user.isPatient) {
      context.go('/patient/home');
    } else {
      context.go('/dashboard');
    }
  }

  void _submit() async {
    if (_formKey.currentState?.validate() ?? false) {
      final authProvider = context.read<AuthProvider>();
      await authProvider.login(
        _emailController.text.trim(),
        _passwordController.text.trim(),
      );

      if (mounted && authProvider.isAuthenticated) {
        _routeByUser(authProvider.currentUser);
      }
    }
  }

  void _instantLogin(String preset) async {
    _applyPreset(preset);
    final authProvider = context.read<AuthProvider>();
    await authProvider.login(_emailController.text.trim(), _passwordController.text.trim());
    if (mounted && authProvider.isAuthenticated) {
      _routeByUser(authProvider.currentUser);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthProvider>().state;
    final isBusy = authState.status == AuthStatus.loading;
    final size = MediaQuery.of(context).size;
    final isDesktop = size.width >= 960;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Container(
            constraints: BoxConstraints(maxWidth: isDesktop ? 1080 : 520),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.border, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  blurRadius: 36,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: isDesktop
                ? IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Left Visual Showcase
                        Expanded(
                          flex: 5,
                          child: _buildShowcaseBanner(),
                        ),
                        // Right Interactive Form
                        Expanded(
                          flex: 6,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 44, vertical: 48),
                            child: _buildLoginForm(isBusy),
                          ),
                        ),
                      ],
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                    child: _buildLoginForm(isBusy),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildShowcaseBanner() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF0A192F), // Midnight navy
            Color(0xFF004D8D), // Azul profundo pulmón derecho del logo
            Color(0xFF00779B), // Transición hacia el cian del logo
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.all(40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Top Official MedDetect Logo + Hero Title
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: const MedDetectBrandLogo.full(
                  size: 180,
                  darkBackground: true,
                  showContainer: false,
                ),
              ),
              const SizedBox(height: 28),

              // Hero Title
              const Text(
                'Apoyo Clínico\nInteligente en Tórax',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Plataforma web de triaje respiratorio asistido con inferencia radiológica explicable y seguimiento evolutivo longitudinal.',
                style: TextStyle(
                  color: Color(0xFFD4E7F5),
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
            ],
          ),

          // Central Visual Badges
          Column(
            children: [
              _buildFeatureBadge(
                icon: Icons.auto_awesome,
                title: 'Explicabilidad Grad-CAM',
                subtitle: 'Mapas de calor sobre lóbulo pulmonar de interés',
                badgeColor: AppColors.aqua,
              ),
              const SizedBox(height: 12),
              _buildFeatureBadge(
                icon: Icons.compare_arrows_rounded,
                title: 'Seguimiento Split-View',
                subtitle: 'Contraste basal (Día 1) vs. control evolutivo (Día 14)',
                badgeColor: AppColors.pastelBlue,
              ),
              const SizedBox(height: 12),
              _buildFeatureBadge(
                icon: Icons.verified_user_outlined,
                title: 'Validación Médica Obligatoria',
                subtitle: 'El dictamen del facultativo es la autoridad máxima',
                badgeColor: AppColors.skyBlue,
              ),
            ],
          ),

          // Bottom Metric Pills
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatPill('94.2%', 'Sensibilidad'),
                Container(width: 1, height: 28, color: Colors.white24),
                _buildStatPill('<450ms', 'Inferencia IA'),
                Container(width: 1, height: 28, color: Colors.white24),
                _buildStatPill('100%', 'Web Clínica'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatPill(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.pastelBlue,
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  Widget _buildFeatureBadge({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color badgeColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: badgeColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0xFFB8D5EA),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginForm(bool isBusy) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header con el Logo Oficial de MedDetect
          Row(
            children: [
              const MedDetectBrandLogo.icon(size: 46),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text('Acceso a MedDetect', style: AppTypography.heading1),
                    SizedBox(height: 3),
                    Text(
                      'Selecciona un perfil o ingresa con tus credenciales',
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceBlue,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Text(
                  'Móvil v1.0',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Predefined Profiles Carousel / Selector Cards
          const Text(
            'USUARIOS PREDEFINIDOS (1-CLIC):',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: AppColors.heading,
            ),
          ),
          const SizedBox(height: 10),

          // 3 Profile Cards
          _buildPresetCard(
            id: 'doctor',
            roleTag: 'MÉDICO NEUMÓLOGA',
            name: 'Dra. Camila Valenzuela',
            detail: 'Lab Resp-IA • Triage, Consultas, Grad-CAM',
            icon: Icons.medical_services_outlined,
            isDoctor: true,
          ),
          const SizedBox(height: 8),
          _buildPresetCard(
            id: 'admin',
            roleTag: 'ADMINISTRADOR',
            name: 'Dr. Roberto Mendoza',
            detail: 'Dirección Médica • Auditoría, KPIs, Usuarios',
            icon: Icons.admin_panel_settings_outlined,
            isDoctor: false,
          ),
          const SizedBox(height: 8),
          _buildPresetCard(
            id: 'radiologist',
            roleTag: 'RADIÓLOGO DE TÓRAX',
            name: 'Dr. Alejandro Soto',
            detail: 'Imagenología • Convalidación IA & Heatmaps',
            icon: Icons.biotech_outlined,
            isDoctor: true,
          ),

          _buildPresetCard(
            id: 'patient',
            roleTag: 'PACIENTE RESPIRATORIO',
            name: 'Carlos Andrés Silva Morales',
            detail: 'Ficha HC-2026-0160 • Asma, Estudios & IA Asistente',
            icon: Icons.person_pin_circle_outlined,
            isDoctor: false,
          ),

          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => _showServerConfigDialog(context),
            icon: const Icon(Icons.dns_rounded, size: 17, color: Color(0xFF0D9488)),
            label: AnimatedBuilder(
              animation: ApiConfig.instance,
              builder: (context, _) => Text(
                'Servidor MedDetect: ${ApiConfig.instance.host}:${ApiConfig.instance.corePort} (Configurar)',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0F766E)),
              ),
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              side: const BorderSide(color: Color(0xFF99F6E4)),
              backgroundColor: const Color(0xFFF0FDFA),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 18),

          // Email Field
          TextFormField(
            controller: _emailController,
            decoration: const InputDecoration(
              labelText: 'Correo o Identificador de Acceso',
              hintText: 'ejemplo@meddetect.org o paciente@correo.cl',
              prefixIcon: Icon(Icons.email_outlined, color: AppColors.secondary),
            ),
          ),
          const SizedBox(height: 14),

          // Password Field
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: 'Contraseña de Acceso',
              prefixIcon: const Icon(Icons.lock_outline, color: AppColors.secondary),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility_off : Icons.visibility,
                  color: AppColors.secondary,
                ),
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            onFieldSubmitted: (_) => _submit(),
          ),

          const SizedBox(height: 12),

          // Password Recovery and Account Activation Links (Pantalla 0)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 4,
            children: [
              TextButton(
                onPressed: () => _showPasswordRecoveryDialog(context),
                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32)),
                child: const Text(
                  '¿Olvidaste tu contraseña?',
                  style: TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(
                onPressed: () => _showAccountActivationDialog(context),
                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32)),
                child: const Text(
                  'Activar cuenta institucional',
                  style: TextStyle(fontSize: 12, color: Color(0xFF0D9488), fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Action Buttons: Instant Login vs Submit (Responsive Mobile Column/Row)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ElevatedButton.icon(
                onPressed: isBusy ? null : _submit,
                icon: isBusy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.login_rounded, size: 20),
                label: Text(isBusy ? 'Iniciando Sesión...' : 'Ingresar al Portal'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: isBusy ? null : () => _instantLogin(_selectedPresetId),
                icon: const Icon(Icons.bolt, size: 18, color: AppColors.primary),
                label: const Text('Acceso Directo Rápido'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Ethical Notice & Privacy Terms link
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceBlue,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.pastelBlue),
            ),
            child: Row(
              children: [
                const Icon(Icons.shield_outlined, color: AppColors.primary, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    AppConstants.clinicalDisclaimer,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppColors.heading,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPresetCard({
    required String id,
    required String roleTag,
    required String name,
    required String detail,
    required IconData icon,
    required bool isDoctor,
  }) {
    final isSelected = _selectedPresetId == id;

    return InkWell(
      onTap: () => _applyPreset(id),
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.surfaceBlue : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
            width: isSelected ? 1.8 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primary : AppColors.background,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                color: isSelected ? Colors.white : AppColors.secondary,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        roleTag,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: isSelected ? AppColors.primary : AppColors.textSecondary,
                        ),
                      ),
                      if (isSelected) ...[
                        const SizedBox(width: 6),
                        const Icon(Icons.check_circle, size: 12, color: AppColors.primary),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.heading,
                    ),
                  ),
                  Text(
                    detail,
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: isSelected ? AppColors.primary : AppColors.border,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  void _showPasswordRecoveryDialog(BuildContext context) {
    final emailCtrl = TextEditingController(text: _emailController.text);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: const [
            Icon(Icons.lock_reset_rounded, color: AppColors.primary),
            SizedBox(width: 10),
            Text('Recuperar Contraseña', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Ingresa tu correo o identificador vinculado a tu ficha clínica. Enviaremos un enlace seguro de restablecimiento con verificación en dos pasos.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: emailCtrl,
                decoration: const InputDecoration(
                  labelText: 'Correo o Identificador',
                  hintText: 'ejemplo@correo.cl',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceBlue,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.pastelBlue),
                ),
                child: Row(
                  children: const [
                    Icon(Icons.info_outline, size: 16, color: AppColors.primary),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Por seguridad del paciente, el enlace expira en 15 minutos y requiere validación del código enviado a su móvil.',
                        style: TextStyle(fontSize: 11, color: AppColors.heading),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: const Color(0xFF0D9488),
                  content: Text('Instrucciones enviadas a ${emailCtrl.text.trim().isEmpty ? "tu correo registrado" : emailCtrl.text.trim()}'),
                ),
              );
            },
            child: const Text('Enviar Enlace Seguro'),
          ),
        ],
      ),
    );
  }

  void _showAccountActivationDialog(BuildContext context) {
    final codeCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: const [
            Icon(Icons.verified_user_rounded, color: Color(0xFF0D9488)),
            SizedBox(width: 10),
            Text('Activación de Cuenta de Paciente', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'La activación se realiza mediante invitación institucional emitida por el hospital o centro de salud tras verificar fehacientemente tu identidad.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: codeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Código de Invitación / Token Institucional',
                  hintText: 'Ej: MED-ACT-8842-XP',
                  prefixIcon: Icon(Icons.qr_code_scanner_rounded),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Estados de verificación de cuenta:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.heading),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _buildStateBadge('Activa', Colors.green),
                  _buildStateBadge('Pendiente verificación', Colors.orange),
                  _buildStateBadge('Bloqueada', Colors.red),
                  _buildStateBadge('Vinculación expediente', Colors.blue),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _instantLogin('patient');
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D9488)),
            child: const Text('Validar y Acceder'),
          ),
        ],
      ),
    );
  }

  void _showServerConfigDialog(BuildContext context) {
    final hostCtrl = TextEditingController(text: ApiConfig.instance.host);
    String? probeStatus;
    bool probing = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.settings_ethernet_rounded, color: Color(0xFF0D9488)),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Conexión al Backend Compartido',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'MedDetect Móvil se conecta exactamente al mismo servidor FastAPI (:8000/:8001/:8002) y PostgreSQL que la plataforma web.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ActionChip(
                      label: const Text('Emulador Android (10.0.2.2)', style: TextStyle(fontSize: 11)),
                      onPressed: () => setDialogState(() => hostCtrl.text = '10.0.2.2'),
                    ),
                    ActionChip(
                      label: const Text('Localhost / USB adb', style: TextStyle(fontSize: 11)),
                      onPressed: () => setDialogState(() => hostCtrl.text = 'localhost'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: hostCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Host o IP LAN del Servidor (ej. 192.168.1.50)',
                    prefixIcon: Icon(Icons.lan_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
                if (probeStatus != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    probeStatus!,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: probeStatus!.startsWith('Conectado') ? Colors.green.shade700 : Colors.red.shade700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: probing
                  ? null
                  : () async {
                      setDialogState(() {
                        probing = true;
                        probeStatus = 'Verificando conexión con Core API (:8000)...';
                      });
                      final res = await ApiConfig.instance.checkBackendHealth(candidateHost: hostCtrl.text);
                      setDialogState(() {
                        probing = false;
                        probeStatus = res['ok'] == true
                            ? 'Conectado exitosamente a ${res['host']}:8000 (PostgreSQL activo)'
                            : 'Sin respuesta en ${res['host']}:8000 (${res['error']})';
                      });
                    },
              child: const Text('Probar conexión'),
            ),
            ElevatedButton(
              onPressed: () async {
                await ApiConfig.instance.setServerHost(hostCtrl.text);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D9488)),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStateBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
}
