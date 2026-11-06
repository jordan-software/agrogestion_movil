// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $RegistrosPendientesTable extends RegistrosPendientes
    with TableInfo<$RegistrosPendientesTable, RegistroPendienteFila> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RegistrosPendientesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _uuidMeta = const VerificationMeta('uuid');
  @override
  late final GeneratedColumn<String> uuid = GeneratedColumn<String>(
    'uuid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tareaIdMeta = const VerificationMeta(
    'tareaId',
  );
  @override
  late final GeneratedColumn<int> tareaId = GeneratedColumn<int>(
    'tarea_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _plantaIdMeta = const VerificationMeta(
    'plantaId',
  );
  @override
  late final GeneratedColumn<int> plantaId = GeneratedColumn<int>(
    'planta_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fechaRealizacionMeta = const VerificationMeta(
    'fechaRealizacion',
  );
  @override
  late final GeneratedColumn<DateTime> fechaRealizacion =
      GeneratedColumn<DateTime>(
        'fecha_realizacion',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _valoresMeta = const VerificationMeta(
    'valores',
  );
  @override
  late final GeneratedColumn<String> valores = GeneratedColumn<String>(
    'valores',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _insumosMeta = const VerificationMeta(
    'insumos',
  );
  @override
  late final GeneratedColumn<String> insumos = GeneratedColumn<String>(
    'insumos',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _estadoMeta = const VerificationMeta('estado');
  @override
  late final GeneratedColumn<String> estado = GeneratedColumn<String>(
    'estado',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('PENDIENTE'),
  );
  static const VerificationMeta _intentosMeta = const VerificationMeta(
    'intentos',
  );
  @override
  late final GeneratedColumn<int> intentos = GeneratedColumn<int>(
    'intentos',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _ultimoErrorMeta = const VerificationMeta(
    'ultimoError',
  );
  @override
  late final GeneratedColumn<String> ultimoError = GeneratedColumn<String>(
    'ultimo_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _creadoEnMeta = const VerificationMeta(
    'creadoEn',
  );
  @override
  late final GeneratedColumn<DateTime> creadoEn = GeneratedColumn<DateTime>(
    'creado_en',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    uuid,
    tareaId,
    plantaId,
    fechaRealizacion,
    valores,
    insumos,
    estado,
    intentos,
    ultimoError,
    creadoEn,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'registros_pendientes';
  @override
  VerificationContext validateIntegrity(
    Insertable<RegistroPendienteFila> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('uuid')) {
      context.handle(
        _uuidMeta,
        uuid.isAcceptableOrUnknown(data['uuid']!, _uuidMeta),
      );
    } else if (isInserting) {
      context.missing(_uuidMeta);
    }
    if (data.containsKey('tarea_id')) {
      context.handle(
        _tareaIdMeta,
        tareaId.isAcceptableOrUnknown(data['tarea_id']!, _tareaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_tareaIdMeta);
    }
    if (data.containsKey('planta_id')) {
      context.handle(
        _plantaIdMeta,
        plantaId.isAcceptableOrUnknown(data['planta_id']!, _plantaIdMeta),
      );
    }
    if (data.containsKey('fecha_realizacion')) {
      context.handle(
        _fechaRealizacionMeta,
        fechaRealizacion.isAcceptableOrUnknown(
          data['fecha_realizacion']!,
          _fechaRealizacionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_fechaRealizacionMeta);
    }
    if (data.containsKey('valores')) {
      context.handle(
        _valoresMeta,
        valores.isAcceptableOrUnknown(data['valores']!, _valoresMeta),
      );
    } else if (isInserting) {
      context.missing(_valoresMeta);
    }
    if (data.containsKey('insumos')) {
      context.handle(
        _insumosMeta,
        insumos.isAcceptableOrUnknown(data['insumos']!, _insumosMeta),
      );
    }
    if (data.containsKey('estado')) {
      context.handle(
        _estadoMeta,
        estado.isAcceptableOrUnknown(data['estado']!, _estadoMeta),
      );
    }
    if (data.containsKey('intentos')) {
      context.handle(
        _intentosMeta,
        intentos.isAcceptableOrUnknown(data['intentos']!, _intentosMeta),
      );
    }
    if (data.containsKey('ultimo_error')) {
      context.handle(
        _ultimoErrorMeta,
        ultimoError.isAcceptableOrUnknown(
          data['ultimo_error']!,
          _ultimoErrorMeta,
        ),
      );
    }
    if (data.containsKey('creado_en')) {
      context.handle(
        _creadoEnMeta,
        creadoEn.isAcceptableOrUnknown(data['creado_en']!, _creadoEnMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {uuid};
  @override
  RegistroPendienteFila map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RegistroPendienteFila(
      uuid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}uuid'],
      )!,
      tareaId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tarea_id'],
      )!,
      plantaId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}planta_id'],
      ),
      fechaRealizacion: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}fecha_realizacion'],
      )!,
      valores: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}valores'],
      )!,
      insumos: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}insumos'],
      ),
      estado: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}estado'],
      )!,
      intentos: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}intentos'],
      )!,
      ultimoError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ultimo_error'],
      ),
      creadoEn: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}creado_en'],
      )!,
    );
  }

  @override
  $RegistrosPendientesTable createAlias(String alias) {
    return $RegistrosPendientesTable(attachedDatabase, alias);
  }
}

