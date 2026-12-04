import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'api_http_client.dart';

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:8080',
);

const vehicleTypeOptions = [
  'SEDAN',
  'HATCHBACK',
  'SUV',
  'JEEP',
  'MICROBUS',
  'MINIBUS',
  'BUS',
  'TRUCK',
  'PICKUP',
  'DOUBLE_CAB_PICKUP',
  'VAN',
  'DELIVERY_VAN',
  'MOTORBIKE',
  'SCOOTER',
  'AUTO_RICKSHAW',
  'TAXI',
  'AMBULANCE',
  'TRACTOR',
  'SPECIAL_PURPOSE',
  'OTHER',
];
const vehicleFuelTypeOptions = [
  'PETROL',
  'DIESEL',
  'CNG',
  'HYBRID',
  'ELECTRIC',
  'OTHER',
];
const vehicleStatusFilterOptions = ['ACTIVE', 'MAINTENANCE', 'INACTIVE'];

class ApiException implements Exception {
  final String message;
  final int status;
  const ApiException(this.message, this.status);
  @override
  String toString() => message;
}

class AuthSession {
  final String token;
  final String fullName;
  final String email;
  const AuthSession(this.token, this.fullName, this.email);
  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(
    json['accessToken'] as String,
    json['fullName'] as String,
    json['email'] as String,
  );
}

class Vehicle {
  final String id;
  final String vehicleName, manufacturer, model, color, numberPlate;
  final String vehicleType, fuelType, status, assignedDepot;
  final String notes;
  final int seatCapacity, engineCc, manufactureYear;
  final DateTime? createdAt, updatedAt;

  const Vehicle({
    required this.id,
    required this.vehicleName,
    required this.manufacturer,
    required this.model,
    required this.color,
    required this.numberPlate,
    required this.vehicleType,
    required this.fuelType,
    required this.status,
    required this.assignedDepot,
    required this.notes,
    required this.seatCapacity,
    required this.engineCc,
    required this.manufactureYear,
    this.createdAt,
    this.updatedAt,
  });

  factory Vehicle.fromJson(Map<String, dynamic> json) => Vehicle(
    id: json['id'] as String,
    vehicleName: json['vehicleName'] as String,
    manufacturer: json['manufacturer'] as String,
    model: json['model'] as String,
    color: json['color'] as String,
    numberPlate: json['numberPlate'] as String,
    vehicleType: json['vehicleType'] as String,
    fuelType: json['fuelType'] as String,
    status: json['status'] as String,
    assignedDepot: json['assignedDepot'] as String,
    notes: (json['notes'] as String?) ?? '',
    seatCapacity: json['seatCapacity'] as int,
    engineCc: json['engineCc'] as int,
    manufactureYear: json['manufactureYear'] as int,
    createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? ''),
    updatedAt: DateTime.tryParse((json['updatedAt'] as String?) ?? ''),
  );

  Map<String, dynamic> toRequest() => {
    'vehicleName': vehicleName,
    'manufacturer': manufacturer,
    'model': model,
    'color': color,
    'numberPlate': numberPlate,
    'vehicleType': vehicleType,
    'fuelType': fuelType,
    'status': status,
    'assignedDepot': assignedDepot,
    'notes': notes,
    'seatCapacity': seatCapacity,
    'engineCc': engineCc,
    'manufactureYear': manufactureYear,
  };
}

class VehiclePage {
  final List<Vehicle> items;
  final int total, page, size, totalPages;
  const VehiclePage(
    this.items,
    this.total,
    this.page,
    this.size,
    this.totalPages,
  );
  factory VehiclePage.fromJson(Map<String, dynamic> data) => VehiclePage(
    (data['items'] as List)
        .map((e) => Vehicle.fromJson(e as Map<String, dynamic>))
        .toList(),
    data['total'] as int,
    data['page'] as int,
    data['size'] as int,
    data['totalPages'] as int,
  );
}

enum MaintenanceType {
  routineService,
  engineRepair,
  oilChange,
  tyreReplacement,
  brakeService,
  batteryReplacement,
  electricalRepair,
  inspection,
  other;

  String get apiValue => switch (this) {
    MaintenanceType.routineService => 'ROUTINE_SERVICE',
    MaintenanceType.engineRepair => 'ENGINE_REPAIR',
    MaintenanceType.oilChange => 'OIL_CHANGE',
    MaintenanceType.tyreReplacement => 'TYRE_REPLACEMENT',
    MaintenanceType.brakeService => 'BRAKE_SERVICE',
    MaintenanceType.batteryReplacement => 'BATTERY_REPLACEMENT',
    MaintenanceType.electricalRepair => 'ELECTRICAL_REPAIR',
    MaintenanceType.inspection => 'INSPECTION',
    MaintenanceType.other => 'OTHER',
  };

