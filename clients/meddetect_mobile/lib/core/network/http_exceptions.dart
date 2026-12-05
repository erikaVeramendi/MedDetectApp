/// Excepciones estructuradas de red y API
class AppException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic details;

  AppException(this.message, {this.statusCode, this.details});

  @override
  String toString() => 'AppException(statusCode: $statusCode, message: $message)';
}

class UnauthorizedException extends AppException {
  UnauthorizedException([super.message = 'Sesión caducada o no autorizada'])
      : super(statusCode: 401);
}

class ForbiddenException extends AppException {
  ForbiddenException([super.message = 'No posee permisos clínicos suficientes'])
      : super(statusCode: 403);
}

class NotFoundException extends AppException {
  NotFoundException([super.message = 'Recurso médico no encontrado'])
      : super(statusCode: 404);
}

class ServerException extends AppException {
  ServerException([super.message = 'Error interno en el servidor clínico'])
      : super(statusCode: 500);
}

class NetworkException extends AppException {
  NetworkException([super.message = 'Error de conectividad con la red médica']);
}