class RegistroPendienteFila extends DataClass
    implements Insertable<RegistroPendienteFila> {
  final String uuid;
  final int tareaId;
  final int? plantaId;
  final DateTime fechaRealizacion;

  /// Valores por columna en JSON: {"entero_1": 12, "texto_1": "FLOR_ABIERTA"}
  final String valores;

  /// Insumos usados (acumulado de la tarea) en JSON: [{"insumo_id":1,"cantidad_usada":4.5}]
  final String? insumos;

  /// PENDIENTE = esperando conexión · ERROR = el servidor lo rechazó
  final String estado;
  final int intentos;
  final String? ultimoError;
  final DateTime creadoEn;
  const RegistroPendienteFila({
    required this.uuid,
    required this.tareaId,
    this.plantaId,
    required this.fechaRealizacion,
    required this.valores,
    this.insumos,
    required this.estado,
    required this.intentos,
    this.ultimoError,
    required this.creadoEn,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['uuid'] = Variable<String>(uuid);
    map['tarea_id'] = Variable<int>(tareaId);
    if (!nullToAbsent || plantaId != null) {
      map['planta_id'] = Variable<int>(plantaId);
    }
    map['fecha_realizacion'] = Variable<DateTime>(fechaRealizacion);
    map['valores'] = Variable<String>(valores);
    if (!nullToAbsent || insumos != null) {
      map['insumos'] = Variable<String>(insumos);
    }
    map['estado'] = Variable<String>(estado);
    map['intentos'] = Variable<int>(intentos);
    if (!nullToAbsent || ultimoError != null) {
      map['ultimo_error'] = Variable<String>(ultimoError);
    }
    map['creado_en'] = Variable<DateTime>(creadoEn);
    return map;
  }

  RegistrosPendientesCompanion toCompanion(bool nullToAbsent) {
    return RegistrosPendientesCompanion(
      uuid: Value(uuid),
      tareaId: Value(tareaId),
      plantaId: plantaId == null && nullToAbsent
          ? const Value.absent()
          : Value(plantaId),
      fechaRealizacion: Value(fechaRealizacion),
      valores: Value(valores),
      insumos: insumos == null && nullToAbsent
          ? const Value.absent()
          : Value(insumos),
      estado: Value(estado),
      intentos: Value(intentos),
      ultimoError: ultimoError == null && nullToAbsent
          ? const Value.absent()
          : Value(ultimoError),
      creadoEn: Value(creadoEn),
    );
  }

  factory RegistroPendienteFila.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RegistroPendienteFila(
      uuid: serializer.fromJson<String>(json['uuid']),
      tareaId: serializer.fromJson<int>(json['tareaId']),
      plantaId: serializer.fromJson<int?>(json['plantaId']),
      fechaRealizacion: serializer.fromJson<DateTime>(json['fechaRealizacion']),
      valores: serializer.fromJson<String>(json['valores']),
      insumos: serializer.fromJson<String?>(json['insumos']),
      estado: serializer.fromJson<String>(json['estado']),
      intentos: serializer.fromJson<int>(json['intentos']),
      ultimoError: serializer.fromJson<String?>(json['ultimoError']),
      creadoEn: serializer.fromJson<DateTime>(json['creadoEn']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'uuid': serializer.toJson<String>(uuid),
      'tareaId': serializer.toJson<int>(tareaId),
      'plantaId': serializer.toJson<int?>(plantaId),
      'fechaRealizacion': serializer.toJson<DateTime>(fechaRealizacion),
      'valores': serializer.toJson<String>(valores),
      'insumos': serializer.toJson<String?>(insumos),
      'estado': serializer.toJson<String>(estado),
      'intentos': serializer.toJson<int>(intentos),
      'ultimoError': serializer.toJson<String?>(ultimoError),
      'creadoEn': serializer.toJson<DateTime>(creadoEn),
    };
  }

  RegistroPendienteFila copyWith({
    String? uuid,
    int? tareaId,
    Value<int?> plantaId = const Value.absent(),
    DateTime? fechaRealizacion,
    String? valores,
    Value<String?> insumos = const Value.absent(),
    String? estado,
    int? intentos,
    Value<String?> ultimoError = const Value.absent(),
    DateTime? creadoEn,
  }) => RegistroPendienteFila(
    uuid: uuid ?? this.uuid,
    tareaId: tareaId ?? this.tareaId,
    plantaId: plantaId.present ? plantaId.value : this.plantaId,
    fechaRealizacion: fechaRealizacion ?? this.fechaRealizacion,
    valores: valores ?? this.valores,
    insumos: insumos.present ? insumos.value : this.insumos,
    estado: estado ?? this.estado,
    intentos: intentos ?? this.intentos,
    ultimoError: ultimoError.present ? ultimoError.value : this.ultimoError,
    creadoEn: creadoEn ?? this.creadoEn,
  );
  RegistroPendienteFila copyWithCompanion(RegistrosPendientesCompanion data) {
    return RegistroPendienteFila(
      uuid: data.uuid.present ? data.uuid.value : this.uuid,
      tareaId: data.tareaId.present ? data.tareaId.value : this.tareaId,
      plantaId: data.plantaId.present ? data.plantaId.value : this.plantaId,
      fechaRealizacion: data.fechaRealizacion.present
          ? data.fechaRealizacion.value
          : this.fechaRealizacion,
      valores: data.valores.present ? data.valores.value : this.valores,
      insumos: data.insumos.present ? data.insumos.value : this.insumos,
      estado: data.estado.present ? data.estado.value : this.estado,
      intentos: data.intentos.present ? data.intentos.value : this.intentos,
      ultimoError: data.ultimoError.present
          ? data.ultimoError.value
          : this.ultimoError,
      creadoEn: data.creadoEn.present ? data.creadoEn.value : this.creadoEn,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RegistroPendienteFila(')
          ..write('uuid: $uuid, ')
          ..write('tareaId: $tareaId, ')
          ..write('plantaId: $plantaId, ')
          ..write('fechaRealizacion: $fechaRealizacion, ')
          ..write('valores: $valores, ')
          ..write('insumos: $insumos, ')
          ..write('estado: $estado, ')
          ..write('intentos: $intentos, ')
          ..write('ultimoError: $ultimoError, ')
          ..write('creadoEn: $creadoEn')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    uuid,
    tareaId,
    plantaId,
    fechaRealizacion,
    valores,
    insumos,
    estado,
    intentos,
    ultimoError,
    creadoEn,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RegistroPendienteFila &&
          other.uuid == this.uuid &&
          other.tareaId == this.tareaId &&
          other.plantaId == this.plantaId &&
          other.fechaRealizacion == this.fechaRealizacion &&
          other.valores == this.valores &&
          other.insumos == this.insumos &&
          other.estado == this.estado &&
          other.intentos == this.intentos &&
          other.ultimoError == this.ultimoError &&
          other.creadoEn == this.creadoEn);
}

class RegistrosPendientesCompanion
    extends UpdateCompanion<RegistroPendienteFila> {
  final Value<String> uuid;
  final Value<int> tareaId;
  final Value<int?> plantaId;
  final Value<DateTime> fechaRealizacion;
  final Value<String> valores;
  final Value<String?> insumos;
  final Value<String> estado;
  final Value<int> intentos;
  final Value<String?> ultimoError;
  final Value<DateTime> creadoEn;
  final Value<int> rowid;
  const RegistrosPendientesCompanion({
    this.uuid = const Value.absent(),
    this.tareaId = const Value.absent(),
    this.plantaId = const Value.absent(),
    this.fechaRealizacion = const Value.absent(),
    this.valores = const Value.absent(),
    this.insumos = const Value.absent(),
    this.estado = const Value.absent(),
    this.intentos = const Value.absent(),
    this.ultimoError = const Value.absent(),
    this.creadoEn = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RegistrosPendientesCompanion.insert({
    required String uuid,
    required int tareaId,
    this.plantaId = const Value.absent(),
    required DateTime fechaRealizacion,
    required String valores,
    this.insumos = const Value.absent(),
    this.estado = const Value.absent(),
    this.intentos = const Value.absent(),
    this.ultimoError = const Value.absent(),
    this.creadoEn = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : uuid = Value(uuid),
       tareaId = Value(tareaId),
       fechaRealizacion = Value(fechaRealizacion),
       valores = Value(valores);
  static Insertable<RegistroPendienteFila> custom({
    Expression<String>? uuid,
    Expression<int>? tareaId,
    Expression<int>? plantaId,
    Expression<DateTime>? fechaRealizacion,
    Expression<String>? valores,
    Expression<String>? insumos,
    Expression<String>? estado,
    Expression<int>? intentos,
    Expression<String>? ultimoError,
    Expression<DateTime>? creadoEn,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (uuid != null) 'uuid': uuid,
      if (tareaId != null) 'tarea_id': tareaId,
      if (plantaId != null) 'planta_id': plantaId,
      if (fechaRealizacion != null) 'fecha_realizacion': fechaRealizacion,
      if (valores != null) 'valores': valores,
      if (insumos != null) 'insumos': insumos,
      if (estado != null) 'estado': estado,
      if (intentos != null) 'intentos': intentos,
      if (ultimoError != null) 'ultimo_error': ultimoError,
      if (creadoEn != null) 'creado_en': creadoEn,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RegistrosPendientesCompanion copyWith({
    Value<String>? uuid,
    Value<int>? tareaId,
    Value<int?>? plantaId,
    Value<DateTime>? fechaRealizacion,
    Value<String>? valores,
    Value<String?>? insumos,
    Value<String>? estado,
    Value<int>? intentos,
    Value<String?>? ultimoError,
    Value<DateTime>? creadoEn,
    Value<int>? rowid,
  }) {
    return RegistrosPendientesCompanion(
      uuid: uuid ?? this.uuid,
      tareaId: tareaId ?? this.tareaId,
      plantaId: plantaId ?? this.plantaId,
      fechaRealizacion: fechaRealizacion ?? this.fechaRealizacion,
      valores: valores ?? this.valores,
      insumos: insumos ?? this.insumos,
      estado: estado ?? this.estado,
      intentos: intentos ?? this.intentos,
      ultimoError: ultimoError ?? this.ultimoError,
      creadoEn: creadoEn ?? this.creadoEn,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (uuid.present) {
      map['uuid'] = Variable<String>(uuid.value);
    }
    if (tareaId.present) {
      map['tarea_id'] = Variable<int>(tareaId.value);
    }
    if (plantaId.present) {
      map['planta_id'] = Variable<int>(plantaId.value);
    }
    if (fechaRealizacion.present) {
      map['fecha_realizacion'] = Variable<DateTime>(fechaRealizacion.value);
    }
    if (valores.present) {
      map['valores'] = Variable<String>(valores.value);
    }
    if (insumos.present) {
      map['insumos'] = Variable<String>(insumos.value);
    }
    if (estado.present) {
      map['estado'] = Variable<String>(estado.value);
    }
    if (intentos.present) {
      map['intentos'] = Variable<int>(intentos.value);
    }
    if (ultimoError.present) {
      map['ultimo_error'] = Variable<String>(ultimoError.value);
    }
    if (creadoEn.present) {
      map['creado_en'] = Variable<DateTime>(creadoEn.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RegistrosPendientesCompanion(')
          ..write('uuid: $uuid, ')
          ..write('tareaId: $tareaId, ')
          ..write('plantaId: $plantaId, ')
          ..write('fechaRealizacion: $fechaRealizacion, ')
          ..write('valores: $valores, ')
          ..write('insumos: $insumos, ')
          ..write('estado: $estado, ')
          ..write('intentos: $intentos, ')
          ..write('ultimoError: $ultimoError, ')
          ..write('creadoEn: $creadoEn, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CacheDatosTable extends CacheDatos
    with TableInfo<$CacheDatosTable, CacheFila> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CacheDatosTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _claveMeta = const VerificationMeta('clave');
  @override
  late final GeneratedColumn<String> clave = GeneratedColumn<String>(
    'clave',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _datosMeta = const VerificationMeta('datos');
  @override
  late final GeneratedColumn<String> datos = GeneratedColumn<String>(
    'datos',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _actualizadoEnMeta = const VerificationMeta(
    'actualizadoEn',
  );
  @override
  late final GeneratedColumn<DateTime> actualizadoEn =
      GeneratedColumn<DateTime>(
        'actualizado_en',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  @override
  List<GeneratedColumn> get $columns => [clave, datos, actualizadoEn];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cache_datos';
  @override
  VerificationContext validateIntegrity(
    Insertable<CacheFila> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('clave')) {
      context.handle(
        _claveMeta,
        clave.isAcceptableOrUnknown(data['clave']!, _claveMeta),
      );
    } else if (isInserting) {
      context.missing(_claveMeta);
    }
    if (data.containsKey('datos')) {
      context.handle(
        _datosMeta,
        datos.isAcceptableOrUnknown(data['datos']!, _datosMeta),
      );
    } else if (isInserting) {
      context.missing(_datosMeta);
    }
    if (data.containsKey('actualizado_en')) {
      context.handle(
        _actualizadoEnMeta,
        actualizadoEn.isAcceptableOrUnknown(
          data['actualizado_en']!,
          _actualizadoEnMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_actualizadoEnMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {clave};
  @override
  CacheFila map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CacheFila(
      clave: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}clave'],
      )!,
      datos: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}datos'],
      )!,
      actualizadoEn: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}actualizado_en'],
      )!,
    );
  }

  @override
  $CacheDatosTable createAlias(String alias) {
    return $CacheDatosTable(attachedDatabase, alias);
  }
}

class CacheFila extends DataClass implements Insertable<CacheFila> {
  final String clave;
  final String datos;
  final DateTime actualizadoEn;
  const CacheFila({
    required this.clave,
    required this.datos,
    required this.actualizadoEn,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['clave'] = Variable<String>(clave);
    map['datos'] = Variable<String>(datos);
    map['actualizado_en'] = Variable<DateTime>(actualizadoEn);
    return map;
  }

  CacheDatosCompanion toCompanion(bool nullToAbsent) {
    return CacheDatosCompanion(
      clave: Value(clave),
      datos: Value(datos),
      actualizadoEn: Value(actualizadoEn),
    );
  }

  factory CacheFila.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CacheFila(
      clave: serializer.fromJson<String>(json['clave']),
      datos: serializer.fromJson<String>(json['datos']),
      actualizadoEn: serializer.fromJson<DateTime>(json['actualizadoEn']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'clave': serializer.toJson<String>(clave),
      'datos': serializer.toJson<String>(datos),
      'actualizadoEn': serializer.toJson<DateTime>(actualizadoEn),
    };
  }

  CacheFila copyWith({String? clave, String? datos, DateTime? actualizadoEn}) =>
      CacheFila(
        clave: clave ?? this.clave,
        datos: datos ?? this.datos,
        actualizadoEn: actualizadoEn ?? this.actualizadoEn,
      );
  CacheFila copyWithCompanion(CacheDatosCompanion data) {
    return CacheFila(
      clave: data.clave.present ? data.clave.value : this.clave,
      datos: data.datos.present ? data.datos.value : this.datos,
      actualizadoEn: data.actualizadoEn.present
          ? data.actualizadoEn.value
          : this.actualizadoEn,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CacheFila(')
          ..write('clave: $clave, ')
          ..write('datos: $datos, ')
          ..write('actualizadoEn: $actualizadoEn')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(clave, datos, actualizadoEn);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CacheFila &&
          other.clave == this.clave &&
          other.datos == this.datos &&
          other.actualizadoEn == this.actualizadoEn);
}

class CacheDatosCompanion extends UpdateCompanion<CacheFila> {
  final Value<String> clave;
  final Value<String> datos;
  final Value<DateTime> actualizadoEn;
  final Value<int> rowid;
  const CacheDatosCompanion({
    this.clave = const Value.absent(),
    this.datos = const Value.absent(),
    this.actualizadoEn = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CacheDatosCompanion.insert({
    required String clave,
    required String datos,
    required DateTime actualizadoEn,
    this.rowid = const Value.absent(),
  }) : clave = Value(clave),
       datos = Value(datos),
       actualizadoEn = Value(actualizadoEn);
  static Insertable<CacheFila> custom({
    Expression<String>? clave,
    Expression<String>? datos,
    Expression<DateTime>? actualizadoEn,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (clave != null) 'clave': clave,
      if (datos != null) 'datos': datos,
      if (actualizadoEn != null) 'actualizado_en': actualizadoEn,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CacheDatosCompanion copyWith({
    Value<String>? clave,
    Value<String>? datos,
    Value<DateTime>? actualizadoEn,
    Value<int>? rowid,
  }) {
    return CacheDatosCompanion(
      clave: clave ?? this.clave,
      datos: datos ?? this.datos,
      actualizadoEn: actualizadoEn ?? this.actualizadoEn,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (clave.present) {
      map['clave'] = Variable<String>(clave.value);
    }
    if (datos.present) {
      map['datos'] = Variable<String>(datos.value);
    }
    if (actualizadoEn.present) {
      map['actualizado_en'] = Variable<DateTime>(actualizadoEn.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CacheDatosCompanion(')
          ..write('clave: $clave, ')
          ..write('datos: $datos, ')
          ..write('actualizadoEn: $actualizadoEn, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $RegistrosPendientesTable registrosPendientes =
      $RegistrosPendientesTable(this);
  late final $CacheDatosTable cacheDatos = $CacheDatosTable(this);
  late final RegistrosPendientesDao registrosPendientesDao =
      RegistrosPendientesDao(this as AppDatabase);
  late final CacheDao cacheDao = CacheDao(this as AppDatabase);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    registrosPendientes,
    cacheDatos,
  ];
}

typedef $$RegistrosPendientesTableCreateCompanionBuilder =
    RegistrosPendientesCompanion Function({
      required String uuid,
      required int tareaId,
      Value<int?> plantaId,
      required DateTime fechaRealizacion,
      required String valores,
      Value<String?> insumos,
      Value<String> estado,
      Value<int> intentos,
      Value<String?> ultimoError,
      Value<DateTime> creadoEn,
      Value<int> rowid,
    });
typedef $$RegistrosPendientesTableUpdateCompanionBuilder =
    RegistrosPendientesCompanion Function({
      Value<String> uuid,
      Value<int> tareaId,
      Value<int?> plantaId,
      Value<DateTime> fechaRealizacion,
      Value<String> valores,
      Value<String?> insumos,
      Value<String> estado,
      Value<int> intentos,
      Value<String?> ultimoError,
      Value<DateTime> creadoEn,
      Value<int> rowid,
    });

class $$RegistrosPendientesTableFilterComposer
    extends Composer<_$AppDatabase, $RegistrosPendientesTable> {
  $$RegistrosPendientesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tareaId => $composableBuilder(
    column: $table.tareaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get plantaId => $composableBuilder(
    column: $table.plantaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get fechaRealizacion => $composableBuilder(
    column: $table.fechaRealizacion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get valores => $composableBuilder(
    column: $table.valores,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get insumos => $composableBuilder(
    column: $table.insumos,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get estado => $composableBuilder(
    column: $table.estado,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get intentos => $composableBuilder(
    column: $table.intentos,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ultimoError => $composableBuilder(
    column: $table.ultimoError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get creadoEn => $composableBuilder(
    column: $table.creadoEn,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RegistrosPendientesTableOrderingComposer
    extends Composer<_$AppDatabase, $RegistrosPendientesTable> {
  $$RegistrosPendientesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tareaId => $composableBuilder(
    column: $table.tareaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get plantaId => $composableBuilder(
    column: $table.plantaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get fechaRealizacion => $composableBuilder(
    column: $table.fechaRealizacion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get valores => $composableBuilder(
    column: $table.valores,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get insumos => $composableBuilder(
    column: $table.insumos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get estado => $composableBuilder(
    column: $table.estado,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get intentos => $composableBuilder(
    column: $table.intentos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ultimoError => $composableBuilder(
    column: $table.ultimoError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get creadoEn => $composableBuilder(
    column: $table.creadoEn,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RegistrosPendientesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RegistrosPendientesTable> {
  $$RegistrosPendientesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get uuid =>
      $composableBuilder(column: $table.uuid, builder: (column) => column);

  GeneratedColumn<int> get tareaId =>
      $composableBuilder(column: $table.tareaId, builder: (column) => column);

  GeneratedColumn<int> get plantaId =>
      $composableBuilder(column: $table.plantaId, builder: (column) => column);

  GeneratedColumn<DateTime> get fechaRealizacion => $composableBuilder(
    column: $table.fechaRealizacion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get valores =>
      $composableBuilder(column: $table.valores, builder: (column) => column);

  GeneratedColumn<String> get insumos =>
      $composableBuilder(column: $table.insumos, builder: (column) => column);

  GeneratedColumn<String> get estado =>
      $composableBuilder(column: $table.estado, builder: (column) => column);

  GeneratedColumn<int> get intentos =>
      $composableBuilder(column: $table.intentos, builder: (column) => column);

  GeneratedColumn<String> get ultimoError => $composableBuilder(
    column: $table.ultimoError,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get creadoEn =>
      $composableBuilder(column: $table.creadoEn, builder: (column) => column);
}

class $$RegistrosPendientesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RegistrosPendientesTable,
          RegistroPendienteFila,
          $$RegistrosPendientesTableFilterComposer,
          $$RegistrosPendientesTableOrderingComposer,
          $$RegistrosPendientesTableAnnotationComposer,
          $$RegistrosPendientesTableCreateCompanionBuilder,
          $$RegistrosPendientesTableUpdateCompanionBuilder,
          (
            RegistroPendienteFila,
            BaseReferences<
              _$AppDatabase,
              $RegistrosPendientesTable,
              RegistroPendienteFila
            >,
          ),
          RegistroPendienteFila,
          PrefetchHooks Function()
        > {
  $$RegistrosPendientesTableTableManager(
    _$AppDatabase db,
    $RegistrosPendientesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RegistrosPendientesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RegistrosPendientesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$RegistrosPendientesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> uuid = const Value.absent(),
                Value<int> tareaId = const Value.absent(),
                Value<int?> plantaId = const Value.absent(),
                Value<DateTime> fechaRealizacion = const Value.absent(),
                Value<String> valores = const Value.absent(),
                Value<String?> insumos = const Value.absent(),
                Value<String> estado = const Value.absent(),
                Value<int> intentos = const Value.absent(),
                Value<String?> ultimoError = const Value.absent(),
                Value<DateTime> creadoEn = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RegistrosPendientesCompanion(
                uuid: uuid,
                tareaId: tareaId,
                plantaId: plantaId,
                fechaRealizacion: fechaRealizacion,
                valores: valores,
                insumos: insumos,
                estado: estado,
                intentos: intentos,
                ultimoError: ultimoError,
                creadoEn: creadoEn,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String uuid,
                required int tareaId,
                Value<int?> plantaId = const Value.absent(),
                required DateTime fechaRealizacion,
                required String valores,
                Value<String?> insumos = const Value.absent(),
                Value<String> estado = const Value.absent(),
                Value<int> intentos = const Value.absent(),
                Value<String?> ultimoError = const Value.absent(),
                Value<DateTime> creadoEn = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RegistrosPendientesCompanion.insert(
                uuid: uuid,
                tareaId: tareaId,
                plantaId: plantaId,
                fechaRealizacion: fechaRealizacion,
                valores: valores,
                insumos: insumos,
                estado: estado,
                intentos: intentos,
                ultimoError: ultimoError,
                creadoEn: creadoEn,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RegistrosPendientesTable, RegistroPendienteFila>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $RegistrosPendientesTable,
                    RegistroPendienteFila
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RegistrosPendientesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RegistrosPendientesTable,
      RegistroPendienteFila,
      $$RegistrosPendientesTableFilterComposer,
      $$RegistrosPendientesTableOrderingComposer,
      $$RegistrosPendientesTableAnnotationComposer,
      $$RegistrosPendientesTableCreateCompanionBuilder,
      $$RegistrosPendientesTableUpdateCompanionBuilder,
      (
        RegistroPendienteFila,
        BaseReferences<
          _$AppDatabase,
          $RegistrosPendientesTable,
          RegistroPendienteFila
        >,
      ),
      RegistroPendienteFila,
      PrefetchHooks Function()
    >;
typedef $$CacheDatosTableCreateCompanionBuilder = CacheDatosCompanion Function({
  required String clave,
  required String datos,
  required DateTime actualizadoEn,
  Value<int> rowid,
});
typedef $$CacheDatosTableUpdateCompanionBuilder = CacheDatosCompanion Function({
  Value<String> clave,
  Value<String> datos,
  Value<DateTime> actualizadoEn,
  Value<int> rowid,
});

class $$CacheDatosTableFilterComposer
    extends Composer<_$AppDatabase, $CacheDatosTable> {
  $$CacheDatosTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get clave => $composableBuilder(
    column: $table.clave,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get datos => $composableBuilder(
    column: $table.datos,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get actualizadoEn => $composableBuilder(
    column: $table.actualizadoEn,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CacheDatosTableOrderingComposer
    extends Composer<_$AppDatabase, $CacheDatosTable> {
  $$CacheDatosTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get clave => $composableBuilder(
    column: $table.clave,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get datos => $composableBuilder(
    column: $table.datos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get actualizadoEn => $composableBuilder(
    column: $table.actualizadoEn,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CacheDatosTableAnnotationComposer
    extends Composer<_$AppDatabase, $CacheDatosTable> {
  $$CacheDatosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get clave =>
      $composableBuilder(column: $table.clave, builder: (column) => column);

  GeneratedColumn<String> get datos =>
      $composableBuilder(column: $table.datos, builder: (column) => column);

  GeneratedColumn<DateTime> get actualizadoEn => $composableBuilder(
    column: $table.actualizadoEn,
    builder: (column) => column,
  );
}

class $$CacheDatosTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CacheDatosTable,
          CacheFila,
          $$CacheDatosTableFilterComposer,
          $$CacheDatosTableOrderingComposer,
          $$CacheDatosTableAnnotationComposer,
          $$CacheDatosTableCreateCompanionBuilder,
          $$CacheDatosTableUpdateCompanionBuilder,
          (
            CacheFila,
            BaseReferences<_$AppDatabase, $CacheDatosTable, CacheFila>,
          ),
          CacheFila,
          PrefetchHooks Function()
        > {
  $$CacheDatosTableTableManager(_$AppDatabase db, $CacheDatosTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CacheDatosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CacheDatosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CacheDatosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> clave = const Value.absent(),
                Value<String> datos = const Value.absent(),
                Value<DateTime> actualizadoEn = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CacheDatosCompanion(
                clave: clave,
                datos: datos,
                actualizadoEn: actualizadoEn,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String clave,
                required String datos,
                required DateTime actualizadoEn,
                Value<int> rowid = const Value.absent(),
              }) => CacheDatosCompanion.insert(
                clave: clave,
                datos: datos,
                actualizadoEn: actualizadoEn,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CacheDatosTable, CacheFila>(table),
                  BaseReferences<_$AppDatabase, $CacheDatosTable, CacheFila>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CacheDatosTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CacheDatosTable,
      CacheFila,
      $$CacheDatosTableFilterComposer,
      $$CacheDatosTableOrderingComposer,
      $$CacheDatosTableAnnotationComposer,
      $$CacheDatosTableCreateCompanionBuilder,
      $$CacheDatosTableUpdateCompanionBuilder,
      (CacheFila, BaseReferences<_$AppDatabase, $CacheDatosTable, CacheFila>),
      CacheFila,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$RegistrosPendientesTableTableManager get registrosPendientes =>
      $$RegistrosPendientesTableTableManager(_db, _db.registrosPendientes);
  $$CacheDatosTableTableManager get cacheDatos =>
      $$CacheDatosTableTableManager(_db, _db.cacheDatos);
}