  String get label => switch (this) {
    MaintenanceType.routineService => 'Routine service',
    MaintenanceType.engineRepair => 'Engine repair',
    MaintenanceType.oilChange => 'Oil change',
    MaintenanceType.tyreReplacement => 'Tyre replacement',
    MaintenanceType.brakeService => 'Brake service',
    MaintenanceType.batteryReplacement => 'Battery replacement',
    MaintenanceType.electricalRepair => 'Electrical repair',
    MaintenanceType.inspection => 'Inspection',
    MaintenanceType.other => 'Other',
  };

  static MaintenanceType fromApi(String value) => switch (value) {
    'ROUTINE_SERVICE' => MaintenanceType.routineService,
    'ENGINE_REPAIR' => MaintenanceType.engineRepair,
    'OIL_CHANGE' => MaintenanceType.oilChange,
    'TYRE_REPLACEMENT' => MaintenanceType.tyreReplacement,
    'BRAKE_SERVICE' => MaintenanceType.brakeService,
    'BATTERY_REPLACEMENT' => MaintenanceType.batteryReplacement,
    'ELECTRICAL_REPAIR' => MaintenanceType.electricalRepair,
    'INSPECTION' => MaintenanceType.inspection,
    'OTHER' => MaintenanceType.other,
    _ => throw FormatException('Unknown maintenance type: $value'),
  };
}

enum MaintenanceStatus {
  scheduled,
  inProgress,
  completed,
  cancelled;

  String get apiValue => switch (this) {
    MaintenanceStatus.scheduled => 'SCHEDULED',
    MaintenanceStatus.inProgress => 'IN_PROGRESS',
    MaintenanceStatus.completed => 'COMPLETED',
    MaintenanceStatus.cancelled => 'CANCELLED',
  };

  String get label => switch (this) {
    MaintenanceStatus.scheduled => 'Scheduled',
    MaintenanceStatus.inProgress => 'In progress',
    MaintenanceStatus.completed => 'Completed',
    MaintenanceStatus.cancelled => 'Cancelled',
  };

  static MaintenanceStatus fromApi(String value) => switch (value) {
    'SCHEDULED' => MaintenanceStatus.scheduled,
    'IN_PROGRESS' => MaintenanceStatus.inProgress,
    'COMPLETED' => MaintenanceStatus.completed,
    'CANCELLED' => MaintenanceStatus.cancelled,
    _ => throw FormatException('Unknown maintenance status: $value'),
  };
}

class MaintenanceRecord {
  final String id;
  final String vehicleId;
  final String vehicleName;
  final String numberPlate;
  final MaintenanceType maintenanceType;
  final DateTime serviceDate;
  final DateTime? completedDate;
  final String? cost;
  final String workshop;
  final int? odometerKm;
  final MaintenanceStatus maintenanceStatus;
  final DateTime? nextServiceDate;
  final String notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const MaintenanceRecord({
    required this.id,
    required this.vehicleId,
    required this.vehicleName,
    required this.numberPlate,
    required this.maintenanceType,
    required this.serviceDate,
    required this.completedDate,
    required this.cost,
    required this.workshop,
    required this.odometerKm,
    required this.maintenanceStatus,
    required this.nextServiceDate,
    required this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  factory MaintenanceRecord.fromJson(
    Map<String, dynamic> json,
  ) => MaintenanceRecord(
    id: json['id'] as String,
    vehicleId: json['vehicleId'] as String,
    vehicleName: json['vehicleName'] as String,
    numberPlate: json['numberPlate'] as String,
    maintenanceType: MaintenanceType.fromApi(json['maintenanceType'] as String),
    serviceDate: DateTime.parse(json['serviceDate'] as String),
    completedDate: DateTime.tryParse((json['completedDate'] as String?) ?? ''),
    cost: json['cost']?.toString(),
    workshop: json['workshop'] as String,
    odometerKm: json['odometerKm'] as int?,
    maintenanceStatus: MaintenanceStatus.fromApi(
      json['maintenanceStatus'] as String,
    ),
    nextServiceDate: DateTime.tryParse(
      (json['nextServiceDate'] as String?) ?? '',
    ),
    notes: (json['notes'] as String?) ?? '',
    createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? ''),
    updatedAt: DateTime.tryParse((json['updatedAt'] as String?) ?? ''),
  );
}

enum VehicleDocumentType {
  registration,
  taxToken,
  insurance,
  fitnessCertificate,
  routePermit,
  other;

