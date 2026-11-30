import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../config/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/gestopago/pago_response.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/historial_provider.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/status_badge.dart';
import '../pago/comprobante_pago_screen.dart';

class HistorialScreen extends StatefulWidget {
  const HistorialScreen({super.key});

  @override
  State<HistorialScreen> createState() => _HistorialScreenState();
}

class _HistorialScreenState extends State<HistorialScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _recargar());
  }

  void _recargar() {
    final auth = context.read<AuthProvider>();
    context.read<HistorialProvider>().cargarHistorial(
          clienteId: auth.clienteId,
          numeroCuenta: auth.cuentaSeleccionada?.numeroCuenta,
        );
  }

  void _verComprobante(PagoServicioResponse pago) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ComprobantePagoScreen(pago: pago)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final historialProvider = context.watch<HistorialProvider>();
    final movimientos = historialProvider.movimientos;

    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: RefreshIndicator(
        color: AppTheme.primary,
        backgroundColor: AppTheme.cardBg,
        onRefresh: () async => _recargar(),
        child: Builder(
          builder: (context) {
            if (historialProvider.isLoading && movimientos.isEmpty) {
              return const Center(
                child: CircularProgressIndicator(color: AppTheme.primary),
              );
            }

            if (movimientos.isEmpty) {
              return EmptyStateView(
                icon: Icons.receipt_long_outlined,
                title: 'Sin movimientos registrados',
                message:
                    'Aquí aparecerán tus compras y transacciones con su comprobante.',
                actionText: 'Actualizar',
                onAction: _recargar,
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              itemCount: movimientos.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final pago = movimientos[index];
                final bool esExitosa = pago.isExitosa;
                final bool esRechazada = pago.isRechazada;
                final String estadoBadge = esRechazada
                    ? 'RECHAZADA'
                    : (pago.estado ?? 'EXITOSA');

                return Container(
                  decoration: BoxDecoration(
                    color: AppTheme.cardBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: esRechazada
                          ? AppTheme.danger.withValues(alpha: 0.45)
                          : AppTheme.borderColor,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _verComprobante(pago),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  pago.producto ?? 'Servicio GestoPago',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                    color: AppTheme.textPrimary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusBadge(estado: estadoBadge),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Folio: ${pago.folioGestoPago ?? (pago.idTransaccion != null ? '#${pago.idTransaccion}' : 'N/A')} • ${pago.servicio ?? 'GestoPago'}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (esRechazada &&
                              pago.mensajeGestoPago != null &&
                              pago.mensajeGestoPago!.trim().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              pago.mensajeGestoPago!,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.danger,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          const Divider(height: 16, color: AppTheme.borderColor),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Ref: ${pago.referencia ?? '-'}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.textSecondary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      Formatters.formatDateTime(pago.fecha),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    Formatters.formatCurrency(pago.monto),
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
                                      decoration: esRechazada
                                          ? TextDecoration.lineThrough
                                          : null,
                                      color: esExitosa
                                          ? AppTheme.accent
                                          : AppTheme.danger,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  OutlinedButton.icon(
                                    onPressed: () => _verComprobante(pago),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      side: const BorderSide(
                                        color: AppTheme.borderColor,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.receipt_long_outlined,
                                      size: 14,
                                      color: AppTheme.primaryLight,
                                    ),
                                    label: const Text(
                                      'Ticket',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}