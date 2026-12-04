import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/utils/validators.dart';
import '../data/patient_repository.dart';
import '../domain/patient_model.dart';

class RegisterPatientScreen extends StatefulWidget {
  const RegisterPatientScreen({super.key});

  @override
  State<RegisterPatientScreen> createState() => _RegisterPatientScreenState();
}

class _RegisterPatientScreenState extends State<RegisterPatientScreen> {
  final _formKey = GlobalKey<FormState>();
  final _rutController = TextEditingController();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _allergiesController = TextEditingController();
  final _exposureController = TextEditingController();

  DateTime _birthDate = DateTime(1985, 6, 15);
  String _gender = 'Masculino';
  bool _smoking = false;
  bool _asthma = false;
  bool _copd = false;
  bool _hypertension = false;
  bool _diabetes = false;
  bool _isSaving = false;

  Future<void> _pickBirthDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate,
      firstDate: DateTime(1910, 1, 1),
      lastDate: DateTime.now(),
      helpText: 'Seleccionar Fecha de Nacimiento',
      cancelText: 'Cancelar',
      confirmText: 'Confirmar',
    );
    if (picked != null && mounted) {
      setState(() => _birthDate = picked);
    }
  }

  void _savePatient() async {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() => _isSaving = true);

      final newPatient = PatientModel(
        id: 'pat_${DateTime.now().millisecondsSinceEpoch}',
        medicalRecordNumber: 'HC-2026-${(100 + DateTime.now().millisecond)}',
        nationalId: _rutController.text.trim(),
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
        birthDate: _birthDate,
        gender: _gender,
        phone: _phoneController.text.trim(),
        email: _emailController.text.trim(),
        address: _addressController.text.trim(),
        hasSmokingHistory: _smoking,
        hasAsthma: _asthma,
        hasCopd: _copd,
        hasHypertension: _hypertension,
        hasDiabetes: _diabetes,
        allergyNotes: _allergiesController.text.trim(),
        occupationalExposure: _exposureController.text.trim(),
        createdAt: DateTime.now(),
      );

      await PatientRepository().addPatient(newPatient);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Paciente registrado exitosamente en MedDetect'),
            backgroundColor: AppColors.success,
          ),
        );
        context.go('/patients');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      currentRoute: '/patients',
      title: 'Alta de Nuevo Paciente',
      subtitle: 'Registro demográfico y relevamiento de factores de riesgo respiratorio',
      actions: [
        OutlinedButton(
          onPressed: () => context.go('/patients'),
          child: const Text('Cancelar'),
        ),
      ],
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Datos Demográficos e Identificación', style: AppTypography.heading3),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _rutController,
                              decoration: const InputDecoration(labelText: 'RUT / Documento Nacional *'),
                              validator: ClinicalValidators.medicalRecordId,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _firstNameController,
                              decoration: const InputDecoration(labelText: 'Nombres *'),
                              validator: ClinicalValidators.requiredField,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _lastNameController,
                              decoration: const InputDecoration(labelText: 'Apellidos *'),
                              validator: ClinicalValidators.requiredField,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: _pickBirthDate,
                              borderRadius: BorderRadius.circular(8),
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Fecha de Nacimiento *',
                                  suffixIcon: Icon(Icons.calendar_today_rounded, size: 18),
                                ),
                                child: Text(
                                  DateFormat('dd/MM/yyyy').format(_birthDate),
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _gender,
                              decoration: const InputDecoration(labelText: 'Sexo Registral'),
                              items: const [
                                DropdownMenuItem(value: 'Masculino', child: Text('Masculino')),
                                DropdownMenuItem(value: 'Femenino', child: Text('Femenino')),
                                DropdownMenuItem(value: 'Otro', child: Text('Otro')),
                              ],
                              onChanged: (val) => setState(() => _gender = val ?? 'Masculino'),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _phoneController,
                              decoration: const InputDecoration(labelText: 'Teléfono de Contacto'),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _emailController,
                              decoration: const InputDecoration(labelText: 'Correo Electrónico'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _addressController,
                        decoration: const InputDecoration(labelText: 'Dirección de Residencia'),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Antecedentes respiratorios y factores de riesgo
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Factores de Riesgo y Antecedentes Respiratorios', style: AppTypography.heading3),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 24,
                        children: [
                          FilterChip(
                            label: const Text('Tabaquismo / Fumador Activo'),
                            selected: _smoking,
                            onSelected: (val) => setState(() => _smoking = val),
                          ),
                          FilterChip(
                            label: const Text('Asma'),
                            selected: _asthma,
                            onSelected: (val) => setState(() => _asthma = val),
                          ),
                          FilterChip(
                            label: const Text('EPOC'),
                            selected: _copd,
                            onSelected: (val) => setState(() => _copd = val),
                          ),
                          FilterChip(
                            label: const Text('Hipertensión Arterial'),
                            selected: _hypertension,
                            onSelected: (val) => setState(() => _hypertension = val),
                          ),
                          FilterChip(
                            label: const Text('Diabetes'),
                            selected: _diabetes,
                            onSelected: (val) => setState(() => _diabetes = val),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _exposureController,
                              decoration: const InputDecoration(
                                labelText: 'Exposición Ocupacional / Ambiental',
                                hintText: 'Ej. Minería, soldadura, humo de leña',
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _allergiesController,
                              decoration: const InputDecoration(
                                labelText: 'Alergias Conocidas',
                                hintText: 'Ej. Penicilina, AINES',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : _savePatient,
                  icon: const Icon(Icons.check, size: 18),
                  label: const Text('Guardar y Crear Ficha Clínica'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