  String get apiValue => switch (this) {
    VehicleDocumentType.registration => 'REGISTRATION',
    VehicleDocumentType.taxToken => 'TAX_TOKEN',
    VehicleDocumentType.insurance => 'INSURANCE',
    VehicleDocumentType.fitnessCertificate => 'FITNESS_CERTIFICATE',
    VehicleDocumentType.routePermit => 'ROUTE_PERMIT',
    VehicleDocumentType.other => 'OTHER',
  };

  String get label => switch (this) {
    VehicleDocumentType.registration => 'Registration certificate',
    VehicleDocumentType.taxToken => 'Tax token',
    VehicleDocumentType.insurance => 'Insurance certificate',
    VehicleDocumentType.fitnessCertificate => 'Fitness certificate',
    VehicleDocumentType.routePermit => 'Route permit',
    VehicleDocumentType.other => 'Other',
  };

  static VehicleDocumentType fromApi(String value) => switch (value) {
    'REGISTRATION' => VehicleDocumentType.registration,
    'TAX_TOKEN' => VehicleDocumentType.taxToken,
    'INSURANCE' => VehicleDocumentType.insurance,
    'FITNESS_CERTIFICATE' => VehicleDocumentType.fitnessCertificate,
    'ROUTE_PERMIT' => VehicleDocumentType.routePermit,
    'OTHER' => VehicleDocumentType.other,
    _ => throw FormatException('Unknown vehicle document type: $value'),
  };
}

class VehicleDocument {
  final String id;
  final String vehicleId;
  final VehicleDocumentType documentType;
  final String? documentNumber;
  final String documentName;
  final String originalFilename;
  final String contentType;
  final int fileSizeBytes;
  final DateTime issueDate;
  final DateTime? expiryDate;
  final bool current;
  final DateTime uploadedAt;

  const VehicleDocument({
    required this.id,
    required this.vehicleId,
    required this.documentType,
    required this.documentNumber,
    required this.documentName,
    required this.originalFilename,
    required this.contentType,
    required this.fileSizeBytes,
    required this.issueDate,
    required this.expiryDate,
    required this.current,
    required this.uploadedAt,
  });

  factory VehicleDocument.fromJson(Map<String, dynamic> json) =>
      VehicleDocument(
        id: json['id'] as String,
        vehicleId: json['vehicleId'] as String,
        documentType: VehicleDocumentType.fromApi(
          json['documentType'] as String,
        ),
        documentNumber: json['documentNumber'] as String?,
        documentName: json['documentName'] as String,
        originalFilename: json['originalFilename'] as String,
        contentType: json['contentType'] as String,
        fileSizeBytes: json['fileSizeBytes'] as int,
        issueDate: DateTime.parse(json['issueDate'] as String),
        expiryDate: DateTime.tryParse((json['expiryDate'] as String?) ?? ''),
        current: json['current'] as bool,
        uploadedAt: DateTime.parse(json['uploadedAt'] as String),
      );
}

class VehicleDocumentAlert {
  final String id;
  final String type;
  final String vehicleId;
  final String vehicleName;
  final String numberPlate;
  final VehicleDocumentType documentType;
  final String documentName;
  final DateTime? expiryDate;
  final int? daysUntilExpiry;
  final String message;

  const VehicleDocumentAlert({
    required this.id,
    required this.type,
    required this.vehicleId,
    required this.vehicleName,
    required this.numberPlate,
    required this.documentType,
    required this.documentName,
    required this.expiryDate,
    required this.daysUntilExpiry,
    required this.message,
  });

  factory VehicleDocumentAlert.fromJson(Map<String, dynamic> json) =>
      VehicleDocumentAlert(
        id: json['id'] as String,
        type: json['type'] as String,
        vehicleId: json['vehicleId'] as String,
        vehicleName: json['vehicleName'] as String,
        numberPlate: json['numberPlate'] as String,
        documentType: VehicleDocumentType.fromApi(
          json['documentType'] as String,
        ),
        documentName: json['documentName'] as String,
        expiryDate: DateTime.tryParse((json['expiryDate'] as String?) ?? ''),
        daysUntilExpiry: json['daysUntilExpiry'] as int?,
        message: json['message'] as String,
      );
}

class FleetSummary {
  final int total, active, available, assigned, maintenance, inactive;
  const FleetSummary({
    required this.total,
    required this.active,
    required this.available,
    required this.assigned,
    required this.maintenance,
    required this.inactive,
  });

  factory FleetSummary.fromJson(Map<String, dynamic> json) => FleetSummary(
    total: json['total'] as int,
    active: json['active'] as int,
    available: json['available'] as int,
    assigned: json['assigned'] as int,
    maintenance: json['maintenance'] as int,
    inactive: json['inactive'] as int,
  );
}

class DashboardSummary {
  final DashboardVehicleSummary vehicles;
  final DashboardDriverSummary drivers;
  final DashboardDocumentSummary documents;
  final DashboardMaintenanceSummary maintenance;

