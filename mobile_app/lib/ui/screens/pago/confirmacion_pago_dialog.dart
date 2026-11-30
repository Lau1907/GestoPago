import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../config/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/gestopago/producto_item.dart';
import '../../../models/onboarding/cuenta_response.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/historial_provider.dart';
import '../../../providers/pago_provider.dart';
import '../../widgets/custom_button.dart';
import 'comprobante_pago_screen.dart';

class ConfirmacionPagoDialog extends StatefulWidget {
  final ProductoItem producto;
  final CuentaResponse cuenta;
  final int clienteId;
  final double monto;
  final String referencia;
  final String? digitoVerificador;

  const ConfirmacionPagoDialog({
    super.key,
    required this.producto,
    required this.cuenta,
    required this.clienteId,
    required this.monto,
    required this.referencia,
    this.digitoVerificador,
  });

  @override
  State<ConfirmacionPagoDialog> createState() => _ConfirmacionPagoDialogState();
}

class _ConfirmacionPagoDialogState extends State<ConfirmacionPagoDialog> {
  final _pinController = TextEditingController();
  bool _verPin = false;
  String? _errorLocal;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PagoProvider>().iniciarNuevaTransaccion();
    });
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  String _limpiarMensajeError(String? raw, {required String fallback}) {
    if (raw == null || raw.trim().isEmpty) return fallback;
    var msg = raw.trim();
    msg = msg.replaceFirst(RegExp(r'^Exception:\s*', caseSensitive: false), '');

    if (msg.startsWith('{') && msg.endsWith('}')) {
      try {
        final decoded = jsonDecode(msg);
        if (decoded is Map<String, dynamic>) {
          final extracted = decoded['mensajeGestoPago'] ??
              decoded['mensaje'] ??
              decoded['message'] ??
              decoded['error'] ??
              decoded['detalle'];
          if (extracted != null && extracted.toString().trim().isNotEmpty) {
            msg = extracted.toString().trim();
          }
        }
      } catch (_) {}
    }

    if (msg.contains('SocketException') || msg.contains('ClientException')) {
      return 'No se pudo establecer comunicación con el servidor. Verifica tu conexión o la URL del backend.';
    }
    if (msg.contains('TimeoutException')) {
      return 'El servidor tardó demasiado en responder. Verifica el estado en Movimientos antes de reintentar.';
    }

    return msg;
  }

  Future<void> _onConfirmarPago() async {
    final authProvider = context.read<AuthProvider>();
    if (!authProvider.isAuthenticated) {
      Navigator.pop(context);
      return;
    }

    final cuentaActual = authProvider.cuentaSeleccionada ?? widget.cuenta;
    if (cuentaActual.isBloqueada) {
      setState(() {
        _errorLocal =
            'Tu tarjeta está bloqueada temporalmente. Actívala desde Seguridad de Cuenta para autorizar pagos.';
      });
      return;
    }

    final pin = _pinController.text.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      setState(() {
        _errorLocal = 'Ingresa tu NIP/PIN de seguridad de 4 dígitos para autorizar.';
      });
      return;
    }

    setState(() => _errorLocal = null);

    final pagoProvider = context.read<PagoProvider>();
    try {
      final response = await pagoProvider.ejecutarPago(
        clienteId: widget.clienteId,
        numeroCuenta: cuentaActual.numeroCuenta,
        idProducto: widget.producto.idProducto,
        monto: widget.monto,
        referencia: widget.referencia,
        digitoVerificador: widget.digitoVerificador,
        pin: pin,
      );

      if (!mounted) return;

      if (response != null &&
          (pagoProvider.estado == EstadoPago.exitoso ||
              pagoProvider.estado == EstadoPago.rechazado)) {
        authProvider.cargarDatosClienteYCuentas();
        context.read<HistorialProvider>().cargarHistorial(
              clienteId: authProvider.clienteId,
              numeroCuenta: cuentaActual.numeroCuenta,
            );

        Navigator.pop(context);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ComprobantePagoScreen(pago: response),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      if (!context.read<AuthProvider>().isAuthenticated) {
        Navigator.pop(context);
      }
    }
  }

  Widget _buildDetalleFila(String etiqueta, String valor, {bool isHighlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              etiqueta,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              valor,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isHighlight ? FontWeight.bold : FontWeight.w600,
                color: isHighlight ? AppTheme.accent : AppTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlertaBonita({
    required IconData icon,
    required String titulo,
    required String mensaje,
    required Color accentColor,
    required Color textColor,
    Widget? footerAction,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: accentColor, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: TextStyle(
                        color: accentColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      mensaje,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 12,
                        height: 1.38,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (footerAction != null) ...[
            const SizedBox(height: 10),
            footerAction,
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    if (!authProvider.isAuthenticated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && Navigator.canPop(context)) {
          Navigator.pop(context);
        }
      });
      return const SizedBox.shrink();
    }

    final pagoProvider = context.watch<PagoProvider>();

    return AlertDialog(
      backgroundColor: AppTheme.cardBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppTheme.borderColor),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      actionsPadding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      actionsOverflowButtonSpacing: 8,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
            ),
            child: const Icon(
              Icons.shopping_bag_outlined,
              color: AppTheme.primaryLight,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Confirmar Compra',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Revise los detalles y capture su NIP de seguridad para autorizar el débito:',
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderColor),
              ),
              child: Column(
                children: [
                  _buildDetalleFila('Servicio', widget.producto.servicio),
                  _buildDetalleFila('Producto', widget.producto.producto),
                  _buildDetalleFila('Referencia', widget.referencia),
                  if (widget.digitoVerificador != null &&
                      widget.digitoVerificador!.isNotEmpty)
                    _buildDetalleFila('Dígito Verif.', widget.digitoVerificador!),
                  _buildDetalleFila(
                    'Cuenta Origen',
                    Formatters.maskAccount(widget.cuenta.numeroCuenta),
                  ),
                  const Divider(height: 16, color: AppTheme.borderColor),
                  _buildDetalleFila(
                    'Importe a Debitar',
                    Formatters.formatCurrency(widget.monto),
                    isHighlight: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            TextField(
              controller: _pinController,
              obscureText: !_verPin,
              enabled: !pagoProvider.isProcesando,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              style: const TextStyle(
                color: AppTheme.textPrimary,
                letterSpacing: 6,
                fontWeight: FontWeight.bold,
              ),
              decoration: InputDecoration(
                labelText: 'NIP / PIN de Seguridad (4 dígitos)',
                hintText: '••••',
                prefixIcon: const Icon(
                  Icons.lock_outline,
                  color: AppTheme.primaryLight,
                  size: 20,
                ),
                suffixIcon: IconButton(
                  icon: Icon(
                    _verPin ? Icons.visibility_off : Icons.visibility,
                    color: AppTheme.textSecondary,
                  ),
                  onPressed: () => setState(() => _verPin = !_verPin),
                ),
              ),
            ),
            const SizedBox(height: 8),

            if (pagoProvider.currentIdempotencyKey != null)
              Text(
                'Clave Idempotencia: ${pagoProvider.currentIdempotencyKey}',
                style: const TextStyle(fontSize: 10, color: AppTheme.textSecondary),
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),

            const SizedBox(height: 12),

            if (_errorLocal != null) ...[
              _buildAlertaBonita(
                icon: Icons.warning_amber_rounded,
                titulo: 'Validación Requerida',
                mensaje: _errorLocal!,
                accentColor: AppTheme.warning,
                textColor: const Color(0xFFFDE68A),
              ),
            ] else if (pagoProvider.estado == EstadoPago.procesando) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.primary.withValues(alpha: 0.35)),
                ),
                child: const Row(
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: AppTheme.primaryLight,
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Conectando con GestoPago y validando operación...',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.primaryLight,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (pagoProvider.estado == EstadoPago.rechazado) ...[
              _buildAlertaBonita(
                icon: Icons.cancel_outlined,
                titulo: 'Operación Rechazada',
                mensaje: _limpiarMensajeError(
                  pagoProvider.errorMessage,
                  fallback:
                      'La operación fue rechazada por el proveedor. No se aplicó ningún cargo a su cuenta.',
                ),
                accentColor: AppTheme.danger,
                textColor: const Color(0xFFFECACA),
              ),
            ] else if (pagoProvider.estado == EstadoPago.pendienteRevision) ...[
              _buildAlertaBonita(
                icon: Icons.pending_actions_outlined,
                titulo: 'Operación en Revisión',
                mensaje: _limpiarMensajeError(
                  pagoProvider.errorMessage,
                  fallback:
                      'El proveedor no respondió a tiempo. Para su seguridad no se reintentó el cobro para evitar duplicidad.',
                ),
                accentColor: AppTheme.warning,
                textColor: const Color(0xFFFDE68A),
                footerAction: Center(
                  child: OutlinedButton.icon(
                    onPressed: () => pagoProvider.reconsultarTransaccion(),
                    icon: const Icon(Icons.sync, size: 16),
                    label: const Text(
                      'Reconsultar Estado',
                      style: TextStyle(fontSize: 12),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFFDE68A),
                      side: BorderSide(color: AppTheme.warning.withValues(alpha: 0.6)),
                    ),
                  ),
                ),
              ),
            ] else if (pagoProvider.estado == EstadoPago.errorConexion) ...[
              _buildAlertaBonita(
                icon: Icons.wifi_off_outlined,
                titulo: 'Sin Comunicación con el Servidor',
                mensaje: _limpiarMensajeError(
                  pagoProvider.errorMessage,
                  fallback:
                      'No se pudo conectar con el servidor. Verifica tu red o la URL configurada.',
                ),
                accentColor: AppTheme.warning,
                textColor: const Color(0xFFFDE68A),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (!pagoProvider.isProcesando)
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
        CustomButton(
          text: _obtenerTextoBoton(pagoProvider.estado),
          isLoading: pagoProvider.isProcesando,
          color: pagoProvider.estado == EstadoPago.rechazado ||
                  pagoProvider.estado == EstadoPago.errorConexion
              ? AppTheme.primary
              : AppTheme.accent,
          icon: pagoProvider.estado == EstadoPago.rechazado ||
                  pagoProvider.estado == EstadoPago.errorConexion
              ? Icons.refresh
              : Icons.check,
          isFullWidth: false,
          onPressed: _onConfirmarPago,
        ),
      ],
    );
  }

  String _obtenerTextoBoton(EstadoPago estado) {
    switch (estado) {
      case EstadoPago.rechazado:
        return 'Reintentar Compra';
      case EstadoPago.errorConexion:
        return 'Reintentar Conexión';
      case EstadoPago.pendienteRevision:
        return 'Reenviar Intento';
      default:
        return 'Autorizar Débito';
    }
  }
}