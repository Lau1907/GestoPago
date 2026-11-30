import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';

class SeguridadCuentaSheet extends StatefulWidget {
  const SeguridadCuentaSheet({super.key});

  @override
  State<SeguridadCuentaSheet> createState() => _SeguridadCuentaSheetState();
}

class _SeguridadCuentaSheetState extends State<SeguridadCuentaSheet> {
  bool _vistaNip = false;
  bool _verNip = false;
  bool _guardandoNip = false;
  String? _feedbackError;

  final _nipActualController = TextEditingController();
  final _nip1Controller = TextEditingController();
  final _nip2Controller = TextEditingController();

  @override
  void dispose() {
    _nipActualController.dispose();
    _nip1Controller.dispose();
    _nip2Controller.dispose();
    super.dispose();
  }

  void _abrirVistaNip() {
    setState(() {
      _vistaNip = true;
      _feedbackError = null;
      _nipActualController.clear();
      _nip1Controller.clear();
      _nip2Controller.clear();
    });
  }

  void _volverMenu() {
    setState(() {
      _vistaNip = false;
      _feedbackError = null;
      _nipActualController.clear();
      _nip1Controller.clear();
      _nip2Controller.clear();
    });
  }

  void _onToggleBloqueo() {
    final auth = context.read<AuthProvider>();
    final estabaBloqueada = auth.cuentaSeleccionada?.isBloqueada ?? false;
    auth.toggleBloqueoTarjeta();
    final ahoraBloqueada = !estabaBloqueada;

    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ahoraBloqueada
              ? 'Tarjeta bloqueada temporalmente'
              : 'Tarjeta reactivada exitosamente',
        ),
        backgroundColor: ahoraBloqueada ? AppTheme.warning : AppTheme.accent,
      ),
    );
  }

  Future<void> _onGuardarNip() async {
    final actual = _nipActualController.text.trim();
    final n1 = _nip1Controller.text.trim();
    final n2 = _nip2Controller.text.trim();

    if (actual.isNotEmpty && !RegExp(r'^\d{4}$').hasMatch(actual)) {
      setState(() => _feedbackError = 'El NIP actual debe tener exactamente 4 dígitos numéricos.');
      return;
    }
    if (!RegExp(r'^\d{4}$').hasMatch(n1)) {
      setState(() => _feedbackError = 'El nuevo NIP debe tener exactamente 4 dígitos numéricos.');
      return;
    }
    if (n1 != n2) {
      setState(() => _feedbackError = 'La confirmación del NIP no coincide.');
      return;
    }

    setState(() {
      _guardandoNip = true;
      _feedbackError = null;
    });

    try {
      await context.read<AuthProvider>().guardarNip(
            n1,
            pinActual: actual.isEmpty ? null : actual,
          );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tu NIP de 4 dígitos se guardó correctamente.'),
          backgroundColor: AppTheme.accent,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _guardandoNip = false;
        _feedbackError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cuenta = context.watch<AuthProvider>().cuentaSeleccionada;
    final bloqueada = cuenta?.isBloqueada ?? false;

    return Container(
      padding: EdgeInsets.only(
        top: 20,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: AppTheme.borderColor)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.borderSubtle,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (_vistaNip)
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: AppTheme.textSecondary),
                    onPressed: _guardandoNip ? null : _volverMenu,
                  )
                else
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.credit_card, color: AppTheme.primaryLight),
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _vistaNip ? 'Configurar NIP de Tarjeta' : 'Seguridad de Cuenta',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        _vistaNip
                            ? 'Ingresa tu NIP actual (si ya tienes uno) y tu nuevo NIP de 4 dígitos.'
                            : 'Administración de Tarjeta Débito',
                        style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: AppTheme.textSecondary),
                  onPressed: _guardandoNip ? null : () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderColor),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Número de Cuenta',
                        style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        cuenta?.numeroCuenta ?? '----',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: (bloqueada ? AppTheme.danger : AppTheme.accent)
                          .withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      bloqueada ? 'BLOQUEADA' : 'ACTIVA',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: bloqueada ? AppTheme.danger : AppTheme.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_feedbackError != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.danger.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.danger.withValues(alpha: 0.45)),
                ),
                child: Text(
                  _feedbackError!,
                  style: const TextStyle(fontSize: 12, color: AppTheme.textPrimary),
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (!_vistaNip) ...[
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppTheme.borderColor),
                ),
                tileColor: AppTheme.surface,
                leading: Icon(
                  bloqueada ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
                  color: bloqueada ? AppTheme.accent : AppTheme.warning,
                ),
                title: Text(
                  bloqueada ? 'Desbloquear y Activar Tarjeta' : 'Apagar / Bloquear Tarjeta',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                subtitle: Text(
                  bloqueada
                      ? 'Habilita tu tarjeta para compras y pagos de servicios.'
                      : 'Impide transacciones y cargos no reconocidos temporalmente.',
                  style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
                trailing: const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
                onTap: _onToggleBloqueo,
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppTheme.borderColor),
                ),
                tileColor: AppTheme.surface,
                leading: const Icon(Icons.pin_outlined, color: AppTheme.primaryLight),
                title: const Text(
                  'Configurar / Cambiar NIP',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                subtitle: const Text(
                  'Modifica tu NIP de 4 dígitos numéricos.',
                  style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
                trailing: const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
                onTap: _abrirVistaNip,
              ),
            ] else ...[
              TextField(
                controller: _nipActualController,
                obscureText: !_verNip,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                style: const TextStyle(color: AppTheme.textPrimary, letterSpacing: 6),
                decoration: const InputDecoration(
                  labelText: 'NIP Actual (4 dígitos, si ya existe)',
                  hintText: '••••',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nip1Controller,
                obscureText: !_verNip,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                style: const TextStyle(color: AppTheme.textPrimary, letterSpacing: 6),
                decoration: const InputDecoration(
                  labelText: 'Nuevo NIP (4 dígitos) *',
                  hintText: '••••',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nip2Controller,
                obscureText: !_verNip,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                style: const TextStyle(color: AppTheme.textPrimary, letterSpacing: 6),
                decoration: InputDecoration(
                  labelText: 'Confirmar NIP *',
                  hintText: '••••',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _verNip ? Icons.visibility_off : Icons.visibility,
                      color: AppTheme.textSecondary,
                    ),
                    onPressed: () => setState(() => _verNip = !_verNip),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _guardandoNip ? null : _onGuardarNip,
                child: _guardandoNip
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Guardar NIP de Tarjeta'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}