  const DashboardSummary({
    required this.vehicles,
    required this.drivers,
    required this.documents,
    required this.maintenance,
  });

  factory DashboardSummary.fromJson(Map<String, dynamic> json) =>
      DashboardSummary(
        vehicles: DashboardVehicleSummary.fromJson(
          json['vehicles'] as Map<String, dynamic>,
        ),
        drivers: DashboardDriverSummary.fromJson(
          json['drivers'] as Map<String, dynamic>,
        ),
        documents: DashboardDocumentSummary.fromJson(
          json['documents'] as Map<String, dynamic>,
        ),
        maintenance: DashboardMaintenanceSummary.fromJson(
          json['maintenance'] as Map<String, dynamic>,
        ),
      );
}

class DashboardVehicleSummary {
  final int total, active, maintenance, inactive, assigned, unassigned;

  const DashboardVehicleSummary({
    required this.total,
    required this.active,
    required this.maintenance,
    required this.inactive,
    required this.assigned,
    required this.unassigned,
  });

  factory DashboardVehicleSummary.fromJson(Map<String, dynamic> json) =>
      DashboardVehicleSummary(
        total: json['total'] as int,
        active: json['active'] as int,
        maintenance: json['maintenance'] as int,
        inactive: json['inactive'] as int,
        assigned: json['assigned'] as int,
        unassigned: json['unassigned'] as int,
      );
}

class DashboardDriverSummary {
  final int total, assigned, available, onLeave;

  const DashboardDriverSummary({
    required this.total,
    required this.assigned,
    required this.available,
    required this.onLeave,
  });

  factory DashboardDriverSummary.fromJson(Map<String, dynamic> json) =>
      DashboardDriverSummary(
        total: json['total'] as int,
        assigned: json['assigned'] as int,
        available: json['available'] as int,
        onLeave: json['onLeave'] as int,
      );
}

class DashboardDocumentSummary {
  final int total, valid, expiringSoon, expired, notApplicable;

  const DashboardDocumentSummary({
    required this.total,
    required this.valid,
    required this.expiringSoon,
    required this.expired,
    required this.notApplicable,
  });

  factory DashboardDocumentSummary.fromJson(Map<String, dynamic> json) =>
      DashboardDocumentSummary(
        total: json['total'] as int,
        valid: json['valid'] as int,
        expiringSoon: json['expiringSoon'] as int,
        expired: json['expired'] as int,
        notApplicable: json['notApplicable'] as int,
      );
}

class DashboardMaintenanceSummary {
  final int inProgress, completedThisMonth, scheduled;
  final String monthlyCost, currency;

  const DashboardMaintenanceSummary({
    required this.inProgress,
    required this.completedThisMonth,
    required this.scheduled,
    required this.monthlyCost,
    required this.currency,
  });

  factory DashboardMaintenanceSummary.fromJson(Map<String, dynamic> json) =>
      DashboardMaintenanceSummary(
        inProgress: json['inProgress'] as int,
        completedThisMonth: json['completedThisMonth'] as int,
        scheduled: json['scheduled'] as int,
        monthlyCost: json['monthlyCost'].toString(),
        currency: json['currency'] as String,
      );
}

class Driver {
  final String id;
  final String fullName;
  final String phoneNumber;
  final String? email;
  final String licenseNumber;
  final String licenseType;
  final DateTime licenseExpiryDate;
  final DateTime joiningDate;
  final String assignedDepot;
  final String driverStatus;
  final String notes;
  final bool available;
  final String? currentAssignmentId;
  final String? currentVehicleId;
  final String? currentVehicleName;
  final String? currentVehicleNumberPlate;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Driver({
    required this.id,
    required this.fullName,
    required this.phoneNumber,
    required this.email,
    required this.licenseNumber,
    required this.licenseType,
    required this.licenseExpiryDate,
    required this.joiningDate,
    required this.assignedDepot,
    required this.driverStatus,
    required this.notes,
    required this.available,
    required this.currentAssignmentId,
    required this.currentVehicleId,
    required this.currentVehicleName,
    required this.currentVehicleNumberPlate,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Driver.fromJson(Map<String, dynamic> json) => Driver(
    id: json['id'] as String,
    fullName: json['fullName'] as String,
    phoneNumber: json['phoneNumber'] as String,
    email: json['email'] as String?,
    licenseNumber: json['licenseNumber'] as String,
    licenseType: json['licenseType'] as String,
    licenseExpiryDate: DateTime.parse(json['licenseExpiryDate'] as String),
    joiningDate: DateTime.parse(json['joiningDate'] as String),
    assignedDepot: json['assignedDepot'] as String,
    driverStatus: json['driverStatus'] as String,
    notes: (json['notes'] as String?) ?? '',
    available: json['available'] as bool,
    currentAssignmentId: json['currentAssignmentId'] as String?,
    currentVehicleId: json['currentVehicleId'] as String?,
    currentVehicleName: json['currentVehicleName'] as String?,
    currentVehicleNumberPlate: json['currentVehicleNumberPlate'] as String?,
    createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? ''),
    updatedAt: DateTime.tryParse((json['updatedAt'] as String?) ?? ''),
  );
}

class DriverAssignment {
  final String id;
  final String vehicleId;
  final String vehicleName;
  final String vehicleNumberPlate;
  final String driverId;
  final String driverName;
  final String licenseNumber;
  final DateTime assignedAt;
  final DateTime? endedAt;
  final String assignedBy;
  final String notes;
  final String? endReason;

