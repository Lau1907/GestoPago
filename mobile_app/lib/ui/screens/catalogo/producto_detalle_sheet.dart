import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../config/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/id_generator.dart';
import '../../../models/gestopago/producto_item.dart';
import '../../../providers/auth_provider.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/servicio_logo_widget.dart';
import '../pago/confirmacion_pago_dialog.dart';

class ProductoDetalleSheet extends StatefulWidget {
  final ProductoItem producto;

  const ProductoDetalleSheet({super.key, required this.producto});

  @override
  State<ProductoDetalleSheet> createState() => _ProductoDetalleSheetState();
}

class _ProductoDetalleSheetState extends State<ProductoDetalleSheet> {
  final _formKey = GlobalKey<FormState>();
  final _referenciaController = TextEditingController();
  final _montoController = TextEditingController();
  final _digitoVerificadorController = TextEditingController();

  late final String _idempotencyKey;
  String? _mensajeValidacion;
  String _tituloValidacion = 'Compra Rechazada:';
  bool _cerrarAlEntender = false;

  @override
  void initState() {
    super.initState();
    _idempotencyKey = IdGenerator.generateIdempotencyKey();
    if (widget.producto.tienePrecioFijo) {
      _montoController.text = widget.producto.precioFijoValor!.toStringAsFixed(2);
    }
  }

  void _onEntendido() {
    final debeCerrar = _cerrarAlEntender;
    setState(() {
      _mensajeValidacion = null;
      _cerrarAlEntender = false;
    });

    if (debeCerrar && Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  void _onContinuar() {
    setState(() {
      _mensajeValidacion = null;
      _tituloValidacion = 'Compra Rechazada:';
      _cerrarAlEntender = false;
    });

    if (!_formKey.currentState!.validate()) return;

    final authProvider = context.read<AuthProvider>();
    final cuenta = authProvider.cuentaSeleccionada;

    if (cuenta == null) {
      setState(() {
        _tituloValidacion = 'Compra Rechazada:';
        _mensajeValidacion =
            'No hay una cuenta bancaria activa seleccionada para realizar el pago.';
        _cerrarAlEntender = true;
      });
      return;
    }

    if (cuenta.isBloqueada) {
      setState(() {
        _tituloValidacion = 'Compra Rechazada:';
        _mensajeValidacion =
            'Tarjeta bloqueada temporalmente. Actívala desde Seguridad de Cuenta para autorizar pagos.';
        _cerrarAlEntender = true;
      });
      return;
    }

    final double monto = double.parse(_montoController.text.trim());

    if (cuenta.saldo < monto) {
      setState(() {
        _tituloValidacion = 'Compra Rechazada:';
        _mensajeValidacion =
            'Saldo insuficiente. Saldo disponible: \$${cuenta.saldo.toStringAsFixed(2)} MXN, requerido: \$${monto.toStringAsFixed(2)} MXN.';
        _cerrarAlEntender = widget.producto.tienePrecioFijo;
      });
      return;
    }

    Navigator.pop(context);

    showDialog(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (_) => ConfirmacionPagoDialog(
        producto: widget.producto,
        cuenta: cuenta,
        clienteId: authProvider.clienteId ?? 1,
        monto: monto,
        referencia: _referenciaController.text.trim(),
        digitoVerificador: _digitoVerificadorController.text.trim().isNotEmpty
            ? _digitoVerificadorController.text.trim()
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cuenta = context.watch<AuthProvider>().cuentaSeleccionada;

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
      child: Form(
        key: _formKey,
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ServicioLogoWidget(
                    producto: widget.producto,
                    size: 44,
                    fallbackIcon: Icons.payment,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.producto.producto,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.producto.servicio,
                          style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppTheme.textSecondary),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(height: 24, color: AppTheme.borderColor),

              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Cuenta a Debitar:',
                          style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                        ),
                        Text(
                          cuenta != null
                              ? Formatters.maskAccount(cuenta.numeroCuenta)
                              : 'Sin cuenta asignada',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Saldo Disponible:',
                          style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                        ),
                        Text(
                          cuenta != null
                              ? '\$${cuenta.saldo.toStringAsFixed(2)} MXN'
                              : '\$0.00 MXN',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: AppTheme.accent,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              CustomTextField(
                controller: _referenciaController,
                label: widget.producto.tipoReferencia != null &&
                        widget.producto.tipoReferencia!.isNotEmpty
                    ? 'Referencia del Servicio (${widget.producto.tipoReferencia}) *'
                    : 'Referencia del Servicio (Teléfono, Contrato o Cuenta) *',
                hint: 'Ej. 215205485314',
                prefixIcon: Icons.tag,
                keyboardType: TextInputType.text,
                validator: (val) {
                  if (val == null || val.trim().length < 3) {
                    return 'Por favor ingrese una referencia válida de al menos 3 caracteres.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              if (widget.producto.hasDigitoVerificador) ...[
                CustomTextField(
                  controller: _digitoVerificadorController,
                  label: 'Dígito Verificador *',
                  hint: 'Ej. 0 o 1',
                  prefixIcon: Icons.pin,
                  keyboardType: TextInputType.text,
                  validator: (val) {
                    if (widget.producto.hasDigitoVerificador &&
                        (val == null || val.trim().isEmpty)) {
                      return 'Este producto requiere obligatoriamente un dígito verificador.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
              ],

              CustomTextField(
                controller: _montoController,
                label: 'Monto a Pagar (MXN) *',
                hint: '0.00',
                prefixIcon: Icons.attach_money,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                enabled: !widget.producto.tienePrecioFijo,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Ingrese un monto monetario mayor a cero.';
                  }
                  final parsed = double.tryParse(val.trim());
                  if (parsed == null || parsed <= 0) {
                    return 'Ingrese un monto monetario mayor a cero.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),

              Text(
                'Clave Idempotencia: $_idempotencyKey',
                style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),

              if (_mensajeValidacion != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.danger.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.danger.withValues(alpha: 0.45)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.close,
                            color: AppTheme.danger,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _tituloValidacion,
                                  style: const TextStyle(
                                    color: Color(0xFFF87171),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _mensajeValidacion!,
                                  style: const TextStyle(
                                    color: Color(0xFFFECACA),
                                    fontSize: 12,
                                    height: 1.38,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _onEntendido,
                          icon: const Icon(Icons.check_circle_outline, size: 16),
                          label: const Text(
                            'Entendido',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFFFECACA),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 20),

              CustomButton(
                text: 'Continuar a Autorización →',
                onPressed: _onContinuar,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _referenciaController.dispose();
    _montoController.dispose();
    _digitoVerificadorController.dispose();
    super.dispose();
  }
}