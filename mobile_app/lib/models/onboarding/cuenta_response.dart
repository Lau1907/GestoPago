class CuentaResponse {
  final int? id;
  final int? clienteId;
  final String numeroCuenta;
  final double saldo;
  final String estatus;

  CuentaResponse({
    this.id,
    this.clienteId,
    required this.numeroCuenta,
    required this.saldo,
    required this.estatus,
  });

  factory CuentaResponse.fromJson(Map<String, dynamic> json) {
    final rawClienteId = json['clienteId'] ??
        json['idCliente'] ??
        json['cliente_id'] ??
        json['cliente']?['id'];
    int? parsedClienteId;
    if (rawClienteId is int) {
      parsedClienteId = rawClienteId;
    } else if (rawClienteId != null) {
      parsedClienteId = int.tryParse(rawClienteId.toString());
    }

    return CuentaResponse(
      id: json['id'] as int?,
      clienteId: parsedClienteId,
      numeroCuenta: json['numeroCuenta'] as String? ?? '',
      saldo: json['saldo'] is num ? (json['saldo'] as num).toDouble() : 0.0,
      estatus: json['estatus'] as String? ?? 'A',
    );
  }

  CuentaResponse copyWith({
    int? id,
    int? clienteId,
    String? numeroCuenta,
    double? saldo,
    String? estatus,
  }) {
    return CuentaResponse(
      id: id ?? this.id,
      clienteId: clienteId ?? this.clienteId,
      numeroCuenta: numeroCuenta ?? this.numeroCuenta,
      saldo: saldo ?? this.saldo,
      estatus: estatus ?? this.estatus,
    );
  }

  bool get isActiva =>
      estatus.toUpperCase() == 'ACTIVA' || estatus.toUpperCase() == 'A';

  bool get isBloqueada => estatus.toUpperCase() == 'BLOQUEADA';
}