  const DriverAssignment({
    required this.id,
    required this.vehicleId,
    required this.vehicleName,
    required this.vehicleNumberPlate,
    required this.driverId,
    required this.driverName,
    required this.licenseNumber,
    required this.assignedAt,
    required this.endedAt,
    required this.assignedBy,
    required this.notes,
    required this.endReason,
  });

  factory DriverAssignment.fromJson(Map<String, dynamic> json) =>
      DriverAssignment(
        id: json['id'] as String,
        vehicleId: json['vehicleId'] as String,
        vehicleName: json['vehicleName'] as String,
        vehicleNumberPlate: json['vehicleNumberPlate'] as String,
        driverId: json['driverId'] as String,
        driverName: json['driverName'] as String,
        licenseNumber: json['licenseNumber'] as String,
        assignedAt: DateTime.parse(json['assignedAt'] as String),
        endedAt: DateTime.tryParse((json['endedAt'] as String?) ?? ''),
        assignedBy: json['assignedBy'] as String,
        notes: (json['notes'] as String?) ?? '',
        endReason: json['endReason'] as String?,
      );
}

class ApiClient {
  final http.Client _http;
  String? token;
  Future<AuthSession?>? _refreshInProgress;

  ApiClient({http.Client? httpClient})
    : _http = httpClient ?? createApiHttpClient();

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
    bool refreshOnUnauthorized = true,
  }) async {
    var response = await _sendJsonRequest(
      method,
      path,
      body: body,
      authenticated: authenticated,
    );
    if (response.statusCode == 401 &&
        authenticated &&
        token != null &&
        refreshOnUnauthorized) {
      final session = await _refreshAccessToken();
      if (session != null) {
        response = await _sendJsonRequest(
          method,
          path,
          body: body,
          authenticated: true,
        );
      }
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      return jsonDecode(response.body);
    }
    _throwResponseError(response);
  }

  Future<http.Response> _sendJsonRequest(
    String method,
    String path, {
    Map<String, dynamic>? body,
    required bool authenticated,
  }) async {
    final base = apiBaseUrl.replaceFirst(RegExp(r'/$'), '');
    final uri = Uri.parse('$base$path');
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (authenticated && token != null) {
      headers['Authorization'] = 'Bearer $token';
    }
    http.Response response;
    try {
      final encoded = body == null ? null : jsonEncode(body);
      response = switch (method) {
        'GET' => await _http.get(uri, headers: headers),
        'POST' => await _http.post(uri, headers: headers, body: encoded),
        'PUT' => await _http.put(uri, headers: headers, body: encoded),
        'PATCH' => await _http.patch(uri, headers: headers, body: encoded),
        'DELETE' => await _http.delete(uri, headers: headers),
        _ => throw ArgumentError('Unsupported HTTP method'),
      };
    } catch (error) {
      throw ApiException(
        'Cannot reach the server. Check your connection and API URL.',
        0,
      );
    }
    return response;
  }

  Never _throwResponseError(http.Response response) {
    String message = switch (response.statusCode) {
      401 => 'Your session has expired or your credentials are invalid.',
      403 => 'You do not have permission to do this.',
      409 => 'An account or active vehicle with this value already exists.',
      _ => 'Request failed (${response.statusCode}).',
    };
    try {
      final json = jsonDecode(response.body);
      if (json is Map<String, dynamic> && json['message'] is String) {
        message = json['message'] as String;
      }
    } catch (_) {}
    throw ApiException(message, response.statusCode);
  }

  Future<http.Response> _multipartRequest(
    http.MultipartRequest Function() createRequest,
  ) async {
    Future<http.Response> send(http.MultipartRequest request) async {
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      try {
        return await http.Response.fromStream(await _http.send(request));
      } catch (error) {
        throw ApiException(
          'Cannot reach the server. Check your connection and API URL.',
          0,
        );
      }
    }

    var response = await send(createRequest());
    if (response.statusCode == 401 && token != null) {
      final session = await _refreshAccessToken();
      if (session != null) response = await send(createRequest());
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response;
    }
    _throwResponseError(response);
  }

  Future<AuthSession> signIn(String email, String password) async {
    final data = await _request(
      'POST',
      '/api/v1/auth/login',
      body: {'email': email, 'password': password},
      authenticated: false,
    );
    final session = AuthSession.fromJson(data as Map<String, dynamic>);
    token = session.token;
    return session;
  }

  Future<AuthSession> signUp(String name, String email, String password) async {
    final data = await _request(
      'POST',
      '/api/v1/auth/register',
      body: {'fullName': name, 'email': email, 'password': password},
      authenticated: false,
    );
    final session = AuthSession.fromJson(data as Map<String, dynamic>);
    token = session.token;
    return session;
  }

  Future<AuthSession?> restoreSession() => _refreshAccessToken();

  Future<AuthSession?> _refreshAccessToken() {
    final currentRefresh = _refreshInProgress;
    if (currentRefresh != null) return currentRefresh;
    late final Future<AuthSession?> refresh;
    refresh = _performRefresh().whenComplete(() {
      if (identical(_refreshInProgress, refresh)) {
        _refreshInProgress = null;
      }
    });
    _refreshInProgress = refresh;
    return refresh;
  }

  Future<AuthSession?> _performRefresh() async {
    try {
      final data = await _request(
        'POST',
        '/api/v1/auth/refresh',
        authenticated: false,
        refreshOnUnauthorized: false,
      );
      final session = AuthSession.fromJson(data as Map<String, dynamic>);
      token = session.token;
      return session;
    } on ApiException catch (error) {
      if (error.status == 401) {
        token = null;
        return null;
      }
      rethrow;
    }
  }

  Future<VehiclePage> listVehicles({
    int page = 0,
    String search = '',
    int size = 6,
    String? status,
    String? vehicleType,
    String? fuelType,
    String? assignmentStatus,
    String sortBy = 'createdAt',
    String direction = 'desc',
  }) async {
    final parameters = <String, String>{
      'page': '$page',
      'size': '$size',
      'sortBy': sortBy,
      'direction': direction,
    };
    if (search.isNotEmpty) parameters['search'] = search;
    if (status != null) parameters['status'] = status;
    if (vehicleType != null) parameters['vehicleType'] = vehicleType;
    if (fuelType != null) parameters['fuelType'] = fuelType;
    if (assignmentStatus != null) {
      parameters['assignmentStatus'] = assignmentStatus;
    }
    final query = Uri(queryParameters: parameters).query;
    final data = await _request('GET', '/api/v1/vehicles?$query');
    return VehiclePage.fromJson(data as Map<String, dynamic>);
  }

  Future<FleetSummary> getFleetSummary() async {
    final data = await _request('GET', '/api/v1/vehicles/summary');
    return FleetSummary.fromJson(data as Map<String, dynamic>);
  }

  Future<DashboardSummary> getDashboardSummary() async {
    final data = await _request('GET', '/api/v1/dashboard/summary');
    return DashboardSummary.fromJson(data as Map<String, dynamic>);
  }

  Future<Vehicle> getVehicle(String id) async {
    final data = await _request('GET', '/api/v1/vehicles/$id');
    return Vehicle.fromJson(data as Map<String, dynamic>);
  }

  Future<List<Driver>> listDrivers() async {
    final data = await _request('GET', '/api/v1/drivers');
    return (data as List)
        .map((item) => Driver.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Driver> getDriver(String id) async {
    final data = await _request('GET', '/api/v1/drivers/$id');
    return Driver.fromJson(data as Map<String, dynamic>);
  }

  Future<Driver> createDriver(Map<String, dynamic> body) async {
    final data = await _request('POST', '/api/v1/drivers', body: body);
    return Driver.fromJson(data as Map<String, dynamic>);
  }

  Future<Driver> updateDriver(String id, Map<String, dynamic> body) async {
    final data = await _request('PUT', '/api/v1/drivers/$id', body: body);
    return Driver.fromJson(data as Map<String, dynamic>);
  }

  Future<Driver> changeDriverStatus(String id, String status) async {
    final data = await _request(
      'PATCH',
      '/api/v1/drivers/$id/status',
      body: {'status': status},
    );
    return Driver.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteDriver(String id) async {
    await _request('DELETE', '/api/v1/drivers/$id');
  }

  Future<List<DriverAssignment>> listDriverAssignments(String driverId) async {
    final data = await _request('GET', '/api/v1/drivers/$driverId/assignments');
    return (data as List)
        .map((item) => DriverAssignment.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<DriverAssignment> assignDriver({
    required String vehicleId,
    required String driverId,
    String notes = '',
  }) async {
    final data = await _request(
      'POST',
      '/api/v1/vehicles/$vehicleId/assignments',
      body: {'driverId': driverId, 'notes': notes},
    );
    return DriverAssignment.fromJson(data as Map<String, dynamic>);
  }

  Future<List<DriverAssignment>> listVehicleAssignments(
    String vehicleId,
  ) async {
    final data = await _request(
      'GET',
      '/api/v1/vehicles/$vehicleId/assignments',
    );
    return (data as List)
        .map((item) => DriverAssignment.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<DriverAssignment?> currentVehicleAssignment(String vehicleId) async {
    final data = await _request(
      'GET',
      '/api/v1/vehicles/$vehicleId/assignments/current',
    );
    return data == null
        ? null
        : DriverAssignment.fromJson(data as Map<String, dynamic>);
  }

  Future<DriverAssignment> endDriverAssignment({
    required String assignmentId,
    String endReason = '',
    String notes = '',
  }) async {
    final data = await _request(
      'PATCH',
      '/api/v1/assignments/$assignmentId/end',
      body: {'endReason': endReason, 'notes': notes},
    );
    return DriverAssignment.fromJson(data as Map<String, dynamic>);
  }

  Future<List<VehicleDocumentAlert>> getVehicleDocumentAlerts() async {
    final data = await _request('GET', '/api/v1/notifications');
    return (data as List)
        .map(
          (item) => VehicleDocumentAlert.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  Future<Vehicle> createVehicle(Map<String, dynamic> body) async {
    final data = await _request('POST', '/api/v1/vehicles', body: body);
    return Vehicle.fromJson(data as Map<String, dynamic>);
  }

  Future<void> updateVehicle(String id, Map<String, dynamic> body) async {
    await _request('PUT', '/api/v1/vehicles/$id', body: body);
  }

  Future<Vehicle> changeVehicleStatus(String id, String status) async {
    final data = await _request(
      'PATCH',
      '/api/v1/vehicles/$id/status',
      body: {'status': status},
    );
    return Vehicle.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteVehicle(String id) async {
    await _request('DELETE', '/api/v1/vehicles/$id');
  }

  Future<List<MaintenanceRecord>> listMaintenanceRecords() async {
    final data = await _request('GET', '/api/v1/maintenance');
    return (data as List)
        .map((item) => MaintenanceRecord.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<MaintenanceRecord>> listVehicleMaintenance(
    String vehicleId,
  ) async {
    final data = await _request(
      'GET',
      '/api/v1/vehicles/$vehicleId/maintenance',
    );
    return (data as List)
        .map((item) => MaintenanceRecord.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<MaintenanceRecord> createMaintenanceRecord({
    required String vehicleId,
    required MaintenanceType maintenanceType,
    required DateTime serviceDate,
    required String workshop,
    required String notes,
    MaintenanceStatus maintenanceStatus = MaintenanceStatus.scheduled,
    String? cost,
    int? odometerKm,
    DateTime? nextServiceDate,
  }) async {
    final data = await _request(
      'POST',
      '/api/v1/vehicles/$vehicleId/maintenance',
      body: _maintenanceBody(
        maintenanceType: maintenanceType,
        serviceDate: serviceDate,
        workshop: workshop,
        notes: notes,
        maintenanceStatus: maintenanceStatus,
        cost: cost,
        odometerKm: odometerKm,
        nextServiceDate: nextServiceDate,
      ),
    );
    return MaintenanceRecord.fromJson(data as Map<String, dynamic>);
  }

  Future<MaintenanceRecord> updateMaintenanceRecord({
    required String recordId,
    required MaintenanceType maintenanceType,
    required DateTime serviceDate,
    required String workshop,
    required String notes,
    String? cost,
    int? odometerKm,
    DateTime? completedDate,
    DateTime? nextServiceDate,
  }) async {
    final data = await _request(
      'PUT',
      '/api/v1/maintenance/$recordId',
      body: {
        ..._maintenanceBody(
          maintenanceType: maintenanceType,
          serviceDate: serviceDate,
          workshop: workshop,
          notes: notes,
          cost: cost,
          odometerKm: odometerKm,
          nextServiceDate: nextServiceDate,
        ),
        'completedDate': completedDate == null
            ? null
            : _dateOnly(completedDate),
      },
    );
    return MaintenanceRecord.fromJson(data as Map<String, dynamic>);
  }

  Future<MaintenanceRecord> changeMaintenanceStatus({
    required String recordId,
    required MaintenanceStatus maintenanceStatus,
    DateTime? completedDate,
    String? cost,
  }) async {
    final data = await _request(
      'PATCH',
      '/api/v1/maintenance/$recordId/status',
      body: {
        'maintenanceStatus': maintenanceStatus.apiValue,
        'completedDate': completedDate == null
            ? null
            : _dateOnly(completedDate),
        'cost': _maintenanceCost(cost),
      },
    );
    return MaintenanceRecord.fromJson(data as Map<String, dynamic>);
  }

  Map<String, dynamic> _maintenanceBody({
    required MaintenanceType maintenanceType,
    required DateTime serviceDate,
    required String workshop,
    required String notes,
    MaintenanceStatus? maintenanceStatus,
    String? cost,
    int? odometerKm,
    DateTime? nextServiceDate,
  }) => {
    'maintenanceType': maintenanceType.apiValue,
    'serviceDate': _dateOnly(serviceDate),
    'workshop': workshop.trim(),
    'notes': notes.trim(),
    if (maintenanceStatus != null)
      'maintenanceStatus': maintenanceStatus.apiValue,
    'cost': _maintenanceCost(cost),
    'odometerKm': odometerKm,
    'nextServiceDate': nextServiceDate == null
        ? null
        : _dateOnly(nextServiceDate),
  };

  num? _maintenanceCost(String? cost) {
    final value = cost?.trim();
    return value == null || value.isEmpty ? null : num.parse(value);
  }

  Future<List<VehicleDocument>> listVehicleDocuments(String vehicleId) async {
    final data = await _request('GET', '/api/v1/vehicles/$vehicleId/documents');
    return (data as List)
        .map((item) => VehicleDocument.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<VehicleDocument> getVehicleDocument(String documentId) async {
    final data = await _request('GET', '/api/v1/documents/$documentId');
    return VehicleDocument.fromJson(data as Map<String, dynamic>);
  }

  Future<VehicleDocument> uploadVehicleDocument({
    required String vehicleId,
    required VehicleDocumentType documentType,
    required Uint8List bytes,
    required String filename,
    required DateTime issueDate,
    DateTime? expiryDate,
    String? documentNumber,
    String? documentName,
  }) async {
    final base = apiBaseUrl.replaceFirst(RegExp(r'/$'), '');
    http.MultipartRequest createRequest() {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$base/api/v1/vehicles/$vehicleId/documents'),
      );
      request.fields.addAll({
        'documentType': documentType.apiValue,
        'issueDate': _dateOnly(issueDate),
        if (expiryDate != null) 'expiryDate': _dateOnly(expiryDate),
        if (documentNumber != null && documentNumber.trim().isNotEmpty)
          'documentNumber': documentNumber.trim(),
        if (documentName != null && documentName.trim().isNotEmpty)
          'documentName': documentName.trim(),
      });
      request.files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: filename),
      );
      return request;
    }

    final response = await _multipartRequest(createRequest);
    return VehicleDocument.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<Uint8List> downloadVehicleDocument(String documentId) async {
    return _downloadVehicleDocument(documentId, retryAfterRefresh: true);
  }

  Future<Uint8List> _downloadVehicleDocument(
    String documentId, {
    required bool retryAfterRefresh,
  }) async {
    final base = apiBaseUrl.replaceFirst(RegExp(r'/$'), '');
    final request = http.Request(
      'GET',
      Uri.parse('$base/api/v1/documents/$documentId/download'),
    );
    if (token != null) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    try {
      final streamed = await _http.send(request);
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response.bodyBytes;
      }
      if (response.statusCode == 401 && token != null && retryAfterRefresh) {
        final session = await _refreshAccessToken();
        if (session != null) {
          return await _downloadVehicleDocument(
            documentId,
            retryAfterRefresh: false,
          );
        }
      }
      _throwResponseError(response);
    } catch (error) {
      if (error is ApiException) rethrow;
      throw ApiException(
        'Cannot reach the server. Check your connection and API URL.',
        0,
      );
    }
  }

  Future<VehicleDocument> updateVehicleDocument({
    required String documentId,
    required VehicleDocumentType documentType,
    required String documentName,
    required DateTime issueDate,
    DateTime? expiryDate,
    String? documentNumber,
  }) async {
    final data = await _request(
      'PUT',
      '/api/v1/documents/$documentId',
      body: {
        'documentType': documentType.apiValue,
        'documentName': documentName,
        'documentNumber': documentNumber,
        'issueDate': _dateOnly(issueDate),
        'expiryDate': expiryDate == null ? null : _dateOnly(expiryDate),
      },
    );
    return VehicleDocument.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteVehicleDocument(String documentId) async {
    await _request('DELETE', '/api/v1/documents/$documentId');
  }

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<void> signOut() async {
    await _request(
      'POST',
      '/api/v1/auth/logout',
      authenticated: false,
      refreshOnUnauthorized: false,
    );
    token = null;
  }

  void close() {
    _http.close();
  }
}
