// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $NodesTable extends Nodes with TableInfo<$NodesTable, NodeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NodesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _parentIdMeta =
      const VerificationMeta('parentId');
  @override
  late final GeneratedColumn<String> parentId = GeneratedColumn<String>(
      'parent_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<int> kind = GeneratedColumn<int>(
      'kind', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _createdPhysicalMeta =
      const VerificationMeta('createdPhysical');
  @override
  late final GeneratedColumn<int> createdPhysical = GeneratedColumn<int>(
      'created_physical', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _createdCounterMeta =
      const VerificationMeta('createdCounter');
  @override
  late final GeneratedColumn<int> createdCounter = GeneratedColumn<int>(
      'created_counter', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _createdDeviceMeta =
      const VerificationMeta('createdDevice');
  @override
  late final GeneratedColumn<String> createdDevice = GeneratedColumn<String>(
      'created_device', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _updatedPhysicalMeta =
      const VerificationMeta('updatedPhysical');
  @override
  late final GeneratedColumn<int> updatedPhysical = GeneratedColumn<int>(
      'updated_physical', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _updatedCounterMeta =
      const VerificationMeta('updatedCounter');
  @override
  late final GeneratedColumn<int> updatedCounter = GeneratedColumn<int>(
      'updated_counter', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _updatedDeviceMeta =
      const VerificationMeta('updatedDevice');
  @override
  late final GeneratedColumn<String> updatedDevice = GeneratedColumn<String>(
      'updated_device', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _deletedPhysicalMeta =
      const VerificationMeta('deletedPhysical');
  @override
  late final GeneratedColumn<int> deletedPhysical = GeneratedColumn<int>(
      'deleted_physical', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _deletedCounterMeta =
      const VerificationMeta('deletedCounter');
  @override
  late final GeneratedColumn<int> deletedCounter = GeneratedColumn<int>(
      'deleted_counter', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _deletedDeviceMeta =
      const VerificationMeta('deletedDevice');
  @override
  late final GeneratedColumn<String> deletedDevice = GeneratedColumn<String>(
      'deleted_device', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _extMeta = const VerificationMeta('ext');
  @override
  late final GeneratedColumn<String> ext = GeneratedColumn<String>(
      'ext', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _categoryMeta =
      const VerificationMeta('category');
  @override
  late final GeneratedColumn<int> category = GeneratedColumn<int>(
      'category', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        parentId,
        name,
        kind,
        createdPhysical,
        createdCounter,
        createdDevice,
        updatedPhysical,
        updatedCounter,
        updatedDevice,
        deletedPhysical,
        deletedCounter,
        deletedDevice,
        ext,
        category
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'nodes';
  @override
  VerificationContext validateIntegrity(Insertable<NodeRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('parent_id')) {
      context.handle(_parentIdMeta,
          parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
          _kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('created_physical')) {
      context.handle(
          _createdPhysicalMeta,
          createdPhysical.isAcceptableOrUnknown(
              data['created_physical']!, _createdPhysicalMeta));
    } else if (isInserting) {
      context.missing(_createdPhysicalMeta);
    }
    if (data.containsKey('created_counter')) {
      context.handle(
          _createdCounterMeta,
          createdCounter.isAcceptableOrUnknown(
              data['created_counter']!, _createdCounterMeta));
    } else if (isInserting) {
      context.missing(_createdCounterMeta);
    }
    if (data.containsKey('created_device')) {
      context.handle(
          _createdDeviceMeta,
          createdDevice.isAcceptableOrUnknown(
              data['created_device']!, _createdDeviceMeta));
    } else if (isInserting) {
      context.missing(_createdDeviceMeta);
    }
    if (data.containsKey('updated_physical')) {
      context.handle(
          _updatedPhysicalMeta,
          updatedPhysical.isAcceptableOrUnknown(
              data['updated_physical']!, _updatedPhysicalMeta));
    } else if (isInserting) {
      context.missing(_updatedPhysicalMeta);
    }
    if (data.containsKey('updated_counter')) {
      context.handle(
          _updatedCounterMeta,
          updatedCounter.isAcceptableOrUnknown(
              data['updated_counter']!, _updatedCounterMeta));
    } else if (isInserting) {
      context.missing(_updatedCounterMeta);
    }
    if (data.containsKey('updated_device')) {
      context.handle(
          _updatedDeviceMeta,
          updatedDevice.isAcceptableOrUnknown(
              data['updated_device']!, _updatedDeviceMeta));
    } else if (isInserting) {
      context.missing(_updatedDeviceMeta);
    }
    if (data.containsKey('deleted_physical')) {
      context.handle(
          _deletedPhysicalMeta,
          deletedPhysical.isAcceptableOrUnknown(
              data['deleted_physical']!, _deletedPhysicalMeta));
    }
    if (data.containsKey('deleted_counter')) {
      context.handle(
          _deletedCounterMeta,
          deletedCounter.isAcceptableOrUnknown(
              data['deleted_counter']!, _deletedCounterMeta));
    }
    if (data.containsKey('deleted_device')) {
      context.handle(
          _deletedDeviceMeta,
          deletedDevice.isAcceptableOrUnknown(
              data['deleted_device']!, _deletedDeviceMeta));
    }
    if (data.containsKey('ext')) {
      context.handle(
          _extMeta, ext.isAcceptableOrUnknown(data['ext']!, _extMeta));
    }
    if (data.containsKey('category')) {
      context.handle(_categoryMeta,
          category.isAcceptableOrUnknown(data['category']!, _categoryMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NodeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NodeRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      parentId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}parent_id']),
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      kind: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}kind'])!,
      createdPhysical: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}created_physical'])!,
      createdCounter: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}created_counter'])!,
      createdDevice: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}created_device'])!,
      updatedPhysical: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_physical'])!,
      updatedCounter: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_counter'])!,
      updatedDevice: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}updated_device'])!,
      deletedPhysical: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}deleted_physical']),
      deletedCounter: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}deleted_counter']),
      deletedDevice: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}deleted_device']),
      ext: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}ext'])!,
      category: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}category']),
    );
  }

  @override
  $NodesTable createAlias(String alias) {
    return $NodesTable(attachedDatabase, alias);
  }
}

class NodeRow extends DataClass implements Insertable<NodeRow> {
  final String id;
  final String? parentId;
  final String name;
  final int kind;
  final int createdPhysical;
  final int createdCounter;
  final String createdDevice;
  final int updatedPhysical;
  final int updatedCounter;
  final String updatedDevice;
  final int? deletedPhysical;
  final int? deletedCounter;
  final String? deletedDevice;

  /// Lowercase extension with leading dot for files, empty for folders.
  /// Maintained on every node write so category counts use an index instead
  /// of scanning every row and calling lower(name).
  final String ext;

  /// Category index kept for schema v7 compatibility with 0.33 vaults:
  /// `-1` for folders, or [FileCategory.index] for files.
  final int? category;
  const NodeRow(
      {required this.id,
      this.parentId,
      required this.name,
      required this.kind,
      required this.createdPhysical,
      required this.createdCounter,
      required this.createdDevice,
      required this.updatedPhysical,
      required this.updatedCounter,
      required this.updatedDevice,
      this.deletedPhysical,
      this.deletedCounter,
      this.deletedDevice,
      required this.ext,
      this.category});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<String>(parentId);
    }
    map['name'] = Variable<String>(name);
    map['kind'] = Variable<int>(kind);
    map['created_physical'] = Variable<int>(createdPhysical);
    map['created_counter'] = Variable<int>(createdCounter);
    map['created_device'] = Variable<String>(createdDevice);
    map['updated_physical'] = Variable<int>(updatedPhysical);
    map['updated_counter'] = Variable<int>(updatedCounter);
    map['updated_device'] = Variable<String>(updatedDevice);
    if (!nullToAbsent || deletedPhysical != null) {
      map['deleted_physical'] = Variable<int>(deletedPhysical);
    }
    if (!nullToAbsent || deletedCounter != null) {
      map['deleted_counter'] = Variable<int>(deletedCounter);
    }
    if (!nullToAbsent || deletedDevice != null) {
      map['deleted_device'] = Variable<String>(deletedDevice);
    }
    map['ext'] = Variable<String>(ext);
    if (!nullToAbsent || category != null) {
      map['category'] = Variable<int>(category);
    }
    return map;
  }

  NodesCompanion toCompanion(bool nullToAbsent) {
    return NodesCompanion(
      id: Value(id),
      parentId: parentId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentId),
      name: Value(name),
      kind: Value(kind),
      createdPhysical: Value(createdPhysical),
      createdCounter: Value(createdCounter),
      createdDevice: Value(createdDevice),
      updatedPhysical: Value(updatedPhysical),
      updatedCounter: Value(updatedCounter),
      updatedDevice: Value(updatedDevice),
      deletedPhysical: deletedPhysical == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedPhysical),
      deletedCounter: deletedCounter == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedCounter),
      deletedDevice: deletedDevice == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedDevice),
      ext: Value(ext),
      category: category == null && nullToAbsent
          ? const Value.absent()
          : Value(category),
    );
  }

  factory NodeRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NodeRow(
      id: serializer.fromJson<String>(json['id']),
      parentId: serializer.fromJson<String?>(json['parentId']),
      name: serializer.fromJson<String>(json['name']),
      kind: serializer.fromJson<int>(json['kind']),
      createdPhysical: serializer.fromJson<int>(json['createdPhysical']),
      createdCounter: serializer.fromJson<int>(json['createdCounter']),
      createdDevice: serializer.fromJson<String>(json['createdDevice']),
      updatedPhysical: serializer.fromJson<int>(json['updatedPhysical']),
      updatedCounter: serializer.fromJson<int>(json['updatedCounter']),
      updatedDevice: serializer.fromJson<String>(json['updatedDevice']),
      deletedPhysical: serializer.fromJson<int?>(json['deletedPhysical']),
      deletedCounter: serializer.fromJson<int?>(json['deletedCounter']),
      deletedDevice: serializer.fromJson<String?>(json['deletedDevice']),
      ext: serializer.fromJson<String>(json['ext']),
      category: serializer.fromJson<int?>(json['category']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'parentId': serializer.toJson<String?>(parentId),
      'name': serializer.toJson<String>(name),
      'kind': serializer.toJson<int>(kind),
      'createdPhysical': serializer.toJson<int>(createdPhysical),
      'createdCounter': serializer.toJson<int>(createdCounter),
      'createdDevice': serializer.toJson<String>(createdDevice),
      'updatedPhysical': serializer.toJson<int>(updatedPhysical),
      'updatedCounter': serializer.toJson<int>(updatedCounter),
      'updatedDevice': serializer.toJson<String>(updatedDevice),
      'deletedPhysical': serializer.toJson<int?>(deletedPhysical),
      'deletedCounter': serializer.toJson<int?>(deletedCounter),
      'deletedDevice': serializer.toJson<String?>(deletedDevice),
      'ext': serializer.toJson<String>(ext),
      'category': serializer.toJson<int?>(category),
    };
  }

  NodeRow copyWith(
          {String? id,
          Value<String?> parentId = const Value.absent(),
          String? name,
          int? kind,
          int? createdPhysical,
          int? createdCounter,
          String? createdDevice,
          int? updatedPhysical,
          int? updatedCounter,
          String? updatedDevice,
          Value<int?> deletedPhysical = const Value.absent(),
          Value<int?> deletedCounter = const Value.absent(),
          Value<String?> deletedDevice = const Value.absent(),
          String? ext,
          Value<int?> category = const Value.absent()}) =>
      NodeRow(
        id: id ?? this.id,
        parentId: parentId.present ? parentId.value : this.parentId,
        name: name ?? this.name,
        kind: kind ?? this.kind,
        createdPhysical: createdPhysical ?? this.createdPhysical,
        createdCounter: createdCounter ?? this.createdCounter,
        createdDevice: createdDevice ?? this.createdDevice,
        updatedPhysical: updatedPhysical ?? this.updatedPhysical,
        updatedCounter: updatedCounter ?? this.updatedCounter,
        updatedDevice: updatedDevice ?? this.updatedDevice,
        deletedPhysical: deletedPhysical.present
            ? deletedPhysical.value
            : this.deletedPhysical,
        deletedCounter:
            deletedCounter.present ? deletedCounter.value : this.deletedCounter,
        deletedDevice:
            deletedDevice.present ? deletedDevice.value : this.deletedDevice,
        ext: ext ?? this.ext,
        category: category.present ? category.value : this.category,
      );
  NodeRow copyWithCompanion(NodesCompanion data) {
    return NodeRow(
      id: data.id.present ? data.id.value : this.id,
      parentId: data.parentId.present ? data.parentId.value : this.parentId,
      name: data.name.present ? data.name.value : this.name,
      kind: data.kind.present ? data.kind.value : this.kind,
      createdPhysical: data.createdPhysical.present
          ? data.createdPhysical.value
          : this.createdPhysical,
      createdCounter: data.createdCounter.present
          ? data.createdCounter.value
          : this.createdCounter,
      createdDevice: data.createdDevice.present
          ? data.createdDevice.value
          : this.createdDevice,
      updatedPhysical: data.updatedPhysical.present
          ? data.updatedPhysical.value
          : this.updatedPhysical,
      updatedCounter: data.updatedCounter.present
          ? data.updatedCounter.value
          : this.updatedCounter,
      updatedDevice: data.updatedDevice.present
          ? data.updatedDevice.value
          : this.updatedDevice,
      deletedPhysical: data.deletedPhysical.present
          ? data.deletedPhysical.value
          : this.deletedPhysical,
      deletedCounter: data.deletedCounter.present
          ? data.deletedCounter.value
          : this.deletedCounter,
      deletedDevice: data.deletedDevice.present
          ? data.deletedDevice.value
          : this.deletedDevice,
      ext: data.ext.present ? data.ext.value : this.ext,
      category: data.category.present ? data.category.value : this.category,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NodeRow(')
          ..write('id: $id, ')
          ..write('parentId: $parentId, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('createdPhysical: $createdPhysical, ')
          ..write('createdCounter: $createdCounter, ')
          ..write('createdDevice: $createdDevice, ')
          ..write('updatedPhysical: $updatedPhysical, ')
          ..write('updatedCounter: $updatedCounter, ')
          ..write('updatedDevice: $updatedDevice, ')
          ..write('deletedPhysical: $deletedPhysical, ')
          ..write('deletedCounter: $deletedCounter, ')
          ..write('deletedDevice: $deletedDevice, ')
          ..write('ext: $ext, ')
          ..write('category: $category')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      parentId,
      name,
      kind,
      createdPhysical,
      createdCounter,
      createdDevice,
      updatedPhysical,
      updatedCounter,
      updatedDevice,
      deletedPhysical,
      deletedCounter,
      deletedDevice,
      ext,
      category);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NodeRow &&
          other.id == this.id &&
          other.parentId == this.parentId &&
          other.name == this.name &&
          other.kind == this.kind &&
          other.createdPhysical == this.createdPhysical &&
          other.createdCounter == this.createdCounter &&
          other.createdDevice == this.createdDevice &&
          other.updatedPhysical == this.updatedPhysical &&
          other.updatedCounter == this.updatedCounter &&
          other.updatedDevice == this.updatedDevice &&
          other.deletedPhysical == this.deletedPhysical &&
          other.deletedCounter == this.deletedCounter &&
          other.deletedDevice == this.deletedDevice &&
          other.ext == this.ext &&
          other.category == this.category);
}

class NodesCompanion extends UpdateCompanion<NodeRow> {
  final Value<String> id;
  final Value<String?> parentId;
  final Value<String> name;
  final Value<int> kind;
  final Value<int> createdPhysical;
  final Value<int> createdCounter;
  final Value<String> createdDevice;
  final Value<int> updatedPhysical;
  final Value<int> updatedCounter;
  final Value<String> updatedDevice;
  final Value<int?> deletedPhysical;
  final Value<int?> deletedCounter;
  final Value<String?> deletedDevice;
  final Value<String> ext;
  final Value<int?> category;
  final Value<int> rowid;
  const NodesCompanion({
    this.id = const Value.absent(),
    this.parentId = const Value.absent(),
    this.name = const Value.absent(),
    this.kind = const Value.absent(),
    this.createdPhysical = const Value.absent(),
    this.createdCounter = const Value.absent(),
    this.createdDevice = const Value.absent(),
    this.updatedPhysical = const Value.absent(),
    this.updatedCounter = const Value.absent(),
    this.updatedDevice = const Value.absent(),
    this.deletedPhysical = const Value.absent(),
    this.deletedCounter = const Value.absent(),
    this.deletedDevice = const Value.absent(),
    this.ext = const Value.absent(),
    this.category = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NodesCompanion.insert({
    required String id,
    this.parentId = const Value.absent(),
    required String name,
    required int kind,
    required int createdPhysical,
    required int createdCounter,
    required String createdDevice,
    required int updatedPhysical,
    required int updatedCounter,
    required String updatedDevice,
    this.deletedPhysical = const Value.absent(),
    this.deletedCounter = const Value.absent(),
    this.deletedDevice = const Value.absent(),
    this.ext = const Value.absent(),
    this.category = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        name = Value(name),
        kind = Value(kind),
        createdPhysical = Value(createdPhysical),
        createdCounter = Value(createdCounter),
        createdDevice = Value(createdDevice),
        updatedPhysical = Value(updatedPhysical),
        updatedCounter = Value(updatedCounter),
        updatedDevice = Value(updatedDevice);
  static Insertable<NodeRow> custom({
    Expression<String>? id,
    Expression<String>? parentId,
    Expression<String>? name,
    Expression<int>? kind,
    Expression<int>? createdPhysical,
    Expression<int>? createdCounter,
    Expression<String>? createdDevice,
    Expression<int>? updatedPhysical,
    Expression<int>? updatedCounter,
    Expression<String>? updatedDevice,
    Expression<int>? deletedPhysical,
    Expression<int>? deletedCounter,
    Expression<String>? deletedDevice,
    Expression<String>? ext,
    Expression<int>? category,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (parentId != null) 'parent_id': parentId,
      if (name != null) 'name': name,
      if (kind != null) 'kind': kind,
      if (createdPhysical != null) 'created_physical': createdPhysical,
      if (createdCounter != null) 'created_counter': createdCounter,
      if (createdDevice != null) 'created_device': createdDevice,
      if (updatedPhysical != null) 'updated_physical': updatedPhysical,
      if (updatedCounter != null) 'updated_counter': updatedCounter,
      if (updatedDevice != null) 'updated_device': updatedDevice,
      if (deletedPhysical != null) 'deleted_physical': deletedPhysical,
      if (deletedCounter != null) 'deleted_counter': deletedCounter,
      if (deletedDevice != null) 'deleted_device': deletedDevice,
      if (ext != null) 'ext': ext,
      if (category != null) 'category': category,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NodesCompanion copyWith(
      {Value<String>? id,
      Value<String?>? parentId,
      Value<String>? name,
      Value<int>? kind,
      Value<int>? createdPhysical,
      Value<int>? createdCounter,
      Value<String>? createdDevice,
      Value<int>? updatedPhysical,
      Value<int>? updatedCounter,
      Value<String>? updatedDevice,
      Value<int?>? deletedPhysical,
      Value<int?>? deletedCounter,
      Value<String?>? deletedDevice,
      Value<String>? ext,
      Value<int?>? category,
      Value<int>? rowid}) {
    return NodesCompanion(
      id: id ?? this.id,
      parentId: parentId ?? this.parentId,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      createdPhysical: createdPhysical ?? this.createdPhysical,
      createdCounter: createdCounter ?? this.createdCounter,
      createdDevice: createdDevice ?? this.createdDevice,
      updatedPhysical: updatedPhysical ?? this.updatedPhysical,
      updatedCounter: updatedCounter ?? this.updatedCounter,
      updatedDevice: updatedDevice ?? this.updatedDevice,
      deletedPhysical: deletedPhysical ?? this.deletedPhysical,
      deletedCounter: deletedCounter ?? this.deletedCounter,
      deletedDevice: deletedDevice ?? this.deletedDevice,
      ext: ext ?? this.ext,
      category: category ?? this.category,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<String>(parentId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (kind.present) {
      map['kind'] = Variable<int>(kind.value);
    }
    if (createdPhysical.present) {
      map['created_physical'] = Variable<int>(createdPhysical.value);
    }
    if (createdCounter.present) {
      map['created_counter'] = Variable<int>(createdCounter.value);
    }
    if (createdDevice.present) {
      map['created_device'] = Variable<String>(createdDevice.value);
    }
    if (updatedPhysical.present) {
      map['updated_physical'] = Variable<int>(updatedPhysical.value);
    }
    if (updatedCounter.present) {
      map['updated_counter'] = Variable<int>(updatedCounter.value);
    }
    if (updatedDevice.present) {
      map['updated_device'] = Variable<String>(updatedDevice.value);
    }
    if (deletedPhysical.present) {
      map['deleted_physical'] = Variable<int>(deletedPhysical.value);
    }
    if (deletedCounter.present) {
      map['deleted_counter'] = Variable<int>(deletedCounter.value);
    }
    if (deletedDevice.present) {
      map['deleted_device'] = Variable<String>(deletedDevice.value);
    }
    if (ext.present) {
      map['ext'] = Variable<String>(ext.value);
    }
    if (category.present) {
      map['category'] = Variable<int>(category.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NodesCompanion(')
          ..write('id: $id, ')
          ..write('parentId: $parentId, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('createdPhysical: $createdPhysical, ')
          ..write('createdCounter: $createdCounter, ')
          ..write('createdDevice: $createdDevice, ')
          ..write('updatedPhysical: $updatedPhysical, ')
          ..write('updatedCounter: $updatedCounter, ')
          ..write('updatedDevice: $updatedDevice, ')
          ..write('deletedPhysical: $deletedPhysical, ')
          ..write('deletedCounter: $deletedCounter, ')
          ..write('deletedDevice: $deletedDevice, ')
          ..write('ext: $ext, ')
          ..write('category: $category, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FileVersionsTable extends FileVersions
    with TableInfo<$FileVersionsTable, FileVersionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FileVersionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nodeIdMeta = const VerificationMeta('nodeId');
  @override
  late final GeneratedColumn<String> nodeId = GeneratedColumn<String>(
      'node_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
      'size', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _blockSizeMeta =
      const VerificationMeta('blockSize');
  @override
  late final GeneratedColumn<int> blockSize = GeneratedColumn<int>(
      'block_size', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _partBlockCountMeta =
      const VerificationMeta('partBlockCount');
  @override
  late final GeneratedColumn<int> partBlockCount = GeneratedColumn<int>(
      'part_block_count', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _totalBlocksMeta =
      const VerificationMeta('totalBlocks');
  @override
  late final GeneratedColumn<int> totalBlocks = GeneratedColumn<int>(
      'total_blocks', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _wrappedFileKeyMeta =
      const VerificationMeta('wrappedFileKey');
  @override
  late final GeneratedColumn<Uint8List> wrappedFileKey =
      GeneratedColumn<Uint8List>('wrapped_file_key', aliasedName, false,
          type: DriftSqlType.blob, requiredDuringInsert: true);
  static const VerificationMeta _dedupHashMeta =
      const VerificationMeta('dedupHash');
  @override
  late final GeneratedColumn<String> dedupHash = GeneratedColumn<String>(
      'dedup_hash', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _createdPhysicalMeta =
      const VerificationMeta('createdPhysical');
  @override
  late final GeneratedColumn<int> createdPhysical = GeneratedColumn<int>(
      'created_physical', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _createdCounterMeta =
      const VerificationMeta('createdCounter');
  @override
  late final GeneratedColumn<int> createdCounter = GeneratedColumn<int>(
      'created_counter', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _createdDeviceMeta =
      const VerificationMeta('createdDevice');
  @override
  late final GeneratedColumn<String> createdDevice = GeneratedColumn<String>(
      'created_device', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        nodeId,
        size,
        blockSize,
        partBlockCount,
        totalBlocks,
        wrappedFileKey,
        dedupHash,
        createdPhysical,
        createdCounter,
        createdDevice
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'file_versions';
  @override
  VerificationContext validateIntegrity(Insertable<FileVersionRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('node_id')) {
      context.handle(_nodeIdMeta,
          nodeId.isAcceptableOrUnknown(data['node_id']!, _nodeIdMeta));
    } else if (isInserting) {
      context.missing(_nodeIdMeta);
    }
    if (data.containsKey('size')) {
      context.handle(
          _sizeMeta, size.isAcceptableOrUnknown(data['size']!, _sizeMeta));
    } else if (isInserting) {
      context.missing(_sizeMeta);
    }
    if (data.containsKey('block_size')) {
      context.handle(_blockSizeMeta,
          blockSize.isAcceptableOrUnknown(data['block_size']!, _blockSizeMeta));
    } else if (isInserting) {
      context.missing(_blockSizeMeta);
    }
    if (data.containsKey('part_block_count')) {
      context.handle(
          _partBlockCountMeta,
          partBlockCount.isAcceptableOrUnknown(
              data['part_block_count']!, _partBlockCountMeta));
    } else if (isInserting) {
      context.missing(_partBlockCountMeta);
    }
    if (data.containsKey('total_blocks')) {
      context.handle(
          _totalBlocksMeta,
          totalBlocks.isAcceptableOrUnknown(
              data['total_blocks']!, _totalBlocksMeta));
    } else if (isInserting) {
      context.missing(_totalBlocksMeta);
    }
    if (data.containsKey('wrapped_file_key')) {
      context.handle(
          _wrappedFileKeyMeta,
          wrappedFileKey.isAcceptableOrUnknown(
              data['wrapped_file_key']!, _wrappedFileKeyMeta));
    } else if (isInserting) {
      context.missing(_wrappedFileKeyMeta);
    }
    if (data.containsKey('dedup_hash')) {
      context.handle(_dedupHashMeta,
          dedupHash.isAcceptableOrUnknown(data['dedup_hash']!, _dedupHashMeta));
    } else if (isInserting) {
      context.missing(_dedupHashMeta);
    }
    if (data.containsKey('created_physical')) {
      context.handle(
          _createdPhysicalMeta,
          createdPhysical.isAcceptableOrUnknown(
              data['created_physical']!, _createdPhysicalMeta));
    } else if (isInserting) {
      context.missing(_createdPhysicalMeta);
    }
    if (data.containsKey('created_counter')) {
      context.handle(
          _createdCounterMeta,
          createdCounter.isAcceptableOrUnknown(
              data['created_counter']!, _createdCounterMeta));
    } else if (isInserting) {
      context.missing(_createdCounterMeta);
    }
    if (data.containsKey('created_device')) {
      context.handle(
          _createdDeviceMeta,
          createdDevice.isAcceptableOrUnknown(
              data['created_device']!, _createdDeviceMeta));
    } else if (isInserting) {
      context.missing(_createdDeviceMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FileVersionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FileVersionRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      nodeId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}node_id'])!,
      size: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}size'])!,
      blockSize: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}block_size'])!,
      partBlockCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}part_block_count'])!,
      totalBlocks: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}total_blocks'])!,
      wrappedFileKey: attachedDatabase.typeMapping
          .read(DriftSqlType.blob, data['${effectivePrefix}wrapped_file_key'])!,
      dedupHash: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}dedup_hash'])!,
      createdPhysical: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}created_physical'])!,
      createdCounter: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}created_counter'])!,
      createdDevice: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}created_device'])!,
    );
  }

  @override
  $FileVersionsTable createAlias(String alias) {
    return $FileVersionsTable(attachedDatabase, alias);
  }
}

class FileVersionRow extends DataClass implements Insertable<FileVersionRow> {
  final String id;
  final String nodeId;
  final int size;
  final int blockSize;
  final int partBlockCount;
  final int totalBlocks;
  final Uint8List wrappedFileKey;
  final String dedupHash;
  final int createdPhysical;
  final int createdCounter;
  final String createdDevice;
  const FileVersionRow(
      {required this.id,
      required this.nodeId,
      required this.size,
      required this.blockSize,
      required this.partBlockCount,
      required this.totalBlocks,
      required this.wrappedFileKey,
      required this.dedupHash,
      required this.createdPhysical,
      required this.createdCounter,
      required this.createdDevice});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['node_id'] = Variable<String>(nodeId);
    map['size'] = Variable<int>(size);
    map['block_size'] = Variable<int>(blockSize);
    map['part_block_count'] = Variable<int>(partBlockCount);
    map['total_blocks'] = Variable<int>(totalBlocks);
    map['wrapped_file_key'] = Variable<Uint8List>(wrappedFileKey);
    map['dedup_hash'] = Variable<String>(dedupHash);
    map['created_physical'] = Variable<int>(createdPhysical);
    map['created_counter'] = Variable<int>(createdCounter);
    map['created_device'] = Variable<String>(createdDevice);
    return map;
  }

  FileVersionsCompanion toCompanion(bool nullToAbsent) {
    return FileVersionsCompanion(
      id: Value(id),
      nodeId: Value(nodeId),
      size: Value(size),
      blockSize: Value(blockSize),
      partBlockCount: Value(partBlockCount),
      totalBlocks: Value(totalBlocks),
      wrappedFileKey: Value(wrappedFileKey),
      dedupHash: Value(dedupHash),
      createdPhysical: Value(createdPhysical),
      createdCounter: Value(createdCounter),
      createdDevice: Value(createdDevice),
    );
  }

  factory FileVersionRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FileVersionRow(
      id: serializer.fromJson<String>(json['id']),
      nodeId: serializer.fromJson<String>(json['nodeId']),
      size: serializer.fromJson<int>(json['size']),
      blockSize: serializer.fromJson<int>(json['blockSize']),
      partBlockCount: serializer.fromJson<int>(json['partBlockCount']),
      totalBlocks: serializer.fromJson<int>(json['totalBlocks']),
      wrappedFileKey: serializer.fromJson<Uint8List>(json['wrappedFileKey']),
      dedupHash: serializer.fromJson<String>(json['dedupHash']),
      createdPhysical: serializer.fromJson<int>(json['createdPhysical']),
      createdCounter: serializer.fromJson<int>(json['createdCounter']),
      createdDevice: serializer.fromJson<String>(json['createdDevice']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'nodeId': serializer.toJson<String>(nodeId),
      'size': serializer.toJson<int>(size),
      'blockSize': serializer.toJson<int>(blockSize),
      'partBlockCount': serializer.toJson<int>(partBlockCount),
      'totalBlocks': serializer.toJson<int>(totalBlocks),
      'wrappedFileKey': serializer.toJson<Uint8List>(wrappedFileKey),
      'dedupHash': serializer.toJson<String>(dedupHash),
      'createdPhysical': serializer.toJson<int>(createdPhysical),
      'createdCounter': serializer.toJson<int>(createdCounter),
      'createdDevice': serializer.toJson<String>(createdDevice),
    };
  }

  FileVersionRow copyWith(
          {String? id,
          String? nodeId,
          int? size,
          int? blockSize,
          int? partBlockCount,
          int? totalBlocks,
          Uint8List? wrappedFileKey,
          String? dedupHash,
          int? createdPhysical,
          int? createdCounter,
          String? createdDevice}) =>
      FileVersionRow(
        id: id ?? this.id,
        nodeId: nodeId ?? this.nodeId,
        size: size ?? this.size,
        blockSize: blockSize ?? this.blockSize,
        partBlockCount: partBlockCount ?? this.partBlockCount,
        totalBlocks: totalBlocks ?? this.totalBlocks,
        wrappedFileKey: wrappedFileKey ?? this.wrappedFileKey,
        dedupHash: dedupHash ?? this.dedupHash,
        createdPhysical: createdPhysical ?? this.createdPhysical,
        createdCounter: createdCounter ?? this.createdCounter,
        createdDevice: createdDevice ?? this.createdDevice,
      );
  FileVersionRow copyWithCompanion(FileVersionsCompanion data) {
    return FileVersionRow(
      id: data.id.present ? data.id.value : this.id,
      nodeId: data.nodeId.present ? data.nodeId.value : this.nodeId,
      size: data.size.present ? data.size.value : this.size,
      blockSize: data.blockSize.present ? data.blockSize.value : this.blockSize,
      partBlockCount: data.partBlockCount.present
          ? data.partBlockCount.value
          : this.partBlockCount,
      totalBlocks:
          data.totalBlocks.present ? data.totalBlocks.value : this.totalBlocks,
      wrappedFileKey: data.wrappedFileKey.present
          ? data.wrappedFileKey.value
          : this.wrappedFileKey,
      dedupHash: data.dedupHash.present ? data.dedupHash.value : this.dedupHash,
      createdPhysical: data.createdPhysical.present
          ? data.createdPhysical.value
          : this.createdPhysical,
      createdCounter: data.createdCounter.present
          ? data.createdCounter.value
          : this.createdCounter,
      createdDevice: data.createdDevice.present
          ? data.createdDevice.value
          : this.createdDevice,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FileVersionRow(')
          ..write('id: $id, ')
          ..write('nodeId: $nodeId, ')
          ..write('size: $size, ')
          ..write('blockSize: $blockSize, ')
          ..write('partBlockCount: $partBlockCount, ')
          ..write('totalBlocks: $totalBlocks, ')
          ..write('wrappedFileKey: $wrappedFileKey, ')
          ..write('dedupHash: $dedupHash, ')
          ..write('createdPhysical: $createdPhysical, ')
          ..write('createdCounter: $createdCounter, ')
          ..write('createdDevice: $createdDevice')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      nodeId,
      size,
      blockSize,
      partBlockCount,
      totalBlocks,
      $driftBlobEquality.hash(wrappedFileKey),
      dedupHash,
      createdPhysical,
      createdCounter,
      createdDevice);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FileVersionRow &&
          other.id == this.id &&
          other.nodeId == this.nodeId &&
          other.size == this.size &&
          other.blockSize == this.blockSize &&
          other.partBlockCount == this.partBlockCount &&
          other.totalBlocks == this.totalBlocks &&
          $driftBlobEquality.equals(
              other.wrappedFileKey, this.wrappedFileKey) &&
          other.dedupHash == this.dedupHash &&
          other.createdPhysical == this.createdPhysical &&
          other.createdCounter == this.createdCounter &&
          other.createdDevice == this.createdDevice);
}

class FileVersionsCompanion extends UpdateCompanion<FileVersionRow> {
  final Value<String> id;
  final Value<String> nodeId;
  final Value<int> size;
  final Value<int> blockSize;
  final Value<int> partBlockCount;
  final Value<int> totalBlocks;
  final Value<Uint8List> wrappedFileKey;
  final Value<String> dedupHash;
  final Value<int> createdPhysical;
  final Value<int> createdCounter;
  final Value<String> createdDevice;
  final Value<int> rowid;
  const FileVersionsCompanion({
    this.id = const Value.absent(),
    this.nodeId = const Value.absent(),
    this.size = const Value.absent(),
    this.blockSize = const Value.absent(),
    this.partBlockCount = const Value.absent(),
    this.totalBlocks = const Value.absent(),
    this.wrappedFileKey = const Value.absent(),
    this.dedupHash = const Value.absent(),
    this.createdPhysical = const Value.absent(),
    this.createdCounter = const Value.absent(),
    this.createdDevice = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FileVersionsCompanion.insert({
    required String id,
    required String nodeId,
    required int size,
    required int blockSize,
    required int partBlockCount,
    required int totalBlocks,
    required Uint8List wrappedFileKey,
    required String dedupHash,
    required int createdPhysical,
    required int createdCounter,
    required String createdDevice,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        nodeId = Value(nodeId),
        size = Value(size),
        blockSize = Value(blockSize),
        partBlockCount = Value(partBlockCount),
        totalBlocks = Value(totalBlocks),
        wrappedFileKey = Value(wrappedFileKey),
        dedupHash = Value(dedupHash),
        createdPhysical = Value(createdPhysical),
        createdCounter = Value(createdCounter),
        createdDevice = Value(createdDevice);
  static Insertable<FileVersionRow> custom({
    Expression<String>? id,
    Expression<String>? nodeId,
    Expression<int>? size,
    Expression<int>? blockSize,
    Expression<int>? partBlockCount,
    Expression<int>? totalBlocks,
    Expression<Uint8List>? wrappedFileKey,
    Expression<String>? dedupHash,
    Expression<int>? createdPhysical,
    Expression<int>? createdCounter,
    Expression<String>? createdDevice,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nodeId != null) 'node_id': nodeId,
      if (size != null) 'size': size,
      if (blockSize != null) 'block_size': blockSize,
      if (partBlockCount != null) 'part_block_count': partBlockCount,
      if (totalBlocks != null) 'total_blocks': totalBlocks,
      if (wrappedFileKey != null) 'wrapped_file_key': wrappedFileKey,
      if (dedupHash != null) 'dedup_hash': dedupHash,
      if (createdPhysical != null) 'created_physical': createdPhysical,
      if (createdCounter != null) 'created_counter': createdCounter,
      if (createdDevice != null) 'created_device': createdDevice,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FileVersionsCompanion copyWith(
      {Value<String>? id,
      Value<String>? nodeId,
      Value<int>? size,
      Value<int>? blockSize,
      Value<int>? partBlockCount,
      Value<int>? totalBlocks,
      Value<Uint8List>? wrappedFileKey,
      Value<String>? dedupHash,
      Value<int>? createdPhysical,
      Value<int>? createdCounter,
      Value<String>? createdDevice,
      Value<int>? rowid}) {
    return FileVersionsCompanion(
      id: id ?? this.id,
      nodeId: nodeId ?? this.nodeId,
      size: size ?? this.size,
      blockSize: blockSize ?? this.blockSize,
      partBlockCount: partBlockCount ?? this.partBlockCount,
      totalBlocks: totalBlocks ?? this.totalBlocks,
      wrappedFileKey: wrappedFileKey ?? this.wrappedFileKey,
      dedupHash: dedupHash ?? this.dedupHash,
      createdPhysical: createdPhysical ?? this.createdPhysical,
      createdCounter: createdCounter ?? this.createdCounter,
      createdDevice: createdDevice ?? this.createdDevice,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (nodeId.present) {
      map['node_id'] = Variable<String>(nodeId.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (blockSize.present) {
      map['block_size'] = Variable<int>(blockSize.value);
    }
    if (partBlockCount.present) {
      map['part_block_count'] = Variable<int>(partBlockCount.value);
    }
    if (totalBlocks.present) {
      map['total_blocks'] = Variable<int>(totalBlocks.value);
    }
    if (wrappedFileKey.present) {
      map['wrapped_file_key'] = Variable<Uint8List>(wrappedFileKey.value);
    }
    if (dedupHash.present) {
      map['dedup_hash'] = Variable<String>(dedupHash.value);
    }
    if (createdPhysical.present) {
      map['created_physical'] = Variable<int>(createdPhysical.value);
    }
    if (createdCounter.present) {
      map['created_counter'] = Variable<int>(createdCounter.value);
    }
    if (createdDevice.present) {
      map['created_device'] = Variable<String>(createdDevice.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FileVersionsCompanion(')
          ..write('id: $id, ')
          ..write('nodeId: $nodeId, ')
          ..write('size: $size, ')
          ..write('blockSize: $blockSize, ')
          ..write('partBlockCount: $partBlockCount, ')
          ..write('totalBlocks: $totalBlocks, ')
          ..write('wrappedFileKey: $wrappedFileKey, ')
          ..write('dedupHash: $dedupHash, ')
          ..write('createdPhysical: $createdPhysical, ')
          ..write('createdCounter: $createdCounter, ')
          ..write('createdDevice: $createdDevice, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PartsTable extends Parts with TableInfo<$PartsTable, PartRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PartsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _versionIdMeta =
      const VerificationMeta('versionId');
  @override
  late final GeneratedColumn<String> versionId = GeneratedColumn<String>(
      'version_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _partNumberMeta =
      const VerificationMeta('partNumber');
  @override
  late final GeneratedColumn<int> partNumber = GeneratedColumn<int>(
      'part_number', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _chatIdMeta = const VerificationMeta('chatId');
  @override
  late final GeneratedColumn<String> chatId = GeneratedColumn<String>(
      'chat_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _messageIdMeta =
      const VerificationMeta('messageId');
  @override
  late final GeneratedColumn<int> messageId = GeneratedColumn<int>(
      'message_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _remoteFileIdMeta =
      const VerificationMeta('remoteFileId');
  @override
  late final GeneratedColumn<String> remoteFileId = GeneratedColumn<String>(
      'remote_file_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _remoteUniqueIdMeta =
      const VerificationMeta('remoteUniqueId');
  @override
  late final GeneratedColumn<String> remoteUniqueId = GeneratedColumn<String>(
      'remote_unique_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _offsetMeta = const VerificationMeta('offset');
  @override
  late final GeneratedColumn<int> offset = GeneratedColumn<int>(
      'offset', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
      'size', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _blockCountMeta =
      const VerificationMeta('blockCount');
  @override
  late final GeneratedColumn<int> blockCount = GeneratedColumn<int>(
      'block_count', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _bundleIdMeta =
      const VerificationMeta('bundleId');
  @override
  late final GeneratedColumn<String> bundleId = GeneratedColumn<String>(
      'bundle_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        versionId,
        partNumber,
        chatId,
        messageId,
        remoteFileId,
        remoteUniqueId,
        offset,
        size,
        blockCount,
        bundleId
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'parts';
  @override
  VerificationContext validateIntegrity(Insertable<PartRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('version_id')) {
      context.handle(_versionIdMeta,
          versionId.isAcceptableOrUnknown(data['version_id']!, _versionIdMeta));
    } else if (isInserting) {
      context.missing(_versionIdMeta);
    }
    if (data.containsKey('part_number')) {
      context.handle(
          _partNumberMeta,
          partNumber.isAcceptableOrUnknown(
              data['part_number']!, _partNumberMeta));
    } else if (isInserting) {
      context.missing(_partNumberMeta);
    }
    if (data.containsKey('chat_id')) {
      context.handle(_chatIdMeta,
          chatId.isAcceptableOrUnknown(data['chat_id']!, _chatIdMeta));
    } else if (isInserting) {
      context.missing(_chatIdMeta);
    }
    if (data.containsKey('message_id')) {
      context.handle(_messageIdMeta,
          messageId.isAcceptableOrUnknown(data['message_id']!, _messageIdMeta));
    } else if (isInserting) {
      context.missing(_messageIdMeta);
    }
    if (data.containsKey('remote_file_id')) {
      context.handle(
          _remoteFileIdMeta,
          remoteFileId.isAcceptableOrUnknown(
              data['remote_file_id']!, _remoteFileIdMeta));
    } else if (isInserting) {
      context.missing(_remoteFileIdMeta);
    }
    if (data.containsKey('remote_unique_id')) {
      context.handle(
          _remoteUniqueIdMeta,
          remoteUniqueId.isAcceptableOrUnknown(
              data['remote_unique_id']!, _remoteUniqueIdMeta));
    } else if (isInserting) {
      context.missing(_remoteUniqueIdMeta);
    }
    if (data.containsKey('offset')) {
      context.handle(_offsetMeta,
          offset.isAcceptableOrUnknown(data['offset']!, _offsetMeta));
    } else if (isInserting) {
      context.missing(_offsetMeta);
    }
    if (data.containsKey('size')) {
      context.handle(
          _sizeMeta, size.isAcceptableOrUnknown(data['size']!, _sizeMeta));
    } else if (isInserting) {
      context.missing(_sizeMeta);
    }
    if (data.containsKey('block_count')) {
      context.handle(
          _blockCountMeta,
          blockCount.isAcceptableOrUnknown(
              data['block_count']!, _blockCountMeta));
    } else if (isInserting) {
      context.missing(_blockCountMeta);
    }
    if (data.containsKey('bundle_id')) {
      context.handle(_bundleIdMeta,
          bundleId.isAcceptableOrUnknown(data['bundle_id']!, _bundleIdMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PartRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PartRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      versionId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}version_id'])!,
      partNumber: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}part_number'])!,
      chatId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}chat_id'])!,
      messageId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}message_id'])!,
      remoteFileId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}remote_file_id'])!,
      remoteUniqueId: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}remote_unique_id'])!,
      offset: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}offset'])!,
      size: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}size'])!,
      blockCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}block_count'])!,
      bundleId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}bundle_id']),
    );
  }

  @override
  $PartsTable createAlias(String alias) {
    return $PartsTable(attachedDatabase, alias);
  }
}

class PartRow extends DataClass implements Insertable<PartRow> {
  final String id;
  final String versionId;
  final int partNumber;
  final String chatId;
  final int messageId;
  final String remoteFileId;
  final String remoteUniqueId;
  final int offset;
  final int size;
  final int blockCount;
  final String? bundleId;
  const PartRow(
      {required this.id,
      required this.versionId,
      required this.partNumber,
      required this.chatId,
      required this.messageId,
      required this.remoteFileId,
      required this.remoteUniqueId,
      required this.offset,
      required this.size,
      required this.blockCount,
      this.bundleId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['version_id'] = Variable<String>(versionId);
    map['part_number'] = Variable<int>(partNumber);
    map['chat_id'] = Variable<String>(chatId);
    map['message_id'] = Variable<int>(messageId);
    map['remote_file_id'] = Variable<String>(remoteFileId);
    map['remote_unique_id'] = Variable<String>(remoteUniqueId);
    map['offset'] = Variable<int>(offset);
    map['size'] = Variable<int>(size);
    map['block_count'] = Variable<int>(blockCount);
    if (!nullToAbsent || bundleId != null) {
      map['bundle_id'] = Variable<String>(bundleId);
    }
    return map;
  }

  PartsCompanion toCompanion(bool nullToAbsent) {
    return PartsCompanion(
      id: Value(id),
      versionId: Value(versionId),
      partNumber: Value(partNumber),
      chatId: Value(chatId),
      messageId: Value(messageId),
      remoteFileId: Value(remoteFileId),
      remoteUniqueId: Value(remoteUniqueId),
      offset: Value(offset),
      size: Value(size),
      blockCount: Value(blockCount),
      bundleId: bundleId == null && nullToAbsent
          ? const Value.absent()
          : Value(bundleId),
    );
  }

  factory PartRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PartRow(
      id: serializer.fromJson<String>(json['id']),
      versionId: serializer.fromJson<String>(json['versionId']),
      partNumber: serializer.fromJson<int>(json['partNumber']),
      chatId: serializer.fromJson<String>(json['chatId']),
      messageId: serializer.fromJson<int>(json['messageId']),
      remoteFileId: serializer.fromJson<String>(json['remoteFileId']),
      remoteUniqueId: serializer.fromJson<String>(json['remoteUniqueId']),
      offset: serializer.fromJson<int>(json['offset']),
      size: serializer.fromJson<int>(json['size']),
      blockCount: serializer.fromJson<int>(json['blockCount']),
      bundleId: serializer.fromJson<String?>(json['bundleId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'versionId': serializer.toJson<String>(versionId),
      'partNumber': serializer.toJson<int>(partNumber),
      'chatId': serializer.toJson<String>(chatId),
      'messageId': serializer.toJson<int>(messageId),
      'remoteFileId': serializer.toJson<String>(remoteFileId),
      'remoteUniqueId': serializer.toJson<String>(remoteUniqueId),
      'offset': serializer.toJson<int>(offset),
      'size': serializer.toJson<int>(size),
      'blockCount': serializer.toJson<int>(blockCount),
      'bundleId': serializer.toJson<String?>(bundleId),
    };
  }

  PartRow copyWith(
          {String? id,
          String? versionId,
          int? partNumber,
          String? chatId,
          int? messageId,
          String? remoteFileId,
          String? remoteUniqueId,
          int? offset,
          int? size,
          int? blockCount,
          Value<String?> bundleId = const Value.absent()}) =>
      PartRow(
        id: id ?? this.id,
        versionId: versionId ?? this.versionId,
        partNumber: partNumber ?? this.partNumber,
        chatId: chatId ?? this.chatId,
        messageId: messageId ?? this.messageId,
        remoteFileId: remoteFileId ?? this.remoteFileId,
        remoteUniqueId: remoteUniqueId ?? this.remoteUniqueId,
        offset: offset ?? this.offset,
        size: size ?? this.size,
        blockCount: blockCount ?? this.blockCount,
        bundleId: bundleId.present ? bundleId.value : this.bundleId,
      );
  PartRow copyWithCompanion(PartsCompanion data) {
    return PartRow(
      id: data.id.present ? data.id.value : this.id,
      versionId: data.versionId.present ? data.versionId.value : this.versionId,
      partNumber:
          data.partNumber.present ? data.partNumber.value : this.partNumber,
      chatId: data.chatId.present ? data.chatId.value : this.chatId,
      messageId: data.messageId.present ? data.messageId.value : this.messageId,
      remoteFileId: data.remoteFileId.present
          ? data.remoteFileId.value
          : this.remoteFileId,
      remoteUniqueId: data.remoteUniqueId.present
          ? data.remoteUniqueId.value
          : this.remoteUniqueId,
      offset: data.offset.present ? data.offset.value : this.offset,
      size: data.size.present ? data.size.value : this.size,
      blockCount:
          data.blockCount.present ? data.blockCount.value : this.blockCount,
      bundleId: data.bundleId.present ? data.bundleId.value : this.bundleId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PartRow(')
          ..write('id: $id, ')
          ..write('versionId: $versionId, ')
          ..write('partNumber: $partNumber, ')
          ..write('chatId: $chatId, ')
          ..write('messageId: $messageId, ')
          ..write('remoteFileId: $remoteFileId, ')
          ..write('remoteUniqueId: $remoteUniqueId, ')
          ..write('offset: $offset, ')
          ..write('size: $size, ')
          ..write('blockCount: $blockCount, ')
          ..write('bundleId: $bundleId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, versionId, partNumber, chatId, messageId,
      remoteFileId, remoteUniqueId, offset, size, blockCount, bundleId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PartRow &&
          other.id == this.id &&
          other.versionId == this.versionId &&
          other.partNumber == this.partNumber &&
          other.chatId == this.chatId &&
          other.messageId == this.messageId &&
          other.remoteFileId == this.remoteFileId &&
          other.remoteUniqueId == this.remoteUniqueId &&
          other.offset == this.offset &&
          other.size == this.size &&
          other.blockCount == this.blockCount &&
          other.bundleId == this.bundleId);
}

class PartsCompanion extends UpdateCompanion<PartRow> {
  final Value<String> id;
  final Value<String> versionId;
  final Value<int> partNumber;
  final Value<String> chatId;
  final Value<int> messageId;
  final Value<String> remoteFileId;
  final Value<String> remoteUniqueId;
  final Value<int> offset;
  final Value<int> size;
  final Value<int> blockCount;
  final Value<String?> bundleId;
  final Value<int> rowid;
  const PartsCompanion({
    this.id = const Value.absent(),
    this.versionId = const Value.absent(),
    this.partNumber = const Value.absent(),
    this.chatId = const Value.absent(),
    this.messageId = const Value.absent(),
    this.remoteFileId = const Value.absent(),
    this.remoteUniqueId = const Value.absent(),
    this.offset = const Value.absent(),
    this.size = const Value.absent(),
    this.blockCount = const Value.absent(),
    this.bundleId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PartsCompanion.insert({
    required String id,
    required String versionId,
    required int partNumber,
    required String chatId,
    required int messageId,
    required String remoteFileId,
    required String remoteUniqueId,
    required int offset,
    required int size,
    required int blockCount,
    this.bundleId = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        versionId = Value(versionId),
        partNumber = Value(partNumber),
        chatId = Value(chatId),
        messageId = Value(messageId),
        remoteFileId = Value(remoteFileId),
        remoteUniqueId = Value(remoteUniqueId),
        offset = Value(offset),
        size = Value(size),
        blockCount = Value(blockCount);
  static Insertable<PartRow> custom({
    Expression<String>? id,
    Expression<String>? versionId,
    Expression<int>? partNumber,
    Expression<String>? chatId,
    Expression<int>? messageId,
    Expression<String>? remoteFileId,
    Expression<String>? remoteUniqueId,
    Expression<int>? offset,
    Expression<int>? size,
    Expression<int>? blockCount,
    Expression<String>? bundleId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (versionId != null) 'version_id': versionId,
      if (partNumber != null) 'part_number': partNumber,
      if (chatId != null) 'chat_id': chatId,
      if (messageId != null) 'message_id': messageId,
      if (remoteFileId != null) 'remote_file_id': remoteFileId,
      if (remoteUniqueId != null) 'remote_unique_id': remoteUniqueId,
      if (offset != null) 'offset': offset,
      if (size != null) 'size': size,
      if (blockCount != null) 'block_count': blockCount,
      if (bundleId != null) 'bundle_id': bundleId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PartsCompanion copyWith(
      {Value<String>? id,
      Value<String>? versionId,
      Value<int>? partNumber,
      Value<String>? chatId,
      Value<int>? messageId,
      Value<String>? remoteFileId,
      Value<String>? remoteUniqueId,
      Value<int>? offset,
      Value<int>? size,
      Value<int>? blockCount,
      Value<String?>? bundleId,
      Value<int>? rowid}) {
    return PartsCompanion(
      id: id ?? this.id,
      versionId: versionId ?? this.versionId,
      partNumber: partNumber ?? this.partNumber,
      chatId: chatId ?? this.chatId,
      messageId: messageId ?? this.messageId,
      remoteFileId: remoteFileId ?? this.remoteFileId,
      remoteUniqueId: remoteUniqueId ?? this.remoteUniqueId,
      offset: offset ?? this.offset,
      size: size ?? this.size,
      blockCount: blockCount ?? this.blockCount,
      bundleId: bundleId ?? this.bundleId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (versionId.present) {
      map['version_id'] = Variable<String>(versionId.value);
    }
    if (partNumber.present) {
      map['part_number'] = Variable<int>(partNumber.value);
    }
    if (chatId.present) {
      map['chat_id'] = Variable<String>(chatId.value);
    }
    if (messageId.present) {
      map['message_id'] = Variable<int>(messageId.value);
    }
    if (remoteFileId.present) {
      map['remote_file_id'] = Variable<String>(remoteFileId.value);
    }
    if (remoteUniqueId.present) {
      map['remote_unique_id'] = Variable<String>(remoteUniqueId.value);
    }
    if (offset.present) {
      map['offset'] = Variable<int>(offset.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (blockCount.present) {
      map['block_count'] = Variable<int>(blockCount.value);
    }
    if (bundleId.present) {
      map['bundle_id'] = Variable<String>(bundleId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PartsCompanion(')
          ..write('id: $id, ')
          ..write('versionId: $versionId, ')
          ..write('partNumber: $partNumber, ')
          ..write('chatId: $chatId, ')
          ..write('messageId: $messageId, ')
          ..write('remoteFileId: $remoteFileId, ')
          ..write('remoteUniqueId: $remoteUniqueId, ')
          ..write('offset: $offset, ')
          ..write('size: $size, ')
          ..write('blockCount: $blockCount, ')
          ..write('bundleId: $bundleId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BundlesTable extends Bundles with TableInfo<$BundlesTable, BundleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BundlesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
      'size', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _blockSizeMeta =
      const VerificationMeta('blockSize');
  @override
  late final GeneratedColumn<int> blockSize = GeneratedColumn<int>(
      'block_size', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _totalBlocksMeta =
      const VerificationMeta('totalBlocks');
  @override
  late final GeneratedColumn<int> totalBlocks = GeneratedColumn<int>(
      'total_blocks', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [id, size, blockSize, totalBlocks];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bundles';
  @override
  VerificationContext validateIntegrity(Insertable<BundleRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('size')) {
      context.handle(
          _sizeMeta, size.isAcceptableOrUnknown(data['size']!, _sizeMeta));
    } else if (isInserting) {
      context.missing(_sizeMeta);
    }
    if (data.containsKey('block_size')) {
      context.handle(_blockSizeMeta,
          blockSize.isAcceptableOrUnknown(data['block_size']!, _blockSizeMeta));
    } else if (isInserting) {
      context.missing(_blockSizeMeta);
    }
    if (data.containsKey('total_blocks')) {
      context.handle(
          _totalBlocksMeta,
          totalBlocks.isAcceptableOrUnknown(
              data['total_blocks']!, _totalBlocksMeta));
    } else if (isInserting) {
      context.missing(_totalBlocksMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BundleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BundleRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      size: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}size'])!,
      blockSize: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}block_size'])!,
      totalBlocks: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}total_blocks'])!,
    );
  }

  @override
  $BundlesTable createAlias(String alias) {
    return $BundlesTable(attachedDatabase, alias);
  }
}

class BundleRow extends DataClass implements Insertable<BundleRow> {
  final String id;
  final int size;
  final int blockSize;
  final int totalBlocks;
  const BundleRow(
      {required this.id,
      required this.size,
      required this.blockSize,
      required this.totalBlocks});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['size'] = Variable<int>(size);
    map['block_size'] = Variable<int>(blockSize);
    map['total_blocks'] = Variable<int>(totalBlocks);
    return map;
  }

  BundlesCompanion toCompanion(bool nullToAbsent) {
    return BundlesCompanion(
      id: Value(id),
      size: Value(size),
      blockSize: Value(blockSize),
      totalBlocks: Value(totalBlocks),
    );
  }

  factory BundleRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BundleRow(
      id: serializer.fromJson<String>(json['id']),
      size: serializer.fromJson<int>(json['size']),
      blockSize: serializer.fromJson<int>(json['blockSize']),
      totalBlocks: serializer.fromJson<int>(json['totalBlocks']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'size': serializer.toJson<int>(size),
      'blockSize': serializer.toJson<int>(blockSize),
      'totalBlocks': serializer.toJson<int>(totalBlocks),
    };
  }

  BundleRow copyWith(
          {String? id, int? size, int? blockSize, int? totalBlocks}) =>
      BundleRow(
        id: id ?? this.id,
        size: size ?? this.size,
        blockSize: blockSize ?? this.blockSize,
        totalBlocks: totalBlocks ?? this.totalBlocks,
      );
  BundleRow copyWithCompanion(BundlesCompanion data) {
    return BundleRow(
      id: data.id.present ? data.id.value : this.id,
      size: data.size.present ? data.size.value : this.size,
      blockSize: data.blockSize.present ? data.blockSize.value : this.blockSize,
      totalBlocks:
          data.totalBlocks.present ? data.totalBlocks.value : this.totalBlocks,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BundleRow(')
          ..write('id: $id, ')
          ..write('size: $size, ')
          ..write('blockSize: $blockSize, ')
          ..write('totalBlocks: $totalBlocks')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, size, blockSize, totalBlocks);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BundleRow &&
          other.id == this.id &&
          other.size == this.size &&
          other.blockSize == this.blockSize &&
          other.totalBlocks == this.totalBlocks);
}

class BundlesCompanion extends UpdateCompanion<BundleRow> {
  final Value<String> id;
  final Value<int> size;
  final Value<int> blockSize;
  final Value<int> totalBlocks;
  final Value<int> rowid;
  const BundlesCompanion({
    this.id = const Value.absent(),
    this.size = const Value.absent(),
    this.blockSize = const Value.absent(),
    this.totalBlocks = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BundlesCompanion.insert({
    required String id,
    required int size,
    required int blockSize,
    required int totalBlocks,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        size = Value(size),
        blockSize = Value(blockSize),
        totalBlocks = Value(totalBlocks);
  static Insertable<BundleRow> custom({
    Expression<String>? id,
    Expression<int>? size,
    Expression<int>? blockSize,
    Expression<int>? totalBlocks,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (size != null) 'size': size,
      if (blockSize != null) 'block_size': blockSize,
      if (totalBlocks != null) 'total_blocks': totalBlocks,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BundlesCompanion copyWith(
      {Value<String>? id,
      Value<int>? size,
      Value<int>? blockSize,
      Value<int>? totalBlocks,
      Value<int>? rowid}) {
    return BundlesCompanion(
      id: id ?? this.id,
      size: size ?? this.size,
      blockSize: blockSize ?? this.blockSize,
      totalBlocks: totalBlocks ?? this.totalBlocks,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (blockSize.present) {
      map['block_size'] = Variable<int>(blockSize.value);
    }
    if (totalBlocks.present) {
      map['total_blocks'] = Variable<int>(totalBlocks.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BundlesCompanion(')
          ..write('id: $id, ')
          ..write('size: $size, ')
          ..write('blockSize: $blockSize, ')
          ..write('totalBlocks: $totalBlocks, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BundleEntriesTable extends BundleEntries
    with TableInfo<$BundleEntriesTable, BundleEntryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BundleEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _versionIdMeta =
      const VerificationMeta('versionId');
  @override
  late final GeneratedColumn<String> versionId = GeneratedColumn<String>(
      'version_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _bundleIdMeta =
      const VerificationMeta('bundleId');
  @override
  late final GeneratedColumn<String> bundleId = GeneratedColumn<String>(
      'bundle_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _bundleOffsetMeta =
      const VerificationMeta('bundleOffset');
  @override
  late final GeneratedColumn<int> bundleOffset = GeneratedColumn<int>(
      'bundle_offset', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _lengthMeta = const VerificationMeta('length');
  @override
  late final GeneratedColumn<int> length = GeneratedColumn<int>(
      'length', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [versionId, bundleId, bundleOffset, length];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bundle_entries';
  @override
  VerificationContext validateIntegrity(Insertable<BundleEntryRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('version_id')) {
      context.handle(_versionIdMeta,
          versionId.isAcceptableOrUnknown(data['version_id']!, _versionIdMeta));
    } else if (isInserting) {
      context.missing(_versionIdMeta);
    }
    if (data.containsKey('bundle_id')) {
      context.handle(_bundleIdMeta,
          bundleId.isAcceptableOrUnknown(data['bundle_id']!, _bundleIdMeta));
    } else if (isInserting) {
      context.missing(_bundleIdMeta);
    }
    if (data.containsKey('bundle_offset')) {
      context.handle(
          _bundleOffsetMeta,
          bundleOffset.isAcceptableOrUnknown(
              data['bundle_offset']!, _bundleOffsetMeta));
    } else if (isInserting) {
      context.missing(_bundleOffsetMeta);
    }
    if (data.containsKey('length')) {
      context.handle(_lengthMeta,
          length.isAcceptableOrUnknown(data['length']!, _lengthMeta));
    } else if (isInserting) {
      context.missing(_lengthMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {versionId, bundleId};
  @override
  BundleEntryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BundleEntryRow(
      versionId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}version_id'])!,
      bundleId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}bundle_id'])!,
      bundleOffset: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}bundle_offset'])!,
      length: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}length'])!,
    );
  }

  @override
  $BundleEntriesTable createAlias(String alias) {
    return $BundleEntriesTable(attachedDatabase, alias);
  }
}

class BundleEntryRow extends DataClass implements Insertable<BundleEntryRow> {
  final String versionId;
  final String bundleId;
  final int bundleOffset;
  final int length;
  const BundleEntryRow(
      {required this.versionId,
      required this.bundleId,
      required this.bundleOffset,
      required this.length});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['version_id'] = Variable<String>(versionId);
    map['bundle_id'] = Variable<String>(bundleId);
    map['bundle_offset'] = Variable<int>(bundleOffset);
    map['length'] = Variable<int>(length);
    return map;
  }

  BundleEntriesCompanion toCompanion(bool nullToAbsent) {
    return BundleEntriesCompanion(
      versionId: Value(versionId),
      bundleId: Value(bundleId),
      bundleOffset: Value(bundleOffset),
      length: Value(length),
    );
  }

  factory BundleEntryRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BundleEntryRow(
      versionId: serializer.fromJson<String>(json['versionId']),
      bundleId: serializer.fromJson<String>(json['bundleId']),
      bundleOffset: serializer.fromJson<int>(json['bundleOffset']),
      length: serializer.fromJson<int>(json['length']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'versionId': serializer.toJson<String>(versionId),
      'bundleId': serializer.toJson<String>(bundleId),
      'bundleOffset': serializer.toJson<int>(bundleOffset),
      'length': serializer.toJson<int>(length),
    };
  }

  BundleEntryRow copyWith(
          {String? versionId,
          String? bundleId,
          int? bundleOffset,
          int? length}) =>
      BundleEntryRow(
        versionId: versionId ?? this.versionId,
        bundleId: bundleId ?? this.bundleId,
        bundleOffset: bundleOffset ?? this.bundleOffset,
        length: length ?? this.length,
      );
  BundleEntryRow copyWithCompanion(BundleEntriesCompanion data) {
    return BundleEntryRow(
      versionId: data.versionId.present ? data.versionId.value : this.versionId,
      bundleId: data.bundleId.present ? data.bundleId.value : this.bundleId,
      bundleOffset: data.bundleOffset.present
          ? data.bundleOffset.value
          : this.bundleOffset,
      length: data.length.present ? data.length.value : this.length,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BundleEntryRow(')
          ..write('versionId: $versionId, ')
          ..write('bundleId: $bundleId, ')
          ..write('bundleOffset: $bundleOffset, ')
          ..write('length: $length')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(versionId, bundleId, bundleOffset, length);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BundleEntryRow &&
          other.versionId == this.versionId &&
          other.bundleId == this.bundleId &&
          other.bundleOffset == this.bundleOffset &&
          other.length == this.length);
}

class BundleEntriesCompanion extends UpdateCompanion<BundleEntryRow> {
  final Value<String> versionId;
  final Value<String> bundleId;
  final Value<int> bundleOffset;
  final Value<int> length;
  final Value<int> rowid;
  const BundleEntriesCompanion({
    this.versionId = const Value.absent(),
    this.bundleId = const Value.absent(),
    this.bundleOffset = const Value.absent(),
    this.length = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BundleEntriesCompanion.insert({
    required String versionId,
    required String bundleId,
    required int bundleOffset,
    required int length,
    this.rowid = const Value.absent(),
  })  : versionId = Value(versionId),
        bundleId = Value(bundleId),
        bundleOffset = Value(bundleOffset),
        length = Value(length);
  static Insertable<BundleEntryRow> custom({
    Expression<String>? versionId,
    Expression<String>? bundleId,
    Expression<int>? bundleOffset,
    Expression<int>? length,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (versionId != null) 'version_id': versionId,
      if (bundleId != null) 'bundle_id': bundleId,
      if (bundleOffset != null) 'bundle_offset': bundleOffset,
      if (length != null) 'length': length,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BundleEntriesCompanion copyWith(
      {Value<String>? versionId,
      Value<String>? bundleId,
      Value<int>? bundleOffset,
      Value<int>? length,
      Value<int>? rowid}) {
    return BundleEntriesCompanion(
      versionId: versionId ?? this.versionId,
      bundleId: bundleId ?? this.bundleId,
      bundleOffset: bundleOffset ?? this.bundleOffset,
      length: length ?? this.length,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (versionId.present) {
      map['version_id'] = Variable<String>(versionId.value);
    }
    if (bundleId.present) {
      map['bundle_id'] = Variable<String>(bundleId.value);
    }
    if (bundleOffset.present) {
      map['bundle_offset'] = Variable<int>(bundleOffset.value);
    }
    if (length.present) {
      map['length'] = Variable<int>(length.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BundleEntriesCompanion(')
          ..write('versionId: $versionId, ')
          ..write('bundleId: $bundleId, ')
          ..write('bundleOffset: $bundleOffset, ')
          ..write('length: $length, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OpsTable extends Ops with TableInfo<$OpsTable, OpRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OpsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _physicalMeta =
      const VerificationMeta('physical');
  @override
  late final GeneratedColumn<int> physical = GeneratedColumn<int>(
      'physical', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _counterMeta =
      const VerificationMeta('counter');
  @override
  late final GeneratedColumn<int> counter = GeneratedColumn<int>(
      'counter', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _deviceIdMeta =
      const VerificationMeta('deviceId');
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
      'device_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<int> kind = GeneratedColumn<int>(
      'kind', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _payloadMeta =
      const VerificationMeta('payload');
  @override
  late final GeneratedColumn<Uint8List> payload = GeneratedColumn<Uint8List>(
      'payload', aliasedName, false,
      type: DriftSqlType.blob, requiredDuringInsert: true);
  static const VerificationMeta _appliedAtMeta =
      const VerificationMeta('appliedAt');
  @override
  late final GeneratedColumn<int> appliedAt = GeneratedColumn<int>(
      'applied_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, physical, counter, deviceId, kind, payload, appliedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ops';
  @override
  VerificationContext validateIntegrity(Insertable<OpRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('physical')) {
      context.handle(_physicalMeta,
          physical.isAcceptableOrUnknown(data['physical']!, _physicalMeta));
    } else if (isInserting) {
      context.missing(_physicalMeta);
    }
    if (data.containsKey('counter')) {
      context.handle(_counterMeta,
          counter.isAcceptableOrUnknown(data['counter']!, _counterMeta));
    } else if (isInserting) {
      context.missing(_counterMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(_deviceIdMeta,
          deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta));
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
          _kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(_payloadMeta,
          payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta));
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('applied_at')) {
      context.handle(_appliedAtMeta,
          appliedAt.isAcceptableOrUnknown(data['applied_at']!, _appliedAtMeta));
    } else if (isInserting) {
      context.missing(_appliedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OpRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OpRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      physical: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}physical'])!,
      counter: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}counter'])!,
      deviceId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}device_id'])!,
      kind: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}kind'])!,
      payload: attachedDatabase.typeMapping
          .read(DriftSqlType.blob, data['${effectivePrefix}payload'])!,
      appliedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}applied_at'])!,
    );
  }

  @override
  $OpsTable createAlias(String alias) {
    return $OpsTable(attachedDatabase, alias);
  }
}

class OpRow extends DataClass implements Insertable<OpRow> {
  final String id;
  final int physical;
  final int counter;
  final String deviceId;
  final int kind;
  final Uint8List payload;
  final int appliedAt;
  const OpRow(
      {required this.id,
      required this.physical,
      required this.counter,
      required this.deviceId,
      required this.kind,
      required this.payload,
      required this.appliedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['physical'] = Variable<int>(physical);
    map['counter'] = Variable<int>(counter);
    map['device_id'] = Variable<String>(deviceId);
    map['kind'] = Variable<int>(kind);
    map['payload'] = Variable<Uint8List>(payload);
    map['applied_at'] = Variable<int>(appliedAt);
    return map;
  }

  OpsCompanion toCompanion(bool nullToAbsent) {
    return OpsCompanion(
      id: Value(id),
      physical: Value(physical),
      counter: Value(counter),
      deviceId: Value(deviceId),
      kind: Value(kind),
      payload: Value(payload),
      appliedAt: Value(appliedAt),
    );
  }

  factory OpRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OpRow(
      id: serializer.fromJson<String>(json['id']),
      physical: serializer.fromJson<int>(json['physical']),
      counter: serializer.fromJson<int>(json['counter']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      kind: serializer.fromJson<int>(json['kind']),
      payload: serializer.fromJson<Uint8List>(json['payload']),
      appliedAt: serializer.fromJson<int>(json['appliedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'physical': serializer.toJson<int>(physical),
      'counter': serializer.toJson<int>(counter),
      'deviceId': serializer.toJson<String>(deviceId),
      'kind': serializer.toJson<int>(kind),
      'payload': serializer.toJson<Uint8List>(payload),
      'appliedAt': serializer.toJson<int>(appliedAt),
    };
  }

  OpRow copyWith(
          {String? id,
          int? physical,
          int? counter,
          String? deviceId,
          int? kind,
          Uint8List? payload,
          int? appliedAt}) =>
      OpRow(
        id: id ?? this.id,
        physical: physical ?? this.physical,
        counter: counter ?? this.counter,
        deviceId: deviceId ?? this.deviceId,
        kind: kind ?? this.kind,
        payload: payload ?? this.payload,
        appliedAt: appliedAt ?? this.appliedAt,
      );
  OpRow copyWithCompanion(OpsCompanion data) {
    return OpRow(
      id: data.id.present ? data.id.value : this.id,
      physical: data.physical.present ? data.physical.value : this.physical,
      counter: data.counter.present ? data.counter.value : this.counter,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      kind: data.kind.present ? data.kind.value : this.kind,
      payload: data.payload.present ? data.payload.value : this.payload,
      appliedAt: data.appliedAt.present ? data.appliedAt.value : this.appliedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OpRow(')
          ..write('id: $id, ')
          ..write('physical: $physical, ')
          ..write('counter: $counter, ')
          ..write('deviceId: $deviceId, ')
          ..write('kind: $kind, ')
          ..write('payload: $payload, ')
          ..write('appliedAt: $appliedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, physical, counter, deviceId, kind,
      $driftBlobEquality.hash(payload), appliedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OpRow &&
          other.id == this.id &&
          other.physical == this.physical &&
          other.counter == this.counter &&
          other.deviceId == this.deviceId &&
          other.kind == this.kind &&
          $driftBlobEquality.equals(other.payload, this.payload) &&
          other.appliedAt == this.appliedAt);
}

class OpsCompanion extends UpdateCompanion<OpRow> {
  final Value<String> id;
  final Value<int> physical;
  final Value<int> counter;
  final Value<String> deviceId;
  final Value<int> kind;
  final Value<Uint8List> payload;
  final Value<int> appliedAt;
  final Value<int> rowid;
  const OpsCompanion({
    this.id = const Value.absent(),
    this.physical = const Value.absent(),
    this.counter = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.kind = const Value.absent(),
    this.payload = const Value.absent(),
    this.appliedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OpsCompanion.insert({
    required String id,
    required int physical,
    required int counter,
    required String deviceId,
    required int kind,
    required Uint8List payload,
    required int appliedAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        physical = Value(physical),
        counter = Value(counter),
        deviceId = Value(deviceId),
        kind = Value(kind),
        payload = Value(payload),
        appliedAt = Value(appliedAt);
  static Insertable<OpRow> custom({
    Expression<String>? id,
    Expression<int>? physical,
    Expression<int>? counter,
    Expression<String>? deviceId,
    Expression<int>? kind,
    Expression<Uint8List>? payload,
    Expression<int>? appliedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (physical != null) 'physical': physical,
      if (counter != null) 'counter': counter,
      if (deviceId != null) 'device_id': deviceId,
      if (kind != null) 'kind': kind,
      if (payload != null) 'payload': payload,
      if (appliedAt != null) 'applied_at': appliedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OpsCompanion copyWith(
      {Value<String>? id,
      Value<int>? physical,
      Value<int>? counter,
      Value<String>? deviceId,
      Value<int>? kind,
      Value<Uint8List>? payload,
      Value<int>? appliedAt,
      Value<int>? rowid}) {
    return OpsCompanion(
      id: id ?? this.id,
      physical: physical ?? this.physical,
      counter: counter ?? this.counter,
      deviceId: deviceId ?? this.deviceId,
      kind: kind ?? this.kind,
      payload: payload ?? this.payload,
      appliedAt: appliedAt ?? this.appliedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (physical.present) {
      map['physical'] = Variable<int>(physical.value);
    }
    if (counter.present) {
      map['counter'] = Variable<int>(counter.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<int>(kind.value);
    }
    if (payload.present) {
      map['payload'] = Variable<Uint8List>(payload.value);
    }
    if (appliedAt.present) {
      map['applied_at'] = Variable<int>(appliedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OpsCompanion(')
          ..write('id: $id, ')
          ..write('physical: $physical, ')
          ..write('counter: $counter, ')
          ..write('deviceId: $deviceId, ')
          ..write('kind: $kind, ')
          ..write('payload: $payload, ')
          ..write('appliedAt: $appliedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $JobsTable extends Jobs with TableInfo<$JobsTable, JobRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $JobsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
      'kind', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<int> state = GeneratedColumn<int>(
      'state', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _payloadMeta =
      const VerificationMeta('payload');
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
      'payload', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _attemptsMeta =
      const VerificationMeta('attempts');
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
      'attempts', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _nextRunAtMeta =
      const VerificationMeta('nextRunAt');
  @override
  late final GeneratedColumn<int> nextRunAt = GeneratedColumn<int>(
      'next_run_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
      'created_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _priorityMeta =
      const VerificationMeta('priority');
  @override
  late final GeneratedColumn<int> priority = GeneratedColumn<int>(
      'priority', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _stagingMeta =
      const VerificationMeta('staging');
  @override
  late final GeneratedColumn<int> staging = GeneratedColumn<int>(
      'staging', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        kind,
        state,
        payload,
        attempts,
        nextRunAt,
        createdAt,
        updatedAt,
        priority,
        staging
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'jobs';
  @override
  VerificationContext validateIntegrity(Insertable<JobRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
          _kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('state')) {
      context.handle(
          _stateMeta, state.isAcceptableOrUnknown(data['state']!, _stateMeta));
    } else if (isInserting) {
      context.missing(_stateMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(_payloadMeta,
          payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta));
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('attempts')) {
      context.handle(_attemptsMeta,
          attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta));
    } else if (isInserting) {
      context.missing(_attemptsMeta);
    }
    if (data.containsKey('next_run_at')) {
      context.handle(
          _nextRunAtMeta,
          nextRunAt.isAcceptableOrUnknown(
              data['next_run_at']!, _nextRunAtMeta));
    } else if (isInserting) {
      context.missing(_nextRunAtMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('priority')) {
      context.handle(_priorityMeta,
          priority.isAcceptableOrUnknown(data['priority']!, _priorityMeta));
    }
    if (data.containsKey('staging')) {
      context.handle(_stagingMeta,
          staging.isAcceptableOrUnknown(data['staging']!, _stagingMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  JobRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return JobRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      kind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
      state: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}state'])!,
      payload: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}payload'])!,
      attempts: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}attempts'])!,
      nextRunAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}next_run_at'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_at'])!,
      priority: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}priority']),
      staging: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}staging']),
    );
  }

  @override
  $JobsTable createAlias(String alias) {
    return $JobsTable(attachedDatabase, alias);
  }
}

class JobRow extends DataClass implements Insertable<JobRow> {
  final String id;
  final String kind;
  final int state;
  final String payload;
  final int attempts;
  final int nextRunAt;
  final int createdAt;
  final int updatedAt;

  /// Schema v7 compatibility columns for 0.33 vaults, populated from the
  /// JSON payload on writes.
  final int? priority;
  final int? staging;
  const JobRow(
      {required this.id,
      required this.kind,
      required this.state,
      required this.payload,
      required this.attempts,
      required this.nextRunAt,
      required this.createdAt,
      required this.updatedAt,
      this.priority,
      this.staging});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['kind'] = Variable<String>(kind);
    map['state'] = Variable<int>(state);
    map['payload'] = Variable<String>(payload);
    map['attempts'] = Variable<int>(attempts);
    map['next_run_at'] = Variable<int>(nextRunAt);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || priority != null) {
      map['priority'] = Variable<int>(priority);
    }
    if (!nullToAbsent || staging != null) {
      map['staging'] = Variable<int>(staging);
    }
    return map;
  }

  JobsCompanion toCompanion(bool nullToAbsent) {
    return JobsCompanion(
      id: Value(id),
      kind: Value(kind),
      state: Value(state),
      payload: Value(payload),
      attempts: Value(attempts),
      nextRunAt: Value(nextRunAt),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      priority: priority == null && nullToAbsent
          ? const Value.absent()
          : Value(priority),
      staging: staging == null && nullToAbsent
          ? const Value.absent()
          : Value(staging),
    );
  }

  factory JobRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return JobRow(
      id: serializer.fromJson<String>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      state: serializer.fromJson<int>(json['state']),
      payload: serializer.fromJson<String>(json['payload']),
      attempts: serializer.fromJson<int>(json['attempts']),
      nextRunAt: serializer.fromJson<int>(json['nextRunAt']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      priority: serializer.fromJson<int?>(json['priority']),
      staging: serializer.fromJson<int?>(json['staging']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'kind': serializer.toJson<String>(kind),
      'state': serializer.toJson<int>(state),
      'payload': serializer.toJson<String>(payload),
      'attempts': serializer.toJson<int>(attempts),
      'nextRunAt': serializer.toJson<int>(nextRunAt),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'priority': serializer.toJson<int?>(priority),
      'staging': serializer.toJson<int?>(staging),
    };
  }

  JobRow copyWith(
          {String? id,
          String? kind,
          int? state,
          String? payload,
          int? attempts,
          int? nextRunAt,
          int? createdAt,
          int? updatedAt,
          Value<int?> priority = const Value.absent(),
          Value<int?> staging = const Value.absent()}) =>
      JobRow(
        id: id ?? this.id,
        kind: kind ?? this.kind,
        state: state ?? this.state,
        payload: payload ?? this.payload,
        attempts: attempts ?? this.attempts,
        nextRunAt: nextRunAt ?? this.nextRunAt,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        priority: priority.present ? priority.value : this.priority,
        staging: staging.present ? staging.value : this.staging,
      );
  JobRow copyWithCompanion(JobsCompanion data) {
    return JobRow(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      state: data.state.present ? data.state.value : this.state,
      payload: data.payload.present ? data.payload.value : this.payload,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      nextRunAt: data.nextRunAt.present ? data.nextRunAt.value : this.nextRunAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      priority: data.priority.present ? data.priority.value : this.priority,
      staging: data.staging.present ? data.staging.value : this.staging,
    );
  }

  @override
  String toString() {
    return (StringBuffer('JobRow(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('state: $state, ')
          ..write('payload: $payload, ')
          ..write('attempts: $attempts, ')
          ..write('nextRunAt: $nextRunAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('priority: $priority, ')
          ..write('staging: $staging')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, kind, state, payload, attempts, nextRunAt,
      createdAt, updatedAt, priority, staging);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JobRow &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.state == this.state &&
          other.payload == this.payload &&
          other.attempts == this.attempts &&
          other.nextRunAt == this.nextRunAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.priority == this.priority &&
          other.staging == this.staging);
}

class JobsCompanion extends UpdateCompanion<JobRow> {
  final Value<String> id;
  final Value<String> kind;
  final Value<int> state;
  final Value<String> payload;
  final Value<int> attempts;
  final Value<int> nextRunAt;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> priority;
  final Value<int?> staging;
  final Value<int> rowid;
  const JobsCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.state = const Value.absent(),
    this.payload = const Value.absent(),
    this.attempts = const Value.absent(),
    this.nextRunAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.priority = const Value.absent(),
    this.staging = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  JobsCompanion.insert({
    required String id,
    required String kind,
    required int state,
    required String payload,
    required int attempts,
    required int nextRunAt,
    required int createdAt,
    required int updatedAt,
    this.priority = const Value.absent(),
    this.staging = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        kind = Value(kind),
        state = Value(state),
        payload = Value(payload),
        attempts = Value(attempts),
        nextRunAt = Value(nextRunAt),
        createdAt = Value(createdAt),
        updatedAt = Value(updatedAt);
  static Insertable<JobRow> custom({
    Expression<String>? id,
    Expression<String>? kind,
    Expression<int>? state,
    Expression<String>? payload,
    Expression<int>? attempts,
    Expression<int>? nextRunAt,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? priority,
    Expression<int>? staging,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (state != null) 'state': state,
      if (payload != null) 'payload': payload,
      if (attempts != null) 'attempts': attempts,
      if (nextRunAt != null) 'next_run_at': nextRunAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (priority != null) 'priority': priority,
      if (staging != null) 'staging': staging,
      if (rowid != null) 'rowid': rowid,
    });
  }

  JobsCompanion copyWith(
      {Value<String>? id,
      Value<String>? kind,
      Value<int>? state,
      Value<String>? payload,
      Value<int>? attempts,
      Value<int>? nextRunAt,
      Value<int>? createdAt,
      Value<int>? updatedAt,
      Value<int?>? priority,
      Value<int?>? staging,
      Value<int>? rowid}) {
    return JobsCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      state: state ?? this.state,
      payload: payload ?? this.payload,
      attempts: attempts ?? this.attempts,
      nextRunAt: nextRunAt ?? this.nextRunAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      priority: priority ?? this.priority,
      staging: staging ?? this.staging,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (state.present) {
      map['state'] = Variable<int>(state.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (nextRunAt.present) {
      map['next_run_at'] = Variable<int>(nextRunAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (priority.present) {
      map['priority'] = Variable<int>(priority.value);
    }
    if (staging.present) {
      map['staging'] = Variable<int>(staging.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('JobsCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('state: $state, ')
          ..write('payload: $payload, ')
          ..write('attempts: $attempts, ')
          ..write('nextRunAt: $nextRunAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('priority: $priority, ')
          ..write('staging: $staging, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CacheBlocksTable extends CacheBlocks
    with TableInfo<$CacheBlocksTable, CacheBlockRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CacheBlocksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _partIdMeta = const VerificationMeta('partId');
  @override
  late final GeneratedColumn<String> partId = GeneratedColumn<String>(
      'part_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _blockIndexMeta =
      const VerificationMeta('blockIndex');
  @override
  late final GeneratedColumn<int> blockIndex = GeneratedColumn<int>(
      'block_index', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _filePathMeta =
      const VerificationMeta('filePath');
  @override
  late final GeneratedColumn<String> filePath = GeneratedColumn<String>(
      'file_path', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
      'size', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _lastAccessedAtMeta =
      const VerificationMeta('lastAccessedAt');
  @override
  late final GeneratedColumn<int> lastAccessedAt = GeneratedColumn<int>(
      'last_accessed_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [partId, blockIndex, filePath, size, lastAccessedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cache_blocks';
  @override
  VerificationContext validateIntegrity(Insertable<CacheBlockRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('part_id')) {
      context.handle(_partIdMeta,
          partId.isAcceptableOrUnknown(data['part_id']!, _partIdMeta));
    } else if (isInserting) {
      context.missing(_partIdMeta);
    }
    if (data.containsKey('block_index')) {
      context.handle(
          _blockIndexMeta,
          blockIndex.isAcceptableOrUnknown(
              data['block_index']!, _blockIndexMeta));
    } else if (isInserting) {
      context.missing(_blockIndexMeta);
    }
    if (data.containsKey('file_path')) {
      context.handle(_filePathMeta,
          filePath.isAcceptableOrUnknown(data['file_path']!, _filePathMeta));
    } else if (isInserting) {
      context.missing(_filePathMeta);
    }
    if (data.containsKey('size')) {
      context.handle(
          _sizeMeta, size.isAcceptableOrUnknown(data['size']!, _sizeMeta));
    } else if (isInserting) {
      context.missing(_sizeMeta);
    }
    if (data.containsKey('last_accessed_at')) {
      context.handle(
          _lastAccessedAtMeta,
          lastAccessedAt.isAcceptableOrUnknown(
              data['last_accessed_at']!, _lastAccessedAtMeta));
    } else if (isInserting) {
      context.missing(_lastAccessedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {partId, blockIndex};
  @override
  CacheBlockRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CacheBlockRow(
      partId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}part_id'])!,
      blockIndex: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}block_index'])!,
      filePath: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}file_path'])!,
      size: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}size'])!,
      lastAccessedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}last_accessed_at'])!,
    );
  }

  @override
  $CacheBlocksTable createAlias(String alias) {
    return $CacheBlocksTable(attachedDatabase, alias);
  }
}

class CacheBlockRow extends DataClass implements Insertable<CacheBlockRow> {
  final String partId;
  final int blockIndex;
  final String filePath;
  final int size;
  final int lastAccessedAt;
  const CacheBlockRow(
      {required this.partId,
      required this.blockIndex,
      required this.filePath,
      required this.size,
      required this.lastAccessedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['part_id'] = Variable<String>(partId);
    map['block_index'] = Variable<int>(blockIndex);
    map['file_path'] = Variable<String>(filePath);
    map['size'] = Variable<int>(size);
    map['last_accessed_at'] = Variable<int>(lastAccessedAt);
    return map;
  }

  CacheBlocksCompanion toCompanion(bool nullToAbsent) {
    return CacheBlocksCompanion(
      partId: Value(partId),
      blockIndex: Value(blockIndex),
      filePath: Value(filePath),
      size: Value(size),
      lastAccessedAt: Value(lastAccessedAt),
    );
  }

  factory CacheBlockRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CacheBlockRow(
      partId: serializer.fromJson<String>(json['partId']),
      blockIndex: serializer.fromJson<int>(json['blockIndex']),
      filePath: serializer.fromJson<String>(json['filePath']),
      size: serializer.fromJson<int>(json['size']),
      lastAccessedAt: serializer.fromJson<int>(json['lastAccessedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'partId': serializer.toJson<String>(partId),
      'blockIndex': serializer.toJson<int>(blockIndex),
      'filePath': serializer.toJson<String>(filePath),
      'size': serializer.toJson<int>(size),
      'lastAccessedAt': serializer.toJson<int>(lastAccessedAt),
    };
  }

  CacheBlockRow copyWith(
          {String? partId,
          int? blockIndex,
          String? filePath,
          int? size,
          int? lastAccessedAt}) =>
      CacheBlockRow(
        partId: partId ?? this.partId,
        blockIndex: blockIndex ?? this.blockIndex,
        filePath: filePath ?? this.filePath,
        size: size ?? this.size,
        lastAccessedAt: lastAccessedAt ?? this.lastAccessedAt,
      );
  CacheBlockRow copyWithCompanion(CacheBlocksCompanion data) {
    return CacheBlockRow(
      partId: data.partId.present ? data.partId.value : this.partId,
      blockIndex:
          data.blockIndex.present ? data.blockIndex.value : this.blockIndex,
      filePath: data.filePath.present ? data.filePath.value : this.filePath,
      size: data.size.present ? data.size.value : this.size,
      lastAccessedAt: data.lastAccessedAt.present
          ? data.lastAccessedAt.value
          : this.lastAccessedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CacheBlockRow(')
          ..write('partId: $partId, ')
          ..write('blockIndex: $blockIndex, ')
          ..write('filePath: $filePath, ')
          ..write('size: $size, ')
          ..write('lastAccessedAt: $lastAccessedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(partId, blockIndex, filePath, size, lastAccessedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CacheBlockRow &&
          other.partId == this.partId &&
          other.blockIndex == this.blockIndex &&
          other.filePath == this.filePath &&
          other.size == this.size &&
          other.lastAccessedAt == this.lastAccessedAt);
}

class CacheBlocksCompanion extends UpdateCompanion<CacheBlockRow> {
  final Value<String> partId;
  final Value<int> blockIndex;
  final Value<String> filePath;
  final Value<int> size;
  final Value<int> lastAccessedAt;
  final Value<int> rowid;
  const CacheBlocksCompanion({
    this.partId = const Value.absent(),
    this.blockIndex = const Value.absent(),
    this.filePath = const Value.absent(),
    this.size = const Value.absent(),
    this.lastAccessedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CacheBlocksCompanion.insert({
    required String partId,
    required int blockIndex,
    required String filePath,
    required int size,
    required int lastAccessedAt,
    this.rowid = const Value.absent(),
  })  : partId = Value(partId),
        blockIndex = Value(blockIndex),
        filePath = Value(filePath),
        size = Value(size),
        lastAccessedAt = Value(lastAccessedAt);
  static Insertable<CacheBlockRow> custom({
    Expression<String>? partId,
    Expression<int>? blockIndex,
    Expression<String>? filePath,
    Expression<int>? size,
    Expression<int>? lastAccessedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (partId != null) 'part_id': partId,
      if (blockIndex != null) 'block_index': blockIndex,
      if (filePath != null) 'file_path': filePath,
      if (size != null) 'size': size,
      if (lastAccessedAt != null) 'last_accessed_at': lastAccessedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CacheBlocksCompanion copyWith(
      {Value<String>? partId,
      Value<int>? blockIndex,
      Value<String>? filePath,
      Value<int>? size,
      Value<int>? lastAccessedAt,
      Value<int>? rowid}) {
    return CacheBlocksCompanion(
      partId: partId ?? this.partId,
      blockIndex: blockIndex ?? this.blockIndex,
      filePath: filePath ?? this.filePath,
      size: size ?? this.size,
      lastAccessedAt: lastAccessedAt ?? this.lastAccessedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (partId.present) {
      map['part_id'] = Variable<String>(partId.value);
    }
    if (blockIndex.present) {
      map['block_index'] = Variable<int>(blockIndex.value);
    }
    if (filePath.present) {
      map['file_path'] = Variable<String>(filePath.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (lastAccessedAt.present) {
      map['last_accessed_at'] = Variable<int>(lastAccessedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CacheBlocksCompanion(')
          ..write('partId: $partId, ')
          ..write('blockIndex: $blockIndex, ')
          ..write('filePath: $filePath, ')
          ..write('size: $size, ')
          ..write('lastAccessedAt: $lastAccessedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SettingsTable extends Settings
    with TableInfo<$SettingsTable, SettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
      'key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
      'value', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings';
  @override
  VerificationContext validateIntegrity(Insertable<SettingRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
          _keyMeta, key.isAcceptableOrUnknown(data['key']!, _keyMeta));
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
          _valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SettingRow(
      key: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}key'])!,
      value: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}value'])!,
    );
  }

  @override
  $SettingsTable createAlias(String alias) {
    return $SettingsTable(attachedDatabase, alias);
  }
}

class SettingRow extends DataClass implements Insertable<SettingRow> {
  final String key;
  final String value;
  const SettingRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  SettingsCompanion toCompanion(bool nullToAbsent) {
    return SettingsCompanion(
      key: Value(key),
      value: Value(value),
    );
  }

  factory SettingRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SettingRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  SettingRow copyWith({String? key, String? value}) => SettingRow(
        key: key ?? this.key,
        value: value ?? this.value,
      );
  SettingRow copyWithCompanion(SettingsCompanion data) {
    return SettingRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SettingRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SettingRow &&
          other.key == this.key &&
          other.value == this.value);
}

class SettingsCompanion extends UpdateCompanion<SettingRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const SettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  })  : key = Value(key),
        value = Value(value);
  static Insertable<SettingRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SettingsCompanion copyWith(
      {Value<String>? key, Value<String>? value, Value<int>? rowid}) {
    return SettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ParitySetsTable extends ParitySets
    with TableInfo<$ParitySetsTable, ParitySetRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ParitySetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _versionIdMeta =
      const VerificationMeta('versionId');
  @override
  late final GeneratedColumn<String> versionId = GeneratedColumn<String>(
      'version_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _kMeta = const VerificationMeta('k');
  @override
  late final GeneratedColumn<int> k = GeneratedColumn<int>(
      'k', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _parityCountMeta =
      const VerificationMeta('parityCount');
  @override
  late final GeneratedColumn<int> parityCount = GeneratedColumn<int>(
      'parity_count', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _shardSizeMeta =
      const VerificationMeta('shardSize');
  @override
  late final GeneratedColumn<int> shardSize = GeneratedColumn<int>(
      'shard_size', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _totalSizeMeta =
      const VerificationMeta('totalSize');
  @override
  late final GeneratedColumn<int> totalSize = GeneratedColumn<int>(
      'total_size', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [versionId, k, parityCount, shardSize, totalSize];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'parity_sets';
  @override
  VerificationContext validateIntegrity(Insertable<ParitySetRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('version_id')) {
      context.handle(_versionIdMeta,
          versionId.isAcceptableOrUnknown(data['version_id']!, _versionIdMeta));
    } else if (isInserting) {
      context.missing(_versionIdMeta);
    }
    if (data.containsKey('k')) {
      context.handle(_kMeta, k.isAcceptableOrUnknown(data['k']!, _kMeta));
    } else if (isInserting) {
      context.missing(_kMeta);
    }
    if (data.containsKey('parity_count')) {
      context.handle(
          _parityCountMeta,
          parityCount.isAcceptableOrUnknown(
              data['parity_count']!, _parityCountMeta));
    } else if (isInserting) {
      context.missing(_parityCountMeta);
    }
    if (data.containsKey('shard_size')) {
      context.handle(_shardSizeMeta,
          shardSize.isAcceptableOrUnknown(data['shard_size']!, _shardSizeMeta));
    } else if (isInserting) {
      context.missing(_shardSizeMeta);
    }
    if (data.containsKey('total_size')) {
      context.handle(_totalSizeMeta,
          totalSize.isAcceptableOrUnknown(data['total_size']!, _totalSizeMeta));
    } else if (isInserting) {
      context.missing(_totalSizeMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {versionId};
  @override
  ParitySetRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ParitySetRow(
      versionId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}version_id'])!,
      k: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}k'])!,
      parityCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}parity_count'])!,
      shardSize: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}shard_size'])!,
      totalSize: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}total_size'])!,
    );
  }

  @override
  $ParitySetsTable createAlias(String alias) {
    return $ParitySetsTable(attachedDatabase, alias);
  }
}

class ParitySetRow extends DataClass implements Insertable<ParitySetRow> {
  final String versionId;
  final int k;
  final int parityCount;
  final int shardSize;
  final int totalSize;
  const ParitySetRow(
      {required this.versionId,
      required this.k,
      required this.parityCount,
      required this.shardSize,
      required this.totalSize});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['version_id'] = Variable<String>(versionId);
    map['k'] = Variable<int>(k);
    map['parity_count'] = Variable<int>(parityCount);
    map['shard_size'] = Variable<int>(shardSize);
    map['total_size'] = Variable<int>(totalSize);
    return map;
  }

  ParitySetsCompanion toCompanion(bool nullToAbsent) {
    return ParitySetsCompanion(
      versionId: Value(versionId),
      k: Value(k),
      parityCount: Value(parityCount),
      shardSize: Value(shardSize),
      totalSize: Value(totalSize),
    );
  }

  factory ParitySetRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ParitySetRow(
      versionId: serializer.fromJson<String>(json['versionId']),
      k: serializer.fromJson<int>(json['k']),
      parityCount: serializer.fromJson<int>(json['parityCount']),
      shardSize: serializer.fromJson<int>(json['shardSize']),
      totalSize: serializer.fromJson<int>(json['totalSize']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'versionId': serializer.toJson<String>(versionId),
      'k': serializer.toJson<int>(k),
      'parityCount': serializer.toJson<int>(parityCount),
      'shardSize': serializer.toJson<int>(shardSize),
      'totalSize': serializer.toJson<int>(totalSize),
    };
  }

  ParitySetRow copyWith(
          {String? versionId,
          int? k,
          int? parityCount,
          int? shardSize,
          int? totalSize}) =>
      ParitySetRow(
        versionId: versionId ?? this.versionId,
        k: k ?? this.k,
        parityCount: parityCount ?? this.parityCount,
        shardSize: shardSize ?? this.shardSize,
        totalSize: totalSize ?? this.totalSize,
      );
  ParitySetRow copyWithCompanion(ParitySetsCompanion data) {
    return ParitySetRow(
      versionId: data.versionId.present ? data.versionId.value : this.versionId,
      k: data.k.present ? data.k.value : this.k,
      parityCount:
          data.parityCount.present ? data.parityCount.value : this.parityCount,
      shardSize: data.shardSize.present ? data.shardSize.value : this.shardSize,
      totalSize: data.totalSize.present ? data.totalSize.value : this.totalSize,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ParitySetRow(')
          ..write('versionId: $versionId, ')
          ..write('k: $k, ')
          ..write('parityCount: $parityCount, ')
          ..write('shardSize: $shardSize, ')
          ..write('totalSize: $totalSize')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(versionId, k, parityCount, shardSize, totalSize);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ParitySetRow &&
          other.versionId == this.versionId &&
          other.k == this.k &&
          other.parityCount == this.parityCount &&
          other.shardSize == this.shardSize &&
          other.totalSize == this.totalSize);
}

class ParitySetsCompanion extends UpdateCompanion<ParitySetRow> {
  final Value<String> versionId;
  final Value<int> k;
  final Value<int> parityCount;
  final Value<int> shardSize;
  final Value<int> totalSize;
  final Value<int> rowid;
  const ParitySetsCompanion({
    this.versionId = const Value.absent(),
    this.k = const Value.absent(),
    this.parityCount = const Value.absent(),
    this.shardSize = const Value.absent(),
    this.totalSize = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ParitySetsCompanion.insert({
    required String versionId,
    required int k,
    required int parityCount,
    required int shardSize,
    required int totalSize,
    this.rowid = const Value.absent(),
  })  : versionId = Value(versionId),
        k = Value(k),
        parityCount = Value(parityCount),
        shardSize = Value(shardSize),
        totalSize = Value(totalSize);
  static Insertable<ParitySetRow> custom({
    Expression<String>? versionId,
    Expression<int>? k,
    Expression<int>? parityCount,
    Expression<int>? shardSize,
    Expression<int>? totalSize,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (versionId != null) 'version_id': versionId,
      if (k != null) 'k': k,
      if (parityCount != null) 'parity_count': parityCount,
      if (shardSize != null) 'shard_size': shardSize,
      if (totalSize != null) 'total_size': totalSize,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ParitySetsCompanion copyWith(
      {Value<String>? versionId,
      Value<int>? k,
      Value<int>? parityCount,
      Value<int>? shardSize,
      Value<int>? totalSize,
      Value<int>? rowid}) {
    return ParitySetsCompanion(
      versionId: versionId ?? this.versionId,
      k: k ?? this.k,
      parityCount: parityCount ?? this.parityCount,
      shardSize: shardSize ?? this.shardSize,
      totalSize: totalSize ?? this.totalSize,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (versionId.present) {
      map['version_id'] = Variable<String>(versionId.value);
    }
    if (k.present) {
      map['k'] = Variable<int>(k.value);
    }
    if (parityCount.present) {
      map['parity_count'] = Variable<int>(parityCount.value);
    }
    if (shardSize.present) {
      map['shard_size'] = Variable<int>(shardSize.value);
    }
    if (totalSize.present) {
      map['total_size'] = Variable<int>(totalSize.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ParitySetsCompanion(')
          ..write('versionId: $versionId, ')
          ..write('k: $k, ')
          ..write('parityCount: $parityCount, ')
          ..write('shardSize: $shardSize, ')
          ..write('totalSize: $totalSize, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ParityShardsTable extends ParityShards
    with TableInfo<$ParityShardsTable, ParityShardRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ParityShardsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _versionIdMeta =
      const VerificationMeta('versionId');
  @override
  late final GeneratedColumn<String> versionId = GeneratedColumn<String>(
      'version_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _shardIndexMeta =
      const VerificationMeta('shardIndex');
  @override
  late final GeneratedColumn<int> shardIndex = GeneratedColumn<int>(
      'shard_index', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _pathMeta = const VerificationMeta('path');
  @override
  late final GeneratedColumn<String> path = GeneratedColumn<String>(
      'path', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [versionId, shardIndex, path];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'parity_shards';
  @override
  VerificationContext validateIntegrity(Insertable<ParityShardRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('version_id')) {
      context.handle(_versionIdMeta,
          versionId.isAcceptableOrUnknown(data['version_id']!, _versionIdMeta));
    } else if (isInserting) {
      context.missing(_versionIdMeta);
    }
    if (data.containsKey('shard_index')) {
      context.handle(
          _shardIndexMeta,
          shardIndex.isAcceptableOrUnknown(
              data['shard_index']!, _shardIndexMeta));
    } else if (isInserting) {
      context.missing(_shardIndexMeta);
    }
    if (data.containsKey('path')) {
      context.handle(
          _pathMeta, path.isAcceptableOrUnknown(data['path']!, _pathMeta));
    } else if (isInserting) {
      context.missing(_pathMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {versionId, shardIndex};
  @override
  ParityShardRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ParityShardRow(
      versionId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}version_id'])!,
      shardIndex: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}shard_index'])!,
      path: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}path'])!,
    );
  }

  @override
  $ParityShardsTable createAlias(String alias) {
    return $ParityShardsTable(attachedDatabase, alias);
  }
}

class ParityShardRow extends DataClass implements Insertable<ParityShardRow> {
  final String versionId;
  final int shardIndex;
  final String path;
  const ParityShardRow(
      {required this.versionId, required this.shardIndex, required this.path});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['version_id'] = Variable<String>(versionId);
    map['shard_index'] = Variable<int>(shardIndex);
    map['path'] = Variable<String>(path);
    return map;
  }

  ParityShardsCompanion toCompanion(bool nullToAbsent) {
    return ParityShardsCompanion(
      versionId: Value(versionId),
      shardIndex: Value(shardIndex),
      path: Value(path),
    );
  }

  factory ParityShardRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ParityShardRow(
      versionId: serializer.fromJson<String>(json['versionId']),
      shardIndex: serializer.fromJson<int>(json['shardIndex']),
      path: serializer.fromJson<String>(json['path']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'versionId': serializer.toJson<String>(versionId),
      'shardIndex': serializer.toJson<int>(shardIndex),
      'path': serializer.toJson<String>(path),
    };
  }

  ParityShardRow copyWith({String? versionId, int? shardIndex, String? path}) =>
      ParityShardRow(
        versionId: versionId ?? this.versionId,
        shardIndex: shardIndex ?? this.shardIndex,
        path: path ?? this.path,
      );
  ParityShardRow copyWithCompanion(ParityShardsCompanion data) {
    return ParityShardRow(
      versionId: data.versionId.present ? data.versionId.value : this.versionId,
      shardIndex:
          data.shardIndex.present ? data.shardIndex.value : this.shardIndex,
      path: data.path.present ? data.path.value : this.path,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ParityShardRow(')
          ..write('versionId: $versionId, ')
          ..write('shardIndex: $shardIndex, ')
          ..write('path: $path')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(versionId, shardIndex, path);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ParityShardRow &&
          other.versionId == this.versionId &&
          other.shardIndex == this.shardIndex &&
          other.path == this.path);
}

class ParityShardsCompanion extends UpdateCompanion<ParityShardRow> {
  final Value<String> versionId;
  final Value<int> shardIndex;
  final Value<String> path;
  final Value<int> rowid;
  const ParityShardsCompanion({
    this.versionId = const Value.absent(),
    this.shardIndex = const Value.absent(),
    this.path = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ParityShardsCompanion.insert({
    required String versionId,
    required int shardIndex,
    required String path,
    this.rowid = const Value.absent(),
  })  : versionId = Value(versionId),
        shardIndex = Value(shardIndex),
        path = Value(path);
  static Insertable<ParityShardRow> custom({
    Expression<String>? versionId,
    Expression<int>? shardIndex,
    Expression<String>? path,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (versionId != null) 'version_id': versionId,
      if (shardIndex != null) 'shard_index': shardIndex,
      if (path != null) 'path': path,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ParityShardsCompanion copyWith(
      {Value<String>? versionId,
      Value<int>? shardIndex,
      Value<String>? path,
      Value<int>? rowid}) {
    return ParityShardsCompanion(
      versionId: versionId ?? this.versionId,
      shardIndex: shardIndex ?? this.shardIndex,
      path: path ?? this.path,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (versionId.present) {
      map['version_id'] = Variable<String>(versionId.value);
    }
    if (shardIndex.present) {
      map['shard_index'] = Variable<int>(shardIndex.value);
    }
    if (path.present) {
      map['path'] = Variable<String>(path.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ParityShardsCompanion(')
          ..write('versionId: $versionId, ')
          ..write('shardIndex: $shardIndex, ')
          ..write('path: $path, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NodeOcrTable extends NodeOcr with TableInfo<$NodeOcrTable, NodeOcrRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NodeOcrTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nodeIdMeta = const VerificationMeta('nodeId');
  @override
  late final GeneratedColumn<String> nodeId = GeneratedColumn<String>(
      'node_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _versionIdMeta =
      const VerificationMeta('versionId');
  @override
  late final GeneratedColumn<String> versionId = GeneratedColumn<String>(
      'version_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _contentMeta =
      const VerificationMeta('content');
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
      'text', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [nodeId, versionId, content, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'node_ocr';
  @override
  VerificationContext validateIntegrity(Insertable<NodeOcrRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('node_id')) {
      context.handle(_nodeIdMeta,
          nodeId.isAcceptableOrUnknown(data['node_id']!, _nodeIdMeta));
    } else if (isInserting) {
      context.missing(_nodeIdMeta);
    }
    if (data.containsKey('version_id')) {
      context.handle(_versionIdMeta,
          versionId.isAcceptableOrUnknown(data['version_id']!, _versionIdMeta));
    }
    if (data.containsKey('text')) {
      context.handle(_contentMeta,
          content.isAcceptableOrUnknown(data['text']!, _contentMeta));
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {nodeId};
  @override
  NodeOcrRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NodeOcrRow(
      nodeId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}node_id'])!,
      versionId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}version_id']),
      content: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}text'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $NodeOcrTable createAlias(String alias) {
    return $NodeOcrTable(attachedDatabase, alias);
  }
}

class NodeOcrRow extends DataClass implements Insertable<NodeOcrRow> {
  final String nodeId;
  final String? versionId;
  final String content;
  final int updatedAt;
  const NodeOcrRow(
      {required this.nodeId,
      this.versionId,
      required this.content,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['node_id'] = Variable<String>(nodeId);
    if (!nullToAbsent || versionId != null) {
      map['version_id'] = Variable<String>(versionId);
    }
    map['text'] = Variable<String>(content);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  NodeOcrCompanion toCompanion(bool nullToAbsent) {
    return NodeOcrCompanion(
      nodeId: Value(nodeId),
      versionId: versionId == null && nullToAbsent
          ? const Value.absent()
          : Value(versionId),
      content: Value(content),
      updatedAt: Value(updatedAt),
    );
  }

  factory NodeOcrRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NodeOcrRow(
      nodeId: serializer.fromJson<String>(json['nodeId']),
      versionId: serializer.fromJson<String?>(json['versionId']),
      content: serializer.fromJson<String>(json['content']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'nodeId': serializer.toJson<String>(nodeId),
      'versionId': serializer.toJson<String?>(versionId),
      'content': serializer.toJson<String>(content),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  NodeOcrRow copyWith(
          {String? nodeId,
          Value<String?> versionId = const Value.absent(),
          String? content,
          int? updatedAt}) =>
      NodeOcrRow(
        nodeId: nodeId ?? this.nodeId,
        versionId: versionId.present ? versionId.value : this.versionId,
        content: content ?? this.content,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  NodeOcrRow copyWithCompanion(NodeOcrCompanion data) {
    return NodeOcrRow(
      nodeId: data.nodeId.present ? data.nodeId.value : this.nodeId,
      versionId: data.versionId.present ? data.versionId.value : this.versionId,
      content: data.content.present ? data.content.value : this.content,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NodeOcrRow(')
          ..write('nodeId: $nodeId, ')
          ..write('versionId: $versionId, ')
          ..write('content: $content, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(nodeId, versionId, content, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NodeOcrRow &&
          other.nodeId == this.nodeId &&
          other.versionId == this.versionId &&
          other.content == this.content &&
          other.updatedAt == this.updatedAt);
}

class NodeOcrCompanion extends UpdateCompanion<NodeOcrRow> {
  final Value<String> nodeId;
  final Value<String?> versionId;
  final Value<String> content;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const NodeOcrCompanion({
    this.nodeId = const Value.absent(),
    this.versionId = const Value.absent(),
    this.content = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NodeOcrCompanion.insert({
    required String nodeId,
    this.versionId = const Value.absent(),
    required String content,
    required int updatedAt,
    this.rowid = const Value.absent(),
  })  : nodeId = Value(nodeId),
        content = Value(content),
        updatedAt = Value(updatedAt);
  static Insertable<NodeOcrRow> custom({
    Expression<String>? nodeId,
    Expression<String>? versionId,
    Expression<String>? content,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (nodeId != null) 'node_id': nodeId,
      if (versionId != null) 'version_id': versionId,
      if (content != null) 'text': content,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NodeOcrCompanion copyWith(
      {Value<String>? nodeId,
      Value<String?>? versionId,
      Value<String>? content,
      Value<int>? updatedAt,
      Value<int>? rowid}) {
    return NodeOcrCompanion(
      nodeId: nodeId ?? this.nodeId,
      versionId: versionId ?? this.versionId,
      content: content ?? this.content,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (nodeId.present) {
      map['node_id'] = Variable<String>(nodeId.value);
    }
    if (versionId.present) {
      map['version_id'] = Variable<String>(versionId.value);
    }
    if (content.present) {
      map['text'] = Variable<String>(content.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NodeOcrCompanion(')
          ..write('nodeId: $nodeId, ')
          ..write('versionId: $versionId, ')
          ..write('content: $content, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NodeTagsTable extends NodeTags
    with TableInfo<$NodeTagsTable, NodeTagRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NodeTagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nodeIdMeta = const VerificationMeta('nodeId');
  @override
  late final GeneratedColumn<String> nodeId = GeneratedColumn<String>(
      'node_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _tagMeta = const VerificationMeta('tag');
  @override
  late final GeneratedColumn<String> tag = GeneratedColumn<String>(
      'tag', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
      'source', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
      'created_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [nodeId, tag, source, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'node_tags';
  @override
  VerificationContext validateIntegrity(Insertable<NodeTagRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('node_id')) {
      context.handle(_nodeIdMeta,
          nodeId.isAcceptableOrUnknown(data['node_id']!, _nodeIdMeta));
    } else if (isInserting) {
      context.missing(_nodeIdMeta);
    }
    if (data.containsKey('tag')) {
      context.handle(
          _tagMeta, tag.isAcceptableOrUnknown(data['tag']!, _tagMeta));
    } else if (isInserting) {
      context.missing(_tagMeta);
    }
    if (data.containsKey('source')) {
      context.handle(_sourceMeta,
          source.isAcceptableOrUnknown(data['source']!, _sourceMeta));
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {nodeId, tag};
  @override
  NodeTagRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NodeTagRow(
      nodeId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}node_id'])!,
      tag: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}tag'])!,
      source: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $NodeTagsTable createAlias(String alias) {
    return $NodeTagsTable(attachedDatabase, alias);
  }
}

class NodeTagRow extends DataClass implements Insertable<NodeTagRow> {
  final String nodeId;
  final String tag;
  final String source;
  final int createdAt;
  const NodeTagRow(
      {required this.nodeId,
      required this.tag,
      required this.source,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['node_id'] = Variable<String>(nodeId);
    map['tag'] = Variable<String>(tag);
    map['source'] = Variable<String>(source);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  NodeTagsCompanion toCompanion(bool nullToAbsent) {
    return NodeTagsCompanion(
      nodeId: Value(nodeId),
      tag: Value(tag),
      source: Value(source),
      createdAt: Value(createdAt),
    );
  }

  factory NodeTagRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NodeTagRow(
      nodeId: serializer.fromJson<String>(json['nodeId']),
      tag: serializer.fromJson<String>(json['tag']),
      source: serializer.fromJson<String>(json['source']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'nodeId': serializer.toJson<String>(nodeId),
      'tag': serializer.toJson<String>(tag),
      'source': serializer.toJson<String>(source),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  NodeTagRow copyWith(
          {String? nodeId, String? tag, String? source, int? createdAt}) =>
      NodeTagRow(
        nodeId: nodeId ?? this.nodeId,
        tag: tag ?? this.tag,
        source: source ?? this.source,
        createdAt: createdAt ?? this.createdAt,
      );
  NodeTagRow copyWithCompanion(NodeTagsCompanion data) {
    return NodeTagRow(
      nodeId: data.nodeId.present ? data.nodeId.value : this.nodeId,
      tag: data.tag.present ? data.tag.value : this.tag,
      source: data.source.present ? data.source.value : this.source,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NodeTagRow(')
          ..write('nodeId: $nodeId, ')
          ..write('tag: $tag, ')
          ..write('source: $source, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(nodeId, tag, source, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NodeTagRow &&
          other.nodeId == this.nodeId &&
          other.tag == this.tag &&
          other.source == this.source &&
          other.createdAt == this.createdAt);
}

class NodeTagsCompanion extends UpdateCompanion<NodeTagRow> {
  final Value<String> nodeId;
  final Value<String> tag;
  final Value<String> source;
  final Value<int> createdAt;
  final Value<int> rowid;
  const NodeTagsCompanion({
    this.nodeId = const Value.absent(),
    this.tag = const Value.absent(),
    this.source = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NodeTagsCompanion.insert({
    required String nodeId,
    required String tag,
    required String source,
    required int createdAt,
    this.rowid = const Value.absent(),
  })  : nodeId = Value(nodeId),
        tag = Value(tag),
        source = Value(source),
        createdAt = Value(createdAt);
  static Insertable<NodeTagRow> custom({
    Expression<String>? nodeId,
    Expression<String>? tag,
    Expression<String>? source,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (nodeId != null) 'node_id': nodeId,
      if (tag != null) 'tag': tag,
      if (source != null) 'source': source,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NodeTagsCompanion copyWith(
      {Value<String>? nodeId,
      Value<String>? tag,
      Value<String>? source,
      Value<int>? createdAt,
      Value<int>? rowid}) {
    return NodeTagsCompanion(
      nodeId: nodeId ?? this.nodeId,
      tag: tag ?? this.tag,
      source: source ?? this.source,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (nodeId.present) {
      map['node_id'] = Variable<String>(nodeId.value);
    }
    if (tag.present) {
      map['tag'] = Variable<String>(tag.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NodeTagsCompanion(')
          ..write('nodeId: $nodeId, ')
          ..write('tag: $tag, ')
          ..write('source: $source, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FavoritesTable extends Favorites
    with TableInfo<$FavoritesTable, FavoriteRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FavoritesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nodeIdMeta = const VerificationMeta('nodeId');
  @override
  late final GeneratedColumn<String> nodeId = GeneratedColumn<String>(
      'node_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
      'created_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [nodeId, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'favorites';
  @override
  VerificationContext validateIntegrity(Insertable<FavoriteRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('node_id')) {
      context.handle(_nodeIdMeta,
          nodeId.isAcceptableOrUnknown(data['node_id']!, _nodeIdMeta));
    } else if (isInserting) {
      context.missing(_nodeIdMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {nodeId};
  @override
  FavoriteRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FavoriteRow(
      nodeId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}node_id'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $FavoritesTable createAlias(String alias) {
    return $FavoritesTable(attachedDatabase, alias);
  }
}

class FavoriteRow extends DataClass implements Insertable<FavoriteRow> {
  final String nodeId;
  final int createdAt;
  const FavoriteRow({required this.nodeId, required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['node_id'] = Variable<String>(nodeId);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  FavoritesCompanion toCompanion(bool nullToAbsent) {
    return FavoritesCompanion(
      nodeId: Value(nodeId),
      createdAt: Value(createdAt),
    );
  }

  factory FavoriteRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FavoriteRow(
      nodeId: serializer.fromJson<String>(json['nodeId']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'nodeId': serializer.toJson<String>(nodeId),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  FavoriteRow copyWith({String? nodeId, int? createdAt}) => FavoriteRow(
        nodeId: nodeId ?? this.nodeId,
        createdAt: createdAt ?? this.createdAt,
      );
  FavoriteRow copyWithCompanion(FavoritesCompanion data) {
    return FavoriteRow(
      nodeId: data.nodeId.present ? data.nodeId.value : this.nodeId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FavoriteRow(')
          ..write('nodeId: $nodeId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(nodeId, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FavoriteRow &&
          other.nodeId == this.nodeId &&
          other.createdAt == this.createdAt);
}

class FavoritesCompanion extends UpdateCompanion<FavoriteRow> {
  final Value<String> nodeId;
  final Value<int> createdAt;
  final Value<int> rowid;
  const FavoritesCompanion({
    this.nodeId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FavoritesCompanion.insert({
    required String nodeId,
    required int createdAt,
    this.rowid = const Value.absent(),
  })  : nodeId = Value(nodeId),
        createdAt = Value(createdAt);
  static Insertable<FavoriteRow> custom({
    Expression<String>? nodeId,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (nodeId != null) 'node_id': nodeId,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FavoritesCompanion copyWith(
      {Value<String>? nodeId, Value<int>? createdAt, Value<int>? rowid}) {
    return FavoritesCompanion(
      nodeId: nodeId ?? this.nodeId,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (nodeId.present) {
      map['node_id'] = Variable<String>(nodeId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FavoritesCompanion(')
          ..write('nodeId: $nodeId, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $HiddenNodesTable extends HiddenNodes
    with TableInfo<$HiddenNodesTable, HiddenNodeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HiddenNodesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nodeIdMeta = const VerificationMeta('nodeId');
  @override
  late final GeneratedColumn<String> nodeId = GeneratedColumn<String>(
      'node_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [nodeId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'hidden_nodes';
  @override
  VerificationContext validateIntegrity(Insertable<HiddenNodeRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('node_id')) {
      context.handle(_nodeIdMeta,
          nodeId.isAcceptableOrUnknown(data['node_id']!, _nodeIdMeta));
    } else if (isInserting) {
      context.missing(_nodeIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {nodeId};
  @override
  HiddenNodeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HiddenNodeRow(
      nodeId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}node_id'])!,
    );
  }

  @override
  $HiddenNodesTable createAlias(String alias) {
    return $HiddenNodesTable(attachedDatabase, alias);
  }
}

class HiddenNodeRow extends DataClass implements Insertable<HiddenNodeRow> {
  final String nodeId;
  const HiddenNodeRow({required this.nodeId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['node_id'] = Variable<String>(nodeId);
    return map;
  }

  HiddenNodesCompanion toCompanion(bool nullToAbsent) {
    return HiddenNodesCompanion(
      nodeId: Value(nodeId),
    );
  }

  factory HiddenNodeRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HiddenNodeRow(
      nodeId: serializer.fromJson<String>(json['nodeId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'nodeId': serializer.toJson<String>(nodeId),
    };
  }

  HiddenNodeRow copyWith({String? nodeId}) => HiddenNodeRow(
        nodeId: nodeId ?? this.nodeId,
      );
  HiddenNodeRow copyWithCompanion(HiddenNodesCompanion data) {
    return HiddenNodeRow(
      nodeId: data.nodeId.present ? data.nodeId.value : this.nodeId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HiddenNodeRow(')
          ..write('nodeId: $nodeId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => nodeId.hashCode;
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HiddenNodeRow && other.nodeId == this.nodeId);
}

class HiddenNodesCompanion extends UpdateCompanion<HiddenNodeRow> {
  final Value<String> nodeId;
  final Value<int> rowid;
  const HiddenNodesCompanion({
    this.nodeId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HiddenNodesCompanion.insert({
    required String nodeId,
    this.rowid = const Value.absent(),
  }) : nodeId = Value(nodeId);
  static Insertable<HiddenNodeRow> custom({
    Expression<String>? nodeId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (nodeId != null) 'node_id': nodeId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HiddenNodesCompanion copyWith({Value<String>? nodeId, Value<int>? rowid}) {
    return HiddenNodesCompanion(
      nodeId: nodeId ?? this.nodeId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (nodeId.present) {
      map['node_id'] = Variable<String>(nodeId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HiddenNodesCompanion(')
          ..write('nodeId: $nodeId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecentSearchEntriesTable extends RecentSearchEntries
    with TableInfo<$RecentSearchEntriesTable, RecentSearchRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecentSearchEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _queryMeta = const VerificationMeta('query');
  @override
  late final GeneratedColumn<String> query = GeneratedColumn<String>(
      'query', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _usedAtMeta = const VerificationMeta('usedAt');
  @override
  late final GeneratedColumn<int> usedAt = GeneratedColumn<int>(
      'used_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [query, usedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recent_searches';
  @override
  VerificationContext validateIntegrity(Insertable<RecentSearchRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('query')) {
      context.handle(
          _queryMeta, query.isAcceptableOrUnknown(data['query']!, _queryMeta));
    } else if (isInserting) {
      context.missing(_queryMeta);
    }
    if (data.containsKey('used_at')) {
      context.handle(_usedAtMeta,
          usedAt.isAcceptableOrUnknown(data['used_at']!, _usedAtMeta));
    } else if (isInserting) {
      context.missing(_usedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {query};
  @override
  RecentSearchRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecentSearchRow(
      query: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}query'])!,
      usedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}used_at'])!,
    );
  }

  @override
  $RecentSearchEntriesTable createAlias(String alias) {
    return $RecentSearchEntriesTable(attachedDatabase, alias);
  }
}

class RecentSearchRow extends DataClass implements Insertable<RecentSearchRow> {
  final String query;
  final int usedAt;
  const RecentSearchRow({required this.query, required this.usedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['query'] = Variable<String>(query);
    map['used_at'] = Variable<int>(usedAt);
    return map;
  }

  RecentSearchEntriesCompanion toCompanion(bool nullToAbsent) {
    return RecentSearchEntriesCompanion(
      query: Value(query),
      usedAt: Value(usedAt),
    );
  }

  factory RecentSearchRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecentSearchRow(
      query: serializer.fromJson<String>(json['query']),
      usedAt: serializer.fromJson<int>(json['usedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'query': serializer.toJson<String>(query),
      'usedAt': serializer.toJson<int>(usedAt),
    };
  }

  RecentSearchRow copyWith({String? query, int? usedAt}) => RecentSearchRow(
        query: query ?? this.query,
        usedAt: usedAt ?? this.usedAt,
      );
  RecentSearchRow copyWithCompanion(RecentSearchEntriesCompanion data) {
    return RecentSearchRow(
      query: data.query.present ? data.query.value : this.query,
      usedAt: data.usedAt.present ? data.usedAt.value : this.usedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecentSearchRow(')
          ..write('query: $query, ')
          ..write('usedAt: $usedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(query, usedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecentSearchRow &&
          other.query == this.query &&
          other.usedAt == this.usedAt);
}

class RecentSearchEntriesCompanion extends UpdateCompanion<RecentSearchRow> {
  final Value<String> query;
  final Value<int> usedAt;
  final Value<int> rowid;
  const RecentSearchEntriesCompanion({
    this.query = const Value.absent(),
    this.usedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecentSearchEntriesCompanion.insert({
    required String query,
    required int usedAt,
    this.rowid = const Value.absent(),
  })  : query = Value(query),
        usedAt = Value(usedAt);
  static Insertable<RecentSearchRow> custom({
    Expression<String>? query,
    Expression<int>? usedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (query != null) 'query': query,
      if (usedAt != null) 'used_at': usedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecentSearchEntriesCompanion copyWith(
      {Value<String>? query, Value<int>? usedAt, Value<int>? rowid}) {
    return RecentSearchEntriesCompanion(
      query: query ?? this.query,
      usedAt: usedAt ?? this.usedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (query.present) {
      map['query'] = Variable<String>(query.value);
    }
    if (usedAt.present) {
      map['used_at'] = Variable<int>(usedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecentSearchEntriesCompanion(')
          ..write('query: $query, ')
          ..write('usedAt: $usedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlaybackPositionsTable extends PlaybackPositions
    with TableInfo<$PlaybackPositionsTable, PlaybackPositionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlaybackPositionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nodeIdMeta = const VerificationMeta('nodeId');
  @override
  late final GeneratedColumn<String> nodeId = GeneratedColumn<String>(
      'node_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _positionMsMeta =
      const VerificationMeta('positionMs');
  @override
  late final GeneratedColumn<int> positionMs = GeneratedColumn<int>(
      'position_ms', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [nodeId, positionMs, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'playback_positions';
  @override
  VerificationContext validateIntegrity(
      Insertable<PlaybackPositionRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('node_id')) {
      context.handle(_nodeIdMeta,
          nodeId.isAcceptableOrUnknown(data['node_id']!, _nodeIdMeta));
    } else if (isInserting) {
      context.missing(_nodeIdMeta);
    }
    if (data.containsKey('position_ms')) {
      context.handle(
          _positionMsMeta,
          positionMs.isAcceptableOrUnknown(
              data['position_ms']!, _positionMsMeta));
    } else if (isInserting) {
      context.missing(_positionMsMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {nodeId};
  @override
  PlaybackPositionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlaybackPositionRow(
      nodeId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}node_id'])!,
      positionMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}position_ms'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $PlaybackPositionsTable createAlias(String alias) {
    return $PlaybackPositionsTable(attachedDatabase, alias);
  }
}

class PlaybackPositionRow extends DataClass
    implements Insertable<PlaybackPositionRow> {
  final String nodeId;
  final int positionMs;
  final int updatedAt;
  const PlaybackPositionRow(
      {required this.nodeId,
      required this.positionMs,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['node_id'] = Variable<String>(nodeId);
    map['position_ms'] = Variable<int>(positionMs);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  PlaybackPositionsCompanion toCompanion(bool nullToAbsent) {
    return PlaybackPositionsCompanion(
      nodeId: Value(nodeId),
      positionMs: Value(positionMs),
      updatedAt: Value(updatedAt),
    );
  }

  factory PlaybackPositionRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlaybackPositionRow(
      nodeId: serializer.fromJson<String>(json['nodeId']),
      positionMs: serializer.fromJson<int>(json['positionMs']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'nodeId': serializer.toJson<String>(nodeId),
      'positionMs': serializer.toJson<int>(positionMs),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  PlaybackPositionRow copyWith(
          {String? nodeId, int? positionMs, int? updatedAt}) =>
      PlaybackPositionRow(
        nodeId: nodeId ?? this.nodeId,
        positionMs: positionMs ?? this.positionMs,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  PlaybackPositionRow copyWithCompanion(PlaybackPositionsCompanion data) {
    return PlaybackPositionRow(
      nodeId: data.nodeId.present ? data.nodeId.value : this.nodeId,
      positionMs:
          data.positionMs.present ? data.positionMs.value : this.positionMs,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlaybackPositionRow(')
          ..write('nodeId: $nodeId, ')
          ..write('positionMs: $positionMs, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(nodeId, positionMs, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlaybackPositionRow &&
          other.nodeId == this.nodeId &&
          other.positionMs == this.positionMs &&
          other.updatedAt == this.updatedAt);
}

class PlaybackPositionsCompanion extends UpdateCompanion<PlaybackPositionRow> {
  final Value<String> nodeId;
  final Value<int> positionMs;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const PlaybackPositionsCompanion({
    this.nodeId = const Value.absent(),
    this.positionMs = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlaybackPositionsCompanion.insert({
    required String nodeId,
    required int positionMs,
    required int updatedAt,
    this.rowid = const Value.absent(),
  })  : nodeId = Value(nodeId),
        positionMs = Value(positionMs),
        updatedAt = Value(updatedAt);
  static Insertable<PlaybackPositionRow> custom({
    Expression<String>? nodeId,
    Expression<int>? positionMs,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (nodeId != null) 'node_id': nodeId,
      if (positionMs != null) 'position_ms': positionMs,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlaybackPositionsCompanion copyWith(
      {Value<String>? nodeId,
      Value<int>? positionMs,
      Value<int>? updatedAt,
      Value<int>? rowid}) {
    return PlaybackPositionsCompanion(
      nodeId: nodeId ?? this.nodeId,
      positionMs: positionMs ?? this.positionMs,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (nodeId.present) {
      map['node_id'] = Variable<String>(nodeId.value);
    }
    if (positionMs.present) {
      map['position_ms'] = Variable<int>(positionMs.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaybackPositionsCompanion(')
          ..write('nodeId: $nodeId, ')
          ..write('positionMs: $positionMs, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$OrbitDatabase extends GeneratedDatabase {
  _$OrbitDatabase(QueryExecutor e) : super(e);
  $OrbitDatabaseManager get managers => $OrbitDatabaseManager(this);
  late final $NodesTable nodes = $NodesTable(this);
  late final $FileVersionsTable fileVersions = $FileVersionsTable(this);
  late final $PartsTable parts = $PartsTable(this);
  late final $BundlesTable bundles = $BundlesTable(this);
  late final $BundleEntriesTable bundleEntries = $BundleEntriesTable(this);
  late final $OpsTable ops = $OpsTable(this);
  late final $JobsTable jobs = $JobsTable(this);
  late final $CacheBlocksTable cacheBlocks = $CacheBlocksTable(this);
  late final $SettingsTable settings = $SettingsTable(this);
  late final $ParitySetsTable paritySets = $ParitySetsTable(this);
  late final $ParityShardsTable parityShards = $ParityShardsTable(this);
  late final $NodeOcrTable nodeOcr = $NodeOcrTable(this);
  late final $NodeTagsTable nodeTags = $NodeTagsTable(this);
  late final $FavoritesTable favorites = $FavoritesTable(this);
  late final $HiddenNodesTable hiddenNodes = $HiddenNodesTable(this);
  late final $RecentSearchEntriesTable recentSearchEntries =
      $RecentSearchEntriesTable(this);
  late final $PlaybackPositionsTable playbackPositions =
      $PlaybackPositionsTable(this);
  late final Index nodesParentId = Index(
      'nodes_parent_id', 'CREATE INDEX nodes_parent_id ON nodes (parent_id)');
  late final Index nodesName =
      Index('nodes_name', 'CREATE INDEX nodes_name ON nodes (name)');
  late final Index nodesParentKindName = Index('nodes_parent_kind_name',
      'CREATE INDEX nodes_parent_kind_name ON nodes (parent_id, kind, name, id)');
  late final Index nodesKindUpdated = Index('nodes_kind_updated',
      'CREATE INDEX nodes_kind_updated ON nodes (kind, updated_physical, updated_counter, updated_device, id)');
  late final Index fileVersionsNodeCreated = Index('file_versions_node_created',
      'CREATE INDEX file_versions_node_created ON file_versions (node_id, created_physical, created_counter, created_device)');
  late final Index partsVersionNumber = Index('parts_version_number',
      'CREATE INDEX parts_version_number ON parts (version_id, part_number)');
  late final Index nodeTagsTag =
      Index('node_tags_tag', 'CREATE INDEX node_tags_tag ON node_tags (tag)');
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        nodes,
        fileVersions,
        parts,
        bundles,
        bundleEntries,
        ops,
        jobs,
        cacheBlocks,
        settings,
        paritySets,
        parityShards,
        nodeOcr,
        nodeTags,
        favorites,
        hiddenNodes,
        recentSearchEntries,
        playbackPositions,
        nodesParentId,
        nodesName,
        nodesParentKindName,
        nodesKindUpdated,
        fileVersionsNodeCreated,
        partsVersionNumber,
        nodeTagsTag
      ];
}

typedef $$NodesTableCreateCompanionBuilder = NodesCompanion Function({
  required String id,
  Value<String?> parentId,
  required String name,
  required int kind,
  required int createdPhysical,
  required int createdCounter,
  required String createdDevice,
  required int updatedPhysical,
  required int updatedCounter,
  required String updatedDevice,
  Value<int?> deletedPhysical,
  Value<int?> deletedCounter,
  Value<String?> deletedDevice,
  Value<String> ext,
  Value<int?> category,
  Value<int> rowid,
});
typedef $$NodesTableUpdateCompanionBuilder = NodesCompanion Function({
  Value<String> id,
  Value<String?> parentId,
  Value<String> name,
  Value<int> kind,
  Value<int> createdPhysical,
  Value<int> createdCounter,
  Value<String> createdDevice,
  Value<int> updatedPhysical,
  Value<int> updatedCounter,
  Value<String> updatedDevice,
  Value<int?> deletedPhysical,
  Value<int?> deletedCounter,
  Value<String?> deletedDevice,
  Value<String> ext,
  Value<int?> category,
  Value<int> rowid,
});

class $$NodesTableFilterComposer
    extends Composer<_$OrbitDatabase, $NodesTable> {
  $$NodesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get parentId => $composableBuilder(
      column: $table.parentId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get createdPhysical => $composableBuilder(
      column: $table.createdPhysical,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get createdCounter => $composableBuilder(
      column: $table.createdCounter,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get createdDevice => $composableBuilder(
      column: $table.createdDevice, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get updatedPhysical => $composableBuilder(
      column: $table.updatedPhysical,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get updatedCounter => $composableBuilder(
      column: $table.updatedCounter,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get updatedDevice => $composableBuilder(
      column: $table.updatedDevice, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get deletedPhysical => $composableBuilder(
      column: $table.deletedPhysical,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get deletedCounter => $composableBuilder(
      column: $table.deletedCounter,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deletedDevice => $composableBuilder(
      column: $table.deletedDevice, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get ext => $composableBuilder(
      column: $table.ext, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnFilters(column));
}

class $$NodesTableOrderingComposer
    extends Composer<_$OrbitDatabase, $NodesTable> {
  $$NodesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get parentId => $composableBuilder(
      column: $table.parentId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdPhysical => $composableBuilder(
      column: $table.createdPhysical,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdCounter => $composableBuilder(
      column: $table.createdCounter,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get createdDevice => $composableBuilder(
      column: $table.createdDevice,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedPhysical => $composableBuilder(
      column: $table.updatedPhysical,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedCounter => $composableBuilder(
      column: $table.updatedCounter,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get updatedDevice => $composableBuilder(
      column: $table.updatedDevice,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get deletedPhysical => $composableBuilder(
      column: $table.deletedPhysical,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get deletedCounter => $composableBuilder(
      column: $table.deletedCounter,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deletedDevice => $composableBuilder(
      column: $table.deletedDevice,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get ext => $composableBuilder(
      column: $table.ext, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnOrderings(column));
}

class $$NodesTableAnnotationComposer
    extends Composer<_$OrbitDatabase, $NodesTable> {
  $$NodesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get parentId =>
      $composableBuilder(column: $table.parentId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get createdPhysical => $composableBuilder(
      column: $table.createdPhysical, builder: (column) => column);

  GeneratedColumn<int> get createdCounter => $composableBuilder(
      column: $table.createdCounter, builder: (column) => column);

  GeneratedColumn<String> get createdDevice => $composableBuilder(
      column: $table.createdDevice, builder: (column) => column);

  GeneratedColumn<int> get updatedPhysical => $composableBuilder(
      column: $table.updatedPhysical, builder: (column) => column);

  GeneratedColumn<int> get updatedCounter => $composableBuilder(
      column: $table.updatedCounter, builder: (column) => column);

  GeneratedColumn<String> get updatedDevice => $composableBuilder(
      column: $table.updatedDevice, builder: (column) => column);

  GeneratedColumn<int> get deletedPhysical => $composableBuilder(
      column: $table.deletedPhysical, builder: (column) => column);

  GeneratedColumn<int> get deletedCounter => $composableBuilder(
      column: $table.deletedCounter, builder: (column) => column);

  GeneratedColumn<String> get deletedDevice => $composableBuilder(
      column: $table.deletedDevice, builder: (column) => column);

  GeneratedColumn<String> get ext =>
      $composableBuilder(column: $table.ext, builder: (column) => column);

  GeneratedColumn<int> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);
}

class $$NodesTableTableManager extends RootTableManager<
    _$OrbitDatabase,
    $NodesTable,
    NodeRow,
    $$NodesTableFilterComposer,
    $$NodesTableOrderingComposer,
    $$NodesTableAnnotationComposer,
    $$NodesTableCreateCompanionBuilder,
    $$NodesTableUpdateCompanionBuilder,
    (NodeRow, BaseReferences<_$OrbitDatabase, $NodesTable, NodeRow>),
    NodeRow,
    PrefetchHooks Function()> {
  $$NodesTableTableManager(_$OrbitDatabase db, $NodesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NodesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NodesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NodesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> parentId = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<int> kind = const Value.absent(),
            Value<int> createdPhysical = const Value.absent(),
            Value<int> createdCounter = const Value.absent(),
            Value<String> createdDevice = const Value.absent(),
            Value<int> updatedPhysical = const Value.absent(),
            Value<int> updatedCounter = const Value.absent(),
            Value<String> updatedDevice = const Value.absent(),
            Value<int?> deletedPhysical = const Value.absent(),
            Value<int?> deletedCounter = const Value.absent(),
            Value<String?> deletedDevice = const Value.absent(),
            Value<String> ext = const Value.absent(),
            Value<int?> category = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              NodesCompanion(
            id: id,
            parentId: parentId,
            name: name,
            kind: kind,
            createdPhysical: createdPhysical,
            createdCounter: createdCounter,
            createdDevice: createdDevice,
            updatedPhysical: updatedPhysical,
            updatedCounter: updatedCounter,
            updatedDevice: updatedDevice,
            deletedPhysical: deletedPhysical,
            deletedCounter: deletedCounter,
            deletedDevice: deletedDevice,
            ext: ext,
            category: category,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> parentId = const Value.absent(),
            required String name,
            required int kind,
            required int createdPhysical,
            required int createdCounter,
            required String createdDevice,
            required int updatedPhysical,
            required int updatedCounter,
            required String updatedDevice,
            Value<int?> deletedPhysical = const Value.absent(),
            Value<int?> deletedCounter = const Value.absent(),
            Value<String?> deletedDevice = const Value.absent(),
            Value<String> ext = const Value.absent(),
            Value<int?> category = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              NodesCompanion.insert(
            id: id,
            parentId: parentId,
            name: name,
            kind: kind,
            createdPhysical: createdPhysical,
            createdCounter: createdCounter,
            createdDevice: createdDevice,
            updatedPhysical: updatedPhysical,
            updatedCounter: updatedCounter,
            updatedDevice: updatedDevice,
            deletedPhysical: deletedPhysical,
            deletedCounter: deletedCounter,
            deletedDevice: deletedDevice,
            ext: ext,
            category: category,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$NodesTableProcessedTableManager = ProcessedTableManager<
    _$OrbitDatabase,
    $NodesTable,
    NodeRow,
    $$NodesTableFilterComposer,
    $$NodesTableOrderingComposer,
    $$NodesTableAnnotationComposer,
    $$NodesTableCreateCompanionBuilder,
    $$NodesTableUpdateCompanionBuilder,
    (NodeRow, BaseReferences<_$OrbitDatabase, $NodesTable, NodeRow>),
    NodeRow,
    PrefetchHooks Function()>;
typedef $$FileVersionsTableCreateCompanionBuilder = FileVersionsCompanion
    Function({
  required String id,
  required String nodeId,
  required int size,
  required int blockSize,
  required int partBlockCount,
  required int totalBlocks,
  required Uint8List wrappedFileKey,
  required String dedupHash,
  required int createdPhysical,
  required int createdCounter,
  required String createdDevice,
  Value<int> rowid,
});
typedef $$FileVersionsTableUpdateCompanionBuilder = FileVersionsCompanion
    Function({
  Value<String> id,
  Value<String> nodeId,
  Value<int> size,
  Value<int> blockSize,
  Value<int> partBlockCount,
  Value<int> totalBlocks,
  Value<Uint8List> wrappedFileKey,
  Value<String> dedupHash,
  Value<int> createdPhysical,
  Value<int> createdCounter,
  Value<String> createdDevice,
  Value<int> rowid,
});

class $$FileVersionsTableFilterComposer
    extends Composer<_$OrbitDatabase, $FileVersionsTable> {
  $$FileVersionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get nodeId => $composableBuilder(
      column: $table.nodeId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get size => $composableBuilder(
      column: $table.size, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get blockSize => $composableBuilder(
      column: $table.blockSize, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get partBlockCount => $composableBuilder(
      column: $table.partBlockCount,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get totalBlocks => $composableBuilder(
      column: $table.totalBlocks, builder: (column) => ColumnFilters(column));

  ColumnFilters<Uint8List> get wrappedFileKey => $composableBuilder(
      column: $table.wrappedFileKey,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get dedupHash => $composableBuilder(
      column: $table.dedupHash, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get createdPhysical => $composableBuilder(
      column: $table.createdPhysical,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get createdCounter => $composableBuilder(
      column: $table.createdCounter,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get createdDevice => $composableBuilder(
      column: $table.createdDevice, builder: (column) => ColumnFilters(column));
}

class $$FileVersionsTableOrderingComposer
    extends Composer<_$OrbitDatabase, $FileVersionsTable> {
  $$FileVersionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get nodeId => $composableBuilder(
      column: $table.nodeId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get size => $composableBuilder(
      column: $table.size, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get blockSize => $composableBuilder(
      column: $table.blockSize, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get partBlockCount => $composableBuilder(
      column: $table.partBlockCount,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get totalBlocks => $composableBuilder(
      column: $table.totalBlocks, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<Uint8List> get wrappedFileKey => $composableBuilder(
      column: $table.wrappedFileKey,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get dedupHash => $composableBuilder(
      column: $table.dedupHash, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdPhysical => $composableBuilder(
      column: $table.createdPhysical,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdCounter => $composableBuilder(
      column: $table.createdCounter,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get createdDevice => $composableBuilder(
      column: $table.createdDevice,
      builder: (column) => ColumnOrderings(column));
}

class $$FileVersionsTableAnnotationComposer
    extends Composer<_$OrbitDatabase, $FileVersionsTable> {
  $$FileVersionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nodeId =>
      $composableBuilder(column: $table.nodeId, builder: (column) => column);

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<int> get blockSize =>
      $composableBuilder(column: $table.blockSize, builder: (column) => column);

  GeneratedColumn<int> get partBlockCount => $composableBuilder(
      column: $table.partBlockCount, builder: (column) => column);

  GeneratedColumn<int> get totalBlocks => $composableBuilder(
      column: $table.totalBlocks, builder: (column) => column);

  GeneratedColumn<Uint8List> get wrappedFileKey => $composableBuilder(
      column: $table.wrappedFileKey, builder: (column) => column);

  GeneratedColumn<String> get dedupHash =>
      $composableBuilder(column: $table.dedupHash, builder: (column) => column);

  GeneratedColumn<int> get createdPhysical => $composableBuilder(
      column: $table.createdPhysical, builder: (column) => column);

  GeneratedColumn<int> get createdCounter => $composableBuilder(
      column: $table.createdCounter, builder: (column) => column);

  GeneratedColumn<String> get createdDevice => $composableBuilder(
      column: $table.createdDevice, builder: (column) => column);
}

class $$FileVersionsTableTableManager extends RootTableManager<
    _$OrbitDatabase,
    $FileVersionsTable,
    FileVersionRow,
    $$FileVersionsTableFilterComposer,
    $$FileVersionsTableOrderingComposer,
    $$FileVersionsTableAnnotationComposer,
    $$FileVersionsTableCreateCompanionBuilder,
    $$FileVersionsTableUpdateCompanionBuilder,
    (
      FileVersionRow,
      BaseReferences<_$OrbitDatabase, $FileVersionsTable, FileVersionRow>
    ),
    FileVersionRow,
    PrefetchHooks Function()> {
  $$FileVersionsTableTableManager(_$OrbitDatabase db, $FileVersionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FileVersionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FileVersionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FileVersionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> nodeId = const Value.absent(),
            Value<int> size = const Value.absent(),
            Value<int> blockSize = const Value.absent(),
            Value<int> partBlockCount = const Value.absent(),
            Value<int> totalBlocks = const Value.absent(),
            Value<Uint8List> wrappedFileKey = const Value.absent(),
            Value<String> dedupHash = const Value.absent(),
            Value<int> createdPhysical = const Value.absent(),
            Value<int> createdCounter = const Value.absent(),
            Value<String> createdDevice = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              FileVersionsCompanion(
            id: id,
            nodeId: nodeId,
            size: size,
            blockSize: blockSize,
            partBlockCount: partBlockCount,
            totalBlocks: totalBlocks,
            wrappedFileKey: wrappedFileKey,
            dedupHash: dedupHash,
            createdPhysical: createdPhysical,
            createdCounter: createdCounter,
            createdDevice: createdDevice,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String nodeId,
            required int size,
            required int blockSize,
            required int partBlockCount,
            required int totalBlocks,
            required Uint8List wrappedFileKey,
            required String dedupHash,
            required int createdPhysical,
            required int createdCounter,
            required String createdDevice,
            Value<int> rowid = const Value.absent(),
          }) =>
              FileVersionsCompanion.insert(
            id: id,
            nodeId: nodeId,
            size: size,
            blockSize: blockSize,
            partBlockCount: partBlockCount,
            totalBlocks: totalBlocks,
            wrappedFileKey: wrappedFileKey,
            dedupHash: dedupHash,
            createdPhysical: createdPhysical,
            createdCounter: createdCounter,
            createdDevice: createdDevice,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$FileVersionsTableProcessedTableManager = ProcessedTableManager<
    _$OrbitDatabase,
    $FileVersionsTable,
    FileVersionRow,
    $$FileVersionsTableFilterComposer,
    $$FileVersionsTableOrderingComposer,
    $$FileVersionsTableAnnotationComposer,
    $$FileVersionsTableCreateCompanionBuilder,
    $$FileVersionsTableUpdateCompanionBuilder,
    (
      FileVersionRow,
      BaseReferences<_$OrbitDatabase, $FileVersionsTable, FileVersionRow>
    ),
    FileVersionRow,
    PrefetchHooks Function()>;
typedef $$PartsTableCreateCompanionBuilder = PartsCompanion Function({
  required String id,
  required String versionId,
  required int partNumber,
  required String chatId,
  required int messageId,
  required String remoteFileId,
  required String remoteUniqueId,
  required int offset,
  required int size,
  required int blockCount,
  Value<String?> bundleId,
  Value<int> rowid,
});
typedef $$PartsTableUpdateCompanionBuilder = PartsCompanion Function({
  Value<String> id,
  Value<String> versionId,
  Value<int> partNumber,
  Value<String> chatId,
  Value<int> messageId,
  Value<String> remoteFileId,
  Value<String> remoteUniqueId,
  Value<int> offset,
  Value<int> size,
  Value<int> blockCount,
  Value<String?> bundleId,
  Value<int> rowid,
});

class $$PartsTableFilterComposer
    extends Composer<_$OrbitDatabase, $PartsTable> {
  $$PartsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get versionId => $composableBuilder(
      column: $table.versionId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get partNumber => $composableBuilder(
      column: $table.partNumber, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get chatId => $composableBuilder(
      column: $table.chatId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get messageId => $composableBuilder(
      column: $table.messageId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get remoteFileId => $composableBuilder(
      column: $table.remoteFileId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get remoteUniqueId => $composableBuilder(
      column: $table.remoteUniqueId,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get offset => $composableBuilder(
      column: $table.offset, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get size => $composableBuilder(
      column: $table.size, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get blockCount => $composableBuilder(
      column: $table.blockCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get bundleId => $composableBuilder(
      column: $table.bundleId, builder: (column) => ColumnFilters(column));
}

class $$PartsTableOrderingComposer
    extends Composer<_$OrbitDatabase, $PartsTable> {
  $$PartsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get versionId => $composableBuilder(
      column: $table.versionId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get partNumber => $composableBuilder(
      column: $table.partNumber, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get chatId => $composableBuilder(
      column: $table.chatId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get messageId => $composableBuilder(
      column: $table.messageId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get remoteFileId => $composableBuilder(
      column: $table.remoteFileId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get remoteUniqueId => $composableBuilder(
      column: $table.remoteUniqueId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get offset => $composableBuilder(
      column: $table.offset, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get size => $composableBuilder(
      column: $table.size, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get blockCount => $composableBuilder(
      column: $table.blockCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get bundleId => $composableBuilder(
      column: $table.bundleId, builder: (column) => ColumnOrderings(column));
}

class $$PartsTableAnnotationComposer
    extends Composer<_$OrbitDatabase, $PartsTable> {
  $$PartsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get versionId =>
      $composableBuilder(column: $table.versionId, builder: (column) => column);

  GeneratedColumn<int> get partNumber => $composableBuilder(
      column: $table.partNumber, builder: (column) => column);

  GeneratedColumn<String> get chatId =>
      $composableBuilder(column: $table.chatId, builder: (column) => column);

  GeneratedColumn<int> get messageId =>
      $composableBuilder(column: $table.messageId, builder: (column) => column);

  GeneratedColumn<String> get remoteFileId => $composableBuilder(
      column: $table.remoteFileId, builder: (column) => column);

  GeneratedColumn<String> get remoteUniqueId => $composableBuilder(
      column: $table.remoteUniqueId, builder: (column) => column);

  GeneratedColumn<int> get offset =>
      $composableBuilder(column: $table.offset, builder: (column) => column);

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<int> get blockCount => $composableBuilder(
      column: $table.blockCount, builder: (column) => column);

  GeneratedColumn<String> get bundleId =>
      $composableBuilder(column: $table.bundleId, builder: (column) => column);
}

class $$PartsTableTableManager extends RootTableManager<
    _$OrbitDatabase,
    $PartsTable,
    PartRow,
    $$PartsTableFilterComposer,
    $$PartsTableOrderingComposer,
    $$PartsTableAnnotationComposer,
    $$PartsTableCreateCompanionBuilder,
    $$PartsTableUpdateCompanionBuilder,
    (PartRow, BaseReferences<_$OrbitDatabase, $PartsTable, PartRow>),
    PartRow,
    PrefetchHooks Function()> {
  $$PartsTableTableManager(_$OrbitDatabase db, $PartsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PartsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PartsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PartsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> versionId = const Value.absent(),
            Value<int> partNumber = const Value.absent(),
            Value<String> chatId = const Value.absent(),
            Value<int> messageId = const Value.absent(),
            Value<String> remoteFileId = const Value.absent(),
            Value<String> remoteUniqueId = const Value.absent(),
            Value<int> offset = const Value.absent(),
            Value<int> size = const Value.absent(),
            Value<int> blockCount = const Value.absent(),
            Value<String?> bundleId = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PartsCompanion(
            id: id,
            versionId: versionId,
            partNumber: partNumber,
            chatId: chatId,
            messageId: messageId,
            remoteFileId: remoteFileId,
            remoteUniqueId: remoteUniqueId,
            offset: offset,
            size: size,
            blockCount: blockCount,
            bundleId: bundleId,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String versionId,
            required int partNumber,
            required String chatId,
            required int messageId,
            required String remoteFileId,
            required String remoteUniqueId,
            required int offset,
            required int size,
            required int blockCount,
            Value<String?> bundleId = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PartsCompanion.insert(
            id: id,
            versionId: versionId,
            partNumber: partNumber,
            chatId: chatId,
            messageId: messageId,
            remoteFileId: remoteFileId,
            remoteUniqueId: remoteUniqueId,
            offset: offset,
            size: size,
            blockCount: blockCount,
            bundleId: bundleId,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$PartsTableProcessedTableManager = ProcessedTableManager<
    _$OrbitDatabase,
    $PartsTable,
    PartRow,
    $$PartsTableFilterComposer,
    $$PartsTableOrderingComposer,
    $$PartsTableAnnotationComposer,
    $$PartsTableCreateCompanionBuilder,
    $$PartsTableUpdateCompanionBuilder,
    (PartRow, BaseReferences<_$OrbitDatabase, $PartsTable, PartRow>),
    PartRow,
    PrefetchHooks Function()>;
typedef $$BundlesTableCreateCompanionBuilder = BundlesCompanion Function({
  required String id,
  required int size,
  required int blockSize,
  required int totalBlocks,
  Value<int> rowid,
});
typedef $$BundlesTableUpdateCompanionBuilder = BundlesCompanion Function({
  Value<String> id,
  Value<int> size,
  Value<int> blockSize,
  Value<int> totalBlocks,
  Value<int> rowid,
});

class $$BundlesTableFilterComposer
    extends Composer<_$OrbitDatabase, $BundlesTable> {
  $$BundlesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get size => $composableBuilder(
      column: $table.size, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get blockSize => $composableBuilder(
      column: $table.blockSize, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get totalBlocks => $composableBuilder(
      column: $table.totalBlocks, builder: (column) => ColumnFilters(column));
}

class $$BundlesTableOrderingComposer
    extends Composer<_$OrbitDatabase, $BundlesTable> {
  $$BundlesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get size => $composableBuilder(
      column: $table.size, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get blockSize => $composableBuilder(
      column: $table.blockSize, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get totalBlocks => $composableBuilder(
      column: $table.totalBlocks, builder: (column) => ColumnOrderings(column));
}

class $$BundlesTableAnnotationComposer
    extends Composer<_$OrbitDatabase, $BundlesTable> {
  $$BundlesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<int> get blockSize =>
      $composableBuilder(column: $table.blockSize, builder: (column) => column);

  GeneratedColumn<int> get totalBlocks => $composableBuilder(
      column: $table.totalBlocks, builder: (column) => column);
}

class $$BundlesTableTableManager extends RootTableManager<
    _$OrbitDatabase,
    $BundlesTable,
    BundleRow,
    $$BundlesTableFilterComposer,
    $$BundlesTableOrderingComposer,
    $$BundlesTableAnnotationComposer,
    $$BundlesTableCreateCompanionBuilder,
    $$BundlesTableUpdateCompanionBuilder,
    (BundleRow, BaseReferences<_$OrbitDatabase, $BundlesTable, BundleRow>),
    BundleRow,
    PrefetchHooks Function()> {
  $$BundlesTableTableManager(_$OrbitDatabase db, $BundlesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BundlesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BundlesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BundlesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<int> size = const Value.absent(),
            Value<int> blockSize = const Value.absent(),
            Value<int> totalBlocks = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              BundlesCompanion(
            id: id,
            size: size,
            blockSize: blockSize,
            totalBlocks: totalBlocks,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required int size,
            required int blockSize,
            required int totalBlocks,
            Value<int> rowid = const Value.absent(),
          }) =>
              BundlesCompanion.insert(
            id: id,
            size: size,
            blockSize: blockSize,
            totalBlocks: totalBlocks,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$BundlesTableProcessedTableManager = ProcessedTableManager<
    _$OrbitDatabase,
    $BundlesTable,
    BundleRow,
    $$BundlesTableFilterComposer,
    $$BundlesTableOrderingComposer,
    $$BundlesTableAnnotationComposer,
    $$BundlesTableCreateCompanionBuilder,
    $$BundlesTableUpdateCompanionBuilder,
    (BundleRow, BaseReferences<_$OrbitDatabase, $BundlesTable, BundleRow>),
    BundleRow,
    PrefetchHooks Function()>;
typedef $$BundleEntriesTableCreateCompanionBuilder = BundleEntriesCompanion
    Function({
  required String versionId,
  required String bundleId,
  required int bundleOffset,
  required int length,
  Value<int> rowid,
});
typedef $$BundleEntriesTableUpdateCompanionBuilder = BundleEntriesCompanion
    Function({
  Value<String> versionId,
  Value<String> bundleId,
  Value<int> bundleOffset,
  Value<int> length,
  Value<int> rowid,
});

class $$BundleEntriesTableFilterComposer
    extends Composer<_$OrbitDatabase, $BundleEntriesTable> {
  $$BundleEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get versionId => $composableBuilder(
      column: $table.versionId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get bundleId => $composableBuilder(
      column: $table.bundleId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get bundleOffset => $composableBuilder(
      column: $table.bundleOffset, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get length => $composableBuilder(
      column: $table.length, builder: (column) => ColumnFilters(column));
}

class $$BundleEntriesTableOrderingComposer
    extends Composer<_$OrbitDatabase, $BundleEntriesTable> {
  $$BundleEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get versionId => $composableBuilder(
      column: $table.versionId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get bundleId => $composableBuilder(
      column: $table.bundleId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get bundleOffset => $composableBuilder(
      column: $table.bundleOffset,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get length => $composableBuilder(
      column: $table.length, builder: (column) => ColumnOrderings(column));
}

class $$BundleEntriesTableAnnotationComposer
    extends Composer<_$OrbitDatabase, $BundleEntriesTable> {
  $$BundleEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get versionId =>
      $composableBuilder(column: $table.versionId, builder: (column) => column);

  GeneratedColumn<String> get bundleId =>
      $composableBuilder(column: $table.bundleId, builder: (column) => column);

  GeneratedColumn<int> get bundleOffset => $composableBuilder(
      column: $table.bundleOffset, builder: (column) => column);

  GeneratedColumn<int> get length =>
      $composableBuilder(column: $table.length, builder: (column) => column);
}

class $$BundleEntriesTableTableManager extends RootTableManager<
    _$OrbitDatabase,
    $BundleEntriesTable,
    BundleEntryRow,
    $$BundleEntriesTableFilterComposer,
    $$BundleEntriesTableOrderingComposer,
    $$BundleEntriesTableAnnotationComposer,
    $$BundleEntriesTableCreateCompanionBuilder,
    $$BundleEntriesTableUpdateCompanionBuilder,
    (
      BundleEntryRow,
      BaseReferences<_$OrbitDatabase, $BundleEntriesTable, BundleEntryRow>
    ),
    BundleEntryRow,
    PrefetchHooks Function()> {
  $$BundleEntriesTableTableManager(
      _$OrbitDatabase db, $BundleEntriesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BundleEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BundleEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BundleEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> versionId = const Value.absent(),
            Value<String> bundleId = const Value.absent(),
            Value<int> bundleOffset = const Value.absent(),
            Value<int> length = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              BundleEntriesCompanion(
            versionId: versionId,
            bundleId: bundleId,
            bundleOffset: bundleOffset,
            length: length,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String versionId,
            required String bundleId,
            required int bundleOffset,
            required int length,
            Value<int> rowid = const Value.absent(),
          }) =>
              BundleEntriesCompanion.insert(
            versionId: versionId,
            bundleId: bundleId,
            bundleOffset: bundleOffset,
            length: length,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$BundleEntriesTableProcessedTableManager = ProcessedTableManager<
    _$OrbitDatabase,
    $BundleEntriesTable,
    BundleEntryRow,
    $$BundleEntriesTableFilterComposer,
    $$BundleEntriesTableOrderingComposer,
    $$BundleEntriesTableAnnotationComposer,
    $$BundleEntriesTableCreateCompanionBuilder,
    $$BundleEntriesTableUpdateCompanionBuilder,
    (
      BundleEntryRow,
      BaseReferences<_$OrbitDatabase, $BundleEntriesTable, BundleEntryRow>
    ),
    BundleEntryRow,
    PrefetchHooks Function()>;
typedef $$OpsTableCreateCompanionBuilder = OpsCompanion Function({
  required String id,
  required int physical,
  required int counter,
  required String deviceId,
  required int kind,
  required Uint8List payload,
  required int appliedAt,
  Value<int> rowid,
});
typedef $$OpsTableUpdateCompanionBuilder = OpsCompanion Function({
  Value<String> id,
  Value<int> physical,
  Value<int> counter,
  Value<String> deviceId,
  Value<int> kind,
  Value<Uint8List> payload,
  Value<int> appliedAt,
  Value<int> rowid,
});

class $$OpsTableFilterComposer extends Composer<_$OrbitDatabase, $OpsTable> {
  $$OpsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get physical => $composableBuilder(
      column: $table.physical, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get counter => $composableBuilder(
      column: $table.counter, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deviceId => $composableBuilder(
      column: $table.deviceId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<Uint8List> get payload => $composableBuilder(
      column: $table.payload, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get appliedAt => $composableBuilder(
      column: $table.appliedAt, builder: (column) => ColumnFilters(column));
}

class $$OpsTableOrderingComposer extends Composer<_$OrbitDatabase, $OpsTable> {
  $$OpsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get physical => $composableBuilder(
      column: $table.physical, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get counter => $composableBuilder(
      column: $table.counter, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deviceId => $composableBuilder(
      column: $table.deviceId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<Uint8List> get payload => $composableBuilder(
      column: $table.payload, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get appliedAt => $composableBuilder(
      column: $table.appliedAt, builder: (column) => ColumnOrderings(column));
}

class $$OpsTableAnnotationComposer
    extends Composer<_$OrbitDatabase, $OpsTable> {
  $$OpsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get physical =>
      $composableBuilder(column: $table.physical, builder: (column) => column);

  GeneratedColumn<int> get counter =>
      $composableBuilder(column: $table.counter, builder: (column) => column);

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<Uint8List> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<int> get appliedAt =>
      $composableBuilder(column: $table.appliedAt, builder: (column) => column);
}

class $$OpsTableTableManager extends RootTableManager<
    _$OrbitDatabase,
    $OpsTable,
    OpRow,
    $$OpsTableFilterComposer,
    $$OpsTableOrderingComposer,
    $$OpsTableAnnotationComposer,
    $$OpsTableCreateCompanionBuilder,
    $$OpsTableUpdateCompanionBuilder,
    (OpRow, BaseReferences<_$OrbitDatabase, $OpsTable, OpRow>),
    OpRow,
    PrefetchHooks Function()> {
  $$OpsTableTableManager(_$OrbitDatabase db, $OpsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OpsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OpsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OpsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<int> physical = const Value.absent(),
            Value<int> counter = const Value.absent(),
            Value<String> deviceId = const Value.absent(),
            Value<int> kind = const Value.absent(),
            Value<Uint8List> payload = const Value.absent(),
            Value<int> appliedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              OpsCompanion(
            id: id,
            physical: physical,
            counter: counter,
            deviceId: deviceId,
            kind: kind,
            payload: payload,
            appliedAt: appliedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required int physical,
            required int counter,
            required String deviceId,
            required int kind,
            required Uint8List payload,
            required int appliedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              OpsCompanion.insert(
            id: id,
            physical: physical,
            counter: counter,
            deviceId: deviceId,
            kind: kind,
            payload: payload,
            appliedAt: appliedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$OpsTableProcessedTableManager = ProcessedTableManager<
    _$OrbitDatabase,
    $OpsTable,
    OpRow,
    $$OpsTableFilterComposer,
    $$OpsTableOrderingComposer,
    $$OpsTableAnnotationComposer,
    $$OpsTableCreateCompanionBuilder,
    $$OpsTableUpdateCompanionBuilder,
    (OpRow, BaseReferences<_$OrbitDatabase, $OpsTable, OpRow>),
    OpRow,
    PrefetchHooks Function()>;
typedef $$JobsTableCreateCompanionBuilder = JobsCompanion Function({
  required String id,
  required String kind,
  required int state,
  required String payload,
  required int attempts,
  required int nextRunAt,
  required int createdAt,
  required int updatedAt,
  Value<int?> priority,
  Value<int?> staging,
  Value<int> rowid,
});
typedef $$JobsTableUpdateCompanionBuilder = JobsCompanion Function({
  Value<String> id,
  Value<String> kind,
  Value<int> state,
  Value<String> payload,
  Value<int> attempts,
  Value<int> nextRunAt,
  Value<int> createdAt,
  Value<int> updatedAt,
  Value<int?> priority,
  Value<int?> staging,
  Value<int> rowid,
});

class $$JobsTableFilterComposer extends Composer<_$OrbitDatabase, $JobsTable> {
  $$JobsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get state => $composableBuilder(
      column: $table.state, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get payload => $composableBuilder(
      column: $table.payload, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get attempts => $composableBuilder(
      column: $table.attempts, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get nextRunAt => $composableBuilder(
      column: $table.nextRunAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get priority => $composableBuilder(
      column: $table.priority, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get staging => $composableBuilder(
      column: $table.staging, builder: (column) => ColumnFilters(column));
}

class $$JobsTableOrderingComposer
    extends Composer<_$OrbitDatabase, $JobsTable> {
  $$JobsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get state => $composableBuilder(
      column: $table.state, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get payload => $composableBuilder(
      column: $table.payload, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get attempts => $composableBuilder(
      column: $table.attempts, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get nextRunAt => $composableBuilder(
      column: $table.nextRunAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get priority => $composableBuilder(
      column: $table.priority, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get staging => $composableBuilder(
      column: $table.staging, builder: (column) => ColumnOrderings(column));
}

class $$JobsTableAnnotationComposer
    extends Composer<_$OrbitDatabase, $JobsTable> {
  $$JobsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<int> get nextRunAt =>
      $composableBuilder(column: $table.nextRunAt, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => column);

  GeneratedColumn<int> get staging =>
      $composableBuilder(column: $table.staging, builder: (column) => column);
}

class $$JobsTableTableManager extends RootTableManager<
    _$OrbitDatabase,
    $JobsTable,
    JobRow,
    $$JobsTableFilterComposer,
    $$JobsTableOrderingComposer,
    $$JobsTableAnnotationComposer,
    $$JobsTableCreateCompanionBuilder,
    $$JobsTableUpdateCompanionBuilder,
    (JobRow, BaseReferences<_$OrbitDatabase, $JobsTable, JobRow>),
    JobRow,
    PrefetchHooks Function()> {
  $$JobsTableTableManager(_$OrbitDatabase db, $JobsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$JobsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$JobsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$JobsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> kind = const Value.absent(),
            Value<int> state = const Value.absent(),
            Value<String> payload = const Value.absent(),
            Value<int> attempts = const Value.absent(),
            Value<int> nextRunAt = const Value.absent(),
            Value<int> createdAt = const Value.absent(),
            Value<int> updatedAt = const Value.absent(),
            Value<int?> priority = const Value.absent(),
            Value<int?> staging = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              JobsCompanion(
            id: id,
            kind: kind,
            state: state,
            payload: payload,
            attempts: attempts,
            nextRunAt: nextRunAt,
            createdAt: createdAt,
            updatedAt: updatedAt,
            priority: priority,
            staging: staging,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String kind,
            required int state,
            required String payload,
            required int attempts,
            required int nextRunAt,
            required int createdAt,
            required int updatedAt,
            Value<int?> priority = const Value.absent(),
            Value<int?> staging = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              JobsCompanion.insert(
            id: id,
            kind: kind,
            state: state,
            payload: payload,
            attempts: attempts,
            nextRunAt: nextRunAt,
            createdAt: createdAt,
            updatedAt: updatedAt,
            priority: priority,
            staging: staging,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$JobsTableProcessedTableManager = ProcessedTableManager<
    _$OrbitDatabase,
    $JobsTable,
    JobRow,
    $$JobsTableFilterComposer,
    $$JobsTableOrderingComposer,
    $$JobsTableAnnotationComposer,
    $$JobsTableCreateCompanionBuilder,
    $$JobsTableUpdateCompanionBuilder,
    (JobRow, BaseReferences<_$OrbitDatabase, $JobsTable, JobRow>),
    JobRow,
    PrefetchHooks Function()>;
typedef $$CacheBlocksTableCreateCompanionBuilder = CacheBlocksCompanion
    Function({
  required String partId,
  required int blockIndex,
  required String filePath,
  required int size,
  required int lastAccessedAt,
  Value<int> rowid,
});
typedef $$CacheBlocksTableUpdateCompanionBuilder = CacheBlocksCompanion
    Function({
  Value<String> partId,
  Value<int> blockIndex,
  Value<String> filePath,
  Value<int> size,
  Value<int> lastAccessedAt,
  Value<int> rowid,
});

class $$CacheBlocksTableFilterComposer
    extends Composer<_$OrbitDatabase, $CacheBlocksTable> {
  $$CacheBlocksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get partId => $composableBuilder(
      column: $table.partId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get blockIndex => $composableBuilder(
      column: $table.blockIndex, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get filePath => $composableBuilder(
      column: $table.filePath, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get size => $composableBuilder(
      column: $table.size, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get lastAccessedAt => $composableBuilder(
      column: $table.lastAccessedAt,
      builder: (column) => ColumnFilters(column));
}

class $$CacheBlocksTableOrderingComposer
    extends Composer<_$OrbitDatabase, $CacheBlocksTable> {
  $$CacheBlocksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get partId => $composableBuilder(
      column: $table.partId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get blockIndex => $composableBuilder(
      column: $table.blockIndex, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get filePath => $composableBuilder(
      column: $table.filePath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get size => $composableBuilder(
      column: $table.size, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get lastAccessedAt => $composableBuilder(
      column: $table.lastAccessedAt,
      builder: (column) => ColumnOrderings(column));
}

class $$CacheBlocksTableAnnotationComposer
    extends Composer<_$OrbitDatabase, $CacheBlocksTable> {
  $$CacheBlocksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get partId =>
      $composableBuilder(column: $table.partId, builder: (column) => column);

  GeneratedColumn<int> get blockIndex => $composableBuilder(
      column: $table.blockIndex, builder: (column) => column);

  GeneratedColumn<String> get filePath =>
      $composableBuilder(column: $table.filePath, builder: (column) => column);

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<int> get lastAccessedAt => $composableBuilder(
      column: $table.lastAccessedAt, builder: (column) => column);
}

class $$CacheBlocksTableTableManager extends RootTableManager<
    _$OrbitDatabase,
    $CacheBlocksTable,
    CacheBlockRow,
    $$CacheBlocksTableFilterComposer,
    $$CacheBlocksTableOrderingComposer,
    $$CacheBlocksTableAnnotationComposer,
    $$CacheBlocksTableCreateCompanionBuilder,
    $$CacheBlocksTableUpdateCompanionBuilder,
    (
      CacheBlockRow,
      BaseReferences<_$OrbitDatabase, $CacheBlocksTable, CacheBlockRow>
    ),
    CacheBlockRow,
    PrefetchHooks Function()> {
  $$CacheBlocksTableTableManager(_$OrbitDatabase db, $CacheBlocksTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CacheBlocksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CacheBlocksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CacheBlocksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> partId = const Value.absent(),
            Value<int> blockIndex = const Value.absent(),
            Value<String> filePath = const Value.absent(),
            Value<int> size = const Value.absent(),
            Value<int> lastAccessedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              CacheBlocksCompanion(
            partId: partId,
            blockIndex: blockIndex,
            filePath: filePath,
            size: size,
            lastAccessedAt: lastAccessedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String partId,
            required int blockIndex,
            required String filePath,
            required int size,
            required int lastAccessedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              CacheBlocksCompanion.insert(
            partId: partId,
            blockIndex: blockIndex,
            filePath: filePath,
            size: size,
            lastAccessedAt: lastAccessedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$CacheBlocksTableProcessedTableManager = ProcessedTableManager<
    _$OrbitDatabase,
    $CacheBlocksTable,
    CacheBlockRow,
    $$CacheBlocksTableFilterComposer,
    $$CacheBlocksTableOrderingComposer,
    $$CacheBlocksTableAnnotationComposer,
    $$CacheBlocksTableCreateCompanionBuilder,
    $$CacheBlocksTableUpdateCompanionBuilder,
    (
      CacheBlockRow,
      BaseReferences<_$OrbitDatabase, $CacheBlocksTable, CacheBlockRow>
    ),
    CacheBlockRow,
    PrefetchHooks Function()>;
typedef $$SettingsTableCreateCompanionBuilder = SettingsCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$SettingsTableUpdateCompanionBuilder = SettingsCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$SettingsTableFilterComposer
    extends Composer<_$OrbitDatabase, $SettingsTable> {
  $$SettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
      column: $table.key, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnFilters(column));
}

class $$SettingsTableOrderingComposer
    extends Composer<_$OrbitDatabase, $SettingsTable> {
  $$SettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
      column: $table.key, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnOrderings(column));
}

class $$SettingsTableAnnotationComposer
    extends Composer<_$OrbitDatabase, $SettingsTable> {
  $$SettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$SettingsTableTableManager extends RootTableManager<
    _$OrbitDatabase,
    $SettingsTable,
    SettingRow,
    $$SettingsTableFilterComposer,
    $$SettingsTableOrderingComposer,
    $$SettingsTableAnnotationComposer,
    $$SettingsTableCreateCompanionBuilder,
    $$SettingsTableUpdateCompanionBuilder,
    (SettingRow, BaseReferences<_$OrbitDatabase, $SettingsTable, SettingRow>),
    SettingRow,
    PrefetchHooks Function()> {
  $$SettingsTableTableManager(_$OrbitDatabase db, $SettingsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SettingsCompanion(
            key: key,
            value: value,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) =>
              SettingsCompanion.insert(
            key: key,
            value: value,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SettingsTableProcessedTableManager = ProcessedTableManager<
    _$OrbitDatabase,
    $SettingsTable,
    SettingRow,
    $$SettingsTableFilterComposer,
    $$SettingsTableOrderingComposer,
    $$SettingsTableAnnotationComposer,
    $$SettingsTableCreateCompanionBuilder,
    $$SettingsTableUpdateCompanionBuilder,
    (SettingRow, BaseReferences<_$OrbitDatabase, $SettingsTable, SettingRow>),
    SettingRow,
    PrefetchHooks Function()>;
typedef $$ParitySetsTableCreateCompanionBuilder = ParitySetsCompanion Function({
  required String versionId,
  required int k,
  required int parityCount,
  required int shardSize,
  required int totalSize,
  Value<int> rowid,
});
typedef $$ParitySetsTableUpdateCompanionBuilder = ParitySetsCompanion Function({
  Value<String> versionId,
  Value<int> k,
  Value<int> parityCount,
  Value<int> shardSize,
  Value<int> totalSize,
  Value<int> rowid,
});

class $$ParitySetsTableFilterComposer
    extends Composer<_$OrbitDatabase, $ParitySetsTable> {
  $$ParitySetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get versionId => $composableBuilder(
      column: $table.versionId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get k => $composableBuilder(
      column: $table.k, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get parityCount => $composableBuilder(
      column: $table.parityCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get shardSize => $composableBuilder(
      column: $table.shardSize, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get totalSize => $composableBuilder(
      column: $table.totalSize, builder: (column) => ColumnFilters(column));
}

class $$ParitySetsTableOrderingComposer
    extends Composer<_$OrbitDatabase, $ParitySetsTable> {
  $$ParitySetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get versionId => $composableBuilder(
      column: $table.versionId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get k => $composableBuilder(
      column: $table.k, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get parityCount => $composableBuilder(
      column: $table.parityCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get shardSize => $composableBuilder(
      column: $table.shardSize, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get totalSize => $composableBuilder(
      column: $table.totalSize, builder: (column) => ColumnOrderings(column));
}

class $$ParitySetsTableAnnotationComposer
    extends Composer<_$OrbitDatabase, $ParitySetsTable> {
  $$ParitySetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get versionId =>
      $composableBuilder(column: $table.versionId, builder: (column) => column);

  GeneratedColumn<int> get k =>
      $composableBuilder(column: $table.k, builder: (column) => column);

  GeneratedColumn<int> get parityCount => $composableBuilder(
      column: $table.parityCount, builder: (column) => column);

  GeneratedColumn<int> get shardSize =>
      $composableBuilder(column: $table.shardSize, builder: (column) => column);

  GeneratedColumn<int> get totalSize =>
      $composableBuilder(column: $table.totalSize, builder: (column) => column);
}

class $$ParitySetsTableTableManager extends RootTableManager<
    _$OrbitDatabase,
    $ParitySetsTable,
    ParitySetRow,
    $$ParitySetsTableFilterComposer,
    $$ParitySetsTableOrderingComposer,
    $$ParitySetsTableAnnotationComposer,
    $$ParitySetsTableCreateCompanionBuilder,
    $$ParitySetsTableUpdateCompanionBuilder,
    (
      ParitySetRow,
      BaseReferences<_$OrbitDatabase, $ParitySetsTable, ParitySetRow>
    ),
    ParitySetRow,
    PrefetchHooks Function()> {
  $$ParitySetsTableTableManager(_$OrbitDatabase db, $ParitySetsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ParitySetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ParitySetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ParitySetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> versionId = const Value.absent(),
            Value<int> k = const Value.absent(),
            Value<int> parityCount = const Value.absent(),
            Value<int> shardSize = const Value.absent(),
            Value<int> totalSize = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ParitySetsCompanion(
            versionId: versionId,
            k: k,
            parityCount: parityCount,
            shardSize: shardSize,
            totalSize: totalSize,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String versionId,
            required int k,
            required int parityCount,
            required int shardSize,
            required int totalSize,
            Value<int> rowid = const Value.absent(),
          }) =>
              ParitySetsCompanion.insert(
            versionId: versionId,
            k: k,
            parityCount: parityCount,
            shardSize: shardSize,
            totalSize: totalSize,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ParitySetsTableProcessedTableManager = ProcessedTableManager<
    _$OrbitDatabase,
    $ParitySetsTable,
    ParitySetRow,
    $$ParitySetsTableFilterComposer,
    $$ParitySetsTableOrderingComposer,
    $$ParitySetsTableAnnotationComposer,
    $$ParitySetsTableCreateCompanionBuilder,
    $$ParitySetsTableUpdateCompanionBuilder,
    (
      ParitySetRow,
      BaseReferences<_$OrbitDatabase, $ParitySetsTable, ParitySetRow>
    ),
    ParitySetRow,
    PrefetchHooks Function()>;
typedef $$ParityShardsTableCreateCompanionBuilder = ParityShardsCompanion
    Function({
  required String versionId,
  required int shardIndex,
  required String path,
  Value<int> rowid,
});
typedef $$ParityShardsTableUpdateCompanionBuilder = ParityShardsCompanion
    Function({
  Value<String> versionId,
  Value<int> shardIndex,
  Value<String> path,
  Value<int> rowid,
});

class $$ParityShardsTableFilterComposer
    extends Composer<_$OrbitDatabase, $ParityShardsTable> {
  $$ParityShardsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get versionId => $composableBuilder(
      column: $table.versionId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get shardIndex => $composableBuilder(
      column: $table.shardIndex, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get path => $composableBuilder(
      column: $table.path, builder: (column) => ColumnFilters(column));
}

class $$ParityShardsTableOrderingComposer
    extends Composer<_$OrbitDatabase, $ParityShardsTable> {
  $$ParityShardsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get versionId => $composableBuilder(
      column: $table.versionId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get shardIndex => $composableBuilder(
      column: $table.shardIndex, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get path => $composableBuilder(
      column: $table.path, builder: (column) => ColumnOrderings(column));
}

class $$ParityShardsTableAnnotationComposer
    extends Composer<_$OrbitDatabase, $ParityShardsTable> {
  $$ParityShardsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get versionId =>
      $composableBuilder(column: $table.versionId, builder: (column) => column);

  GeneratedColumn<int> get shardIndex => $composableBuilder(
      column: $table.shardIndex, builder: (column) => column);

  GeneratedColumn<String> get path =>
      $composableBuilder(column: $table.path, builder: (column) => column);
}

class $$ParityShardsTableTableManager extends RootTableManager<
    _$OrbitDatabase,
    $ParityShardsTable,
    ParityShardRow,
    $$ParityShardsTableFilterComposer,
    $$ParityShardsTableOrderingComposer,
    $$ParityShardsTableAnnotationComposer,
    $$ParityShardsTableCreateCompanionBuilder,
    $$ParityShardsTableUpdateCompanionBuilder,
    (
      ParityShardRow,
      BaseReferences<_$OrbitDatabase, $ParityShardsTable, ParityShardRow>
    ),
    ParityShardRow,
    PrefetchHooks Function()> {
  $$ParityShardsTableTableManager(_$OrbitDatabase db, $ParityShardsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ParityShardsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ParityShardsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ParityShardsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> versionId = const Value.absent(),
            Value<int> shardIndex = const Value.absent(),
            Value<String> path = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ParityShardsCompanion(
            versionId: versionId,
            shardIndex: shardIndex,
            path: path,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String versionId,
            required int shardIndex,
            required String path,
            Value<int> rowid = const Value.absent(),
          }) =>
              ParityShardsCompanion.insert(
            versionId: versionId,
            shardIndex: shardIndex,
            path: path,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ParityShardsTableProcessedTableManager = ProcessedTableManager<
    _$OrbitDatabase,
    $ParityShardsTable,
    ParityShardRow,
    $$ParityShardsTableFilterComposer,
    $$ParityShardsTableOrderingComposer,
    $$ParityShardsTableAnnotationComposer,
    $$ParityShardsTableCreateCompanionBuilder,
    $$ParityShardsTableUpdateCompanionBuilder,
    (
      ParityShardRow,
      BaseReferences<_$OrbitDatabase, $ParityShardsTable, ParityShardRow>
    ),
    ParityShardRow,
    PrefetchHooks Function()>;
typedef $$NodeOcrTableCreateCompanionBuilder = NodeOcrCompanion Function({
  required String nodeId,
  Value<String?> versionId,
  required String content,
  required int updatedAt,
  Value<int> rowid,
});
typedef $$NodeOcrTableUpdateCompanionBuilder = NodeOcrCompanion Function({
  Value<String> nodeId,
  Value<String?> versionId,
  Value<String> content,
  Value<int> updatedAt,
  Value<int> rowid,
});

class $$NodeOcrTableFilterComposer
    extends Composer<_$OrbitDatabase, $NodeOcrTable> {
  $$NodeOcrTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get nodeId => $composableBuilder(
      column: $table.nodeId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get versionId => $composableBuilder(
      column: $table.versionId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get content => $composableBuilder(
      column: $table.content, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$NodeOcrTableOrderingComposer
    extends Composer<_$OrbitDatabase, $NodeOcrTable> {
  $$NodeOcrTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get nodeId => $composableBuilder(
      column: $table.nodeId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get versionId => $composableBuilder(
      column: $table.versionId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get content => $composableBuilder(
      column: $table.content, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$NodeOcrTableAnnotationComposer
    extends Composer<_$OrbitDatabase, $NodeOcrTable> {
  $$NodeOcrTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get nodeId =>
      $composableBuilder(column: $table.nodeId, builder: (column) => column);

  GeneratedColumn<String> get versionId =>
      $composableBuilder(column: $table.versionId, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$NodeOcrTableTableManager extends RootTableManager<
    _$OrbitDatabase,
    $NodeOcrTable,
    NodeOcrRow,
    $$NodeOcrTableFilterComposer,
    $$NodeOcrTableOrderingComposer,
    $$NodeOcrTableAnnotationComposer,
    $$NodeOcrTableCreateCompanionBuilder,
    $$NodeOcrTableUpdateCompanionBuilder,
    (NodeOcrRow, BaseReferences<_$OrbitDatabase, $NodeOcrTable, NodeOcrRow>),
    NodeOcrRow,
    PrefetchHooks Function()> {
  $$NodeOcrTableTableManager(_$OrbitDatabase db, $NodeOcrTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NodeOcrTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NodeOcrTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NodeOcrTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> nodeId = const Value.absent(),
            Value<String?> versionId = const Value.absent(),
            Value<String> content = const Value.absent(),
            Value<int> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              NodeOcrCompanion(
            nodeId: nodeId,
            versionId: versionId,
            content: content,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String nodeId,
            Value<String?> versionId = const Value.absent(),
            required String content,
            required int updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              NodeOcrCompanion.insert(
            nodeId: nodeId,
            versionId: versionId,
            content: content,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$NodeOcrTableProcessedTableManager = ProcessedTableManager<
    _$OrbitDatabase,
    $NodeOcrTable,
    NodeOcrRow,
    $$NodeOcrTableFilterComposer,
    $$NodeOcrTableOrderingComposer,
    $$NodeOcrTableAnnotationComposer,
    $$NodeOcrTableCreateCompanionBuilder,
    $$NodeOcrTableUpdateCompanionBuilder,
    (NodeOcrRow, BaseReferences<_$OrbitDatabase, $NodeOcrTable, NodeOcrRow>),
    NodeOcrRow,
    PrefetchHooks Function()>;
typedef $$NodeTagsTableCreateCompanionBuilder = NodeTagsCompanion Function({
  required String nodeId,
  required String tag,
  required String source,
  required int createdAt,
  Value<int> rowid,
});
typedef $$NodeTagsTableUpdateCompanionBuilder = NodeTagsCompanion Function({
  Value<String> nodeId,
  Value<String> tag,
  Value<String> source,
  Value<int> createdAt,
  Value<int> rowid,
});

class $$NodeTagsTableFilterComposer
    extends Composer<_$OrbitDatabase, $NodeTagsTable> {
  $$NodeTagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get nodeId => $composableBuilder(
      column: $table.nodeId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get tag => $composableBuilder(
      column: $table.tag, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get source => $composableBuilder(
      column: $table.source, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$NodeTagsTableOrderingComposer
    extends Composer<_$OrbitDatabase, $NodeTagsTable> {
  $$NodeTagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get nodeId => $composableBuilder(
      column: $table.nodeId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get tag => $composableBuilder(
      column: $table.tag, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get source => $composableBuilder(
      column: $table.source, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$NodeTagsTableAnnotationComposer
    extends Composer<_$OrbitDatabase, $NodeTagsTable> {
  $$NodeTagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get nodeId =>
      $composableBuilder(column: $table.nodeId, builder: (column) => column);

  GeneratedColumn<String> get tag =>
      $composableBuilder(column: $table.tag, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$NodeTagsTableTableManager extends RootTableManager<
    _$OrbitDatabase,
    $NodeTagsTable,
    NodeTagRow,
    $$NodeTagsTableFilterComposer,
    $$NodeTagsTableOrderingComposer,
    $$NodeTagsTableAnnotationComposer,
    $$NodeTagsTableCreateCompanionBuilder,
    $$NodeTagsTableUpdateCompanionBuilder,
    (NodeTagRow, BaseReferences<_$OrbitDatabase, $NodeTagsTable, NodeTagRow>),
    NodeTagRow,
    PrefetchHooks Function()> {
  $$NodeTagsTableTableManager(_$OrbitDatabase db, $NodeTagsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NodeTagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NodeTagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NodeTagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> nodeId = const Value.absent(),
            Value<String> tag = const Value.absent(),
            Value<String> source = const Value.absent(),
            Value<int> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              NodeTagsCompanion(
            nodeId: nodeId,
            tag: tag,
            source: source,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String nodeId,
            required String tag,
            required String source,
            required int createdAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              NodeTagsCompanion.insert(
            nodeId: nodeId,
            tag: tag,
            source: source,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$NodeTagsTableProcessedTableManager = ProcessedTableManager<
    _$OrbitDatabase,
    $NodeTagsTable,
    NodeTagRow,
    $$NodeTagsTableFilterComposer,
    $$NodeTagsTableOrderingComposer,
    $$NodeTagsTableAnnotationComposer,
    $$NodeTagsTableCreateCompanionBuilder,
    $$NodeTagsTableUpdateCompanionBuilder,
    (NodeTagRow, BaseReferences<_$OrbitDatabase, $NodeTagsTable, NodeTagRow>),
    NodeTagRow,
    PrefetchHooks Function()>;
typedef $$FavoritesTableCreateCompanionBuilder = FavoritesCompanion Function({
  required String nodeId,
  required int createdAt,
  Value<int> rowid,
});
typedef $$FavoritesTableUpdateCompanionBuilder = FavoritesCompanion Function({
  Value<String> nodeId,
  Value<int> createdAt,
  Value<int> rowid,
});

class $$FavoritesTableFilterComposer
    extends Composer<_$OrbitDatabase, $FavoritesTable> {
  $$FavoritesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get nodeId => $composableBuilder(
      column: $table.nodeId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$FavoritesTableOrderingComposer
    extends Composer<_$OrbitDatabase, $FavoritesTable> {
  $$FavoritesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get nodeId => $composableBuilder(
      column: $table.nodeId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$FavoritesTableAnnotationComposer
    extends Composer<_$OrbitDatabase, $FavoritesTable> {
  $$FavoritesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get nodeId =>
      $composableBuilder(column: $table.nodeId, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$FavoritesTableTableManager extends RootTableManager<
    _$OrbitDatabase,
    $FavoritesTable,
    FavoriteRow,
    $$FavoritesTableFilterComposer,
    $$FavoritesTableOrderingComposer,
    $$FavoritesTableAnnotationComposer,
    $$FavoritesTableCreateCompanionBuilder,
    $$FavoritesTableUpdateCompanionBuilder,
    (
      FavoriteRow,
      BaseReferences<_$OrbitDatabase, $FavoritesTable, FavoriteRow>
    ),
    FavoriteRow,
    PrefetchHooks Function()> {
  $$FavoritesTableTableManager(_$OrbitDatabase db, $FavoritesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FavoritesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FavoritesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FavoritesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> nodeId = const Value.absent(),
            Value<int> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              FavoritesCompanion(
            nodeId: nodeId,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String nodeId,
            required int createdAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              FavoritesCompanion.insert(
            nodeId: nodeId,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$FavoritesTableProcessedTableManager = ProcessedTableManager<
    _$OrbitDatabase,
    $FavoritesTable,
    FavoriteRow,
    $$FavoritesTableFilterComposer,
    $$FavoritesTableOrderingComposer,
    $$FavoritesTableAnnotationComposer,
    $$FavoritesTableCreateCompanionBuilder,
    $$FavoritesTableUpdateCompanionBuilder,
    (
      FavoriteRow,
      BaseReferences<_$OrbitDatabase, $FavoritesTable, FavoriteRow>
    ),
    FavoriteRow,
    PrefetchHooks Function()>;
typedef $$HiddenNodesTableCreateCompanionBuilder = HiddenNodesCompanion
    Function({
  required String nodeId,
  Value<int> rowid,
});
typedef $$HiddenNodesTableUpdateCompanionBuilder = HiddenNodesCompanion
    Function({
  Value<String> nodeId,
  Value<int> rowid,
});

class $$HiddenNodesTableFilterComposer
    extends Composer<_$OrbitDatabase, $HiddenNodesTable> {
  $$HiddenNodesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get nodeId => $composableBuilder(
      column: $table.nodeId, builder: (column) => ColumnFilters(column));
}

class $$HiddenNodesTableOrderingComposer
    extends Composer<_$OrbitDatabase, $HiddenNodesTable> {
  $$HiddenNodesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get nodeId => $composableBuilder(
      column: $table.nodeId, builder: (column) => ColumnOrderings(column));
}

class $$HiddenNodesTableAnnotationComposer
    extends Composer<_$OrbitDatabase, $HiddenNodesTable> {
  $$HiddenNodesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get nodeId =>
      $composableBuilder(column: $table.nodeId, builder: (column) => column);
}

class $$HiddenNodesTableTableManager extends RootTableManager<
    _$OrbitDatabase,
    $HiddenNodesTable,
    HiddenNodeRow,
    $$HiddenNodesTableFilterComposer,
    $$HiddenNodesTableOrderingComposer,
    $$HiddenNodesTableAnnotationComposer,
    $$HiddenNodesTableCreateCompanionBuilder,
    $$HiddenNodesTableUpdateCompanionBuilder,
    (
      HiddenNodeRow,
      BaseReferences<_$OrbitDatabase, $HiddenNodesTable, HiddenNodeRow>
    ),
    HiddenNodeRow,
    PrefetchHooks Function()> {
  $$HiddenNodesTableTableManager(_$OrbitDatabase db, $HiddenNodesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HiddenNodesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HiddenNodesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HiddenNodesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> nodeId = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              HiddenNodesCompanion(
            nodeId: nodeId,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String nodeId,
            Value<int> rowid = const Value.absent(),
          }) =>
              HiddenNodesCompanion.insert(
            nodeId: nodeId,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$HiddenNodesTableProcessedTableManager = ProcessedTableManager<
    _$OrbitDatabase,
    $HiddenNodesTable,
    HiddenNodeRow,
    $$HiddenNodesTableFilterComposer,
    $$HiddenNodesTableOrderingComposer,
    $$HiddenNodesTableAnnotationComposer,
    $$HiddenNodesTableCreateCompanionBuilder,
    $$HiddenNodesTableUpdateCompanionBuilder,
    (
      HiddenNodeRow,
      BaseReferences<_$OrbitDatabase, $HiddenNodesTable, HiddenNodeRow>
    ),
    HiddenNodeRow,
    PrefetchHooks Function()>;
typedef $$RecentSearchEntriesTableCreateCompanionBuilder
    = RecentSearchEntriesCompanion Function({
  required String query,
  required int usedAt,
  Value<int> rowid,
});
typedef $$RecentSearchEntriesTableUpdateCompanionBuilder
    = RecentSearchEntriesCompanion Function({
  Value<String> query,
  Value<int> usedAt,
  Value<int> rowid,
});

class $$RecentSearchEntriesTableFilterComposer
    extends Composer<_$OrbitDatabase, $RecentSearchEntriesTable> {
  $$RecentSearchEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get query => $composableBuilder(
      column: $table.query, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get usedAt => $composableBuilder(
      column: $table.usedAt, builder: (column) => ColumnFilters(column));
}

class $$RecentSearchEntriesTableOrderingComposer
    extends Composer<_$OrbitDatabase, $RecentSearchEntriesTable> {
  $$RecentSearchEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get query => $composableBuilder(
      column: $table.query, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get usedAt => $composableBuilder(
      column: $table.usedAt, builder: (column) => ColumnOrderings(column));
}

class $$RecentSearchEntriesTableAnnotationComposer
    extends Composer<_$OrbitDatabase, $RecentSearchEntriesTable> {
  $$RecentSearchEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get query =>
      $composableBuilder(column: $table.query, builder: (column) => column);

  GeneratedColumn<int> get usedAt =>
      $composableBuilder(column: $table.usedAt, builder: (column) => column);
}

class $$RecentSearchEntriesTableTableManager extends RootTableManager<
    _$OrbitDatabase,
    $RecentSearchEntriesTable,
    RecentSearchRow,
    $$RecentSearchEntriesTableFilterComposer,
    $$RecentSearchEntriesTableOrderingComposer,
    $$RecentSearchEntriesTableAnnotationComposer,
    $$RecentSearchEntriesTableCreateCompanionBuilder,
    $$RecentSearchEntriesTableUpdateCompanionBuilder,
    (
      RecentSearchRow,
      BaseReferences<_$OrbitDatabase, $RecentSearchEntriesTable,
          RecentSearchRow>
    ),
    RecentSearchRow,
    PrefetchHooks Function()> {
  $$RecentSearchEntriesTableTableManager(
      _$OrbitDatabase db, $RecentSearchEntriesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecentSearchEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecentSearchEntriesTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecentSearchEntriesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> query = const Value.absent(),
            Value<int> usedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              RecentSearchEntriesCompanion(
            query: query,
            usedAt: usedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String query,
            required int usedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              RecentSearchEntriesCompanion.insert(
            query: query,
            usedAt: usedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$RecentSearchEntriesTableProcessedTableManager = ProcessedTableManager<
    _$OrbitDatabase,
    $RecentSearchEntriesTable,
    RecentSearchRow,
    $$RecentSearchEntriesTableFilterComposer,
    $$RecentSearchEntriesTableOrderingComposer,
    $$RecentSearchEntriesTableAnnotationComposer,
    $$RecentSearchEntriesTableCreateCompanionBuilder,
    $$RecentSearchEntriesTableUpdateCompanionBuilder,
    (
      RecentSearchRow,
      BaseReferences<_$OrbitDatabase, $RecentSearchEntriesTable,
          RecentSearchRow>
    ),
    RecentSearchRow,
    PrefetchHooks Function()>;
typedef $$PlaybackPositionsTableCreateCompanionBuilder
    = PlaybackPositionsCompanion Function({
  required String nodeId,
  required int positionMs,
  required int updatedAt,
  Value<int> rowid,
});
typedef $$PlaybackPositionsTableUpdateCompanionBuilder
    = PlaybackPositionsCompanion Function({
  Value<String> nodeId,
  Value<int> positionMs,
  Value<int> updatedAt,
  Value<int> rowid,
});

class $$PlaybackPositionsTableFilterComposer
    extends Composer<_$OrbitDatabase, $PlaybackPositionsTable> {
  $$PlaybackPositionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get nodeId => $composableBuilder(
      column: $table.nodeId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get positionMs => $composableBuilder(
      column: $table.positionMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$PlaybackPositionsTableOrderingComposer
    extends Composer<_$OrbitDatabase, $PlaybackPositionsTable> {
  $$PlaybackPositionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get nodeId => $composableBuilder(
      column: $table.nodeId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get positionMs => $composableBuilder(
      column: $table.positionMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$PlaybackPositionsTableAnnotationComposer
    extends Composer<_$OrbitDatabase, $PlaybackPositionsTable> {
  $$PlaybackPositionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get nodeId =>
      $composableBuilder(column: $table.nodeId, builder: (column) => column);

  GeneratedColumn<int> get positionMs => $composableBuilder(
      column: $table.positionMs, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PlaybackPositionsTableTableManager extends RootTableManager<
    _$OrbitDatabase,
    $PlaybackPositionsTable,
    PlaybackPositionRow,
    $$PlaybackPositionsTableFilterComposer,
    $$PlaybackPositionsTableOrderingComposer,
    $$PlaybackPositionsTableAnnotationComposer,
    $$PlaybackPositionsTableCreateCompanionBuilder,
    $$PlaybackPositionsTableUpdateCompanionBuilder,
    (
      PlaybackPositionRow,
      BaseReferences<_$OrbitDatabase, $PlaybackPositionsTable,
          PlaybackPositionRow>
    ),
    PlaybackPositionRow,
    PrefetchHooks Function()> {
  $$PlaybackPositionsTableTableManager(
      _$OrbitDatabase db, $PlaybackPositionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlaybackPositionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlaybackPositionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlaybackPositionsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> nodeId = const Value.absent(),
            Value<int> positionMs = const Value.absent(),
            Value<int> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PlaybackPositionsCompanion(
            nodeId: nodeId,
            positionMs: positionMs,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String nodeId,
            required int positionMs,
            required int updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              PlaybackPositionsCompanion.insert(
            nodeId: nodeId,
            positionMs: positionMs,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$PlaybackPositionsTableProcessedTableManager = ProcessedTableManager<
    _$OrbitDatabase,
    $PlaybackPositionsTable,
    PlaybackPositionRow,
    $$PlaybackPositionsTableFilterComposer,
    $$PlaybackPositionsTableOrderingComposer,
    $$PlaybackPositionsTableAnnotationComposer,
    $$PlaybackPositionsTableCreateCompanionBuilder,
    $$PlaybackPositionsTableUpdateCompanionBuilder,
    (
      PlaybackPositionRow,
      BaseReferences<_$OrbitDatabase, $PlaybackPositionsTable,
          PlaybackPositionRow>
    ),
    PlaybackPositionRow,
    PrefetchHooks Function()>;

class $OrbitDatabaseManager {
  final _$OrbitDatabase _db;
  $OrbitDatabaseManager(this._db);
  $$NodesTableTableManager get nodes =>
      $$NodesTableTableManager(_db, _db.nodes);
  $$FileVersionsTableTableManager get fileVersions =>
      $$FileVersionsTableTableManager(_db, _db.fileVersions);
  $$PartsTableTableManager get parts =>
      $$PartsTableTableManager(_db, _db.parts);
  $$BundlesTableTableManager get bundles =>
      $$BundlesTableTableManager(_db, _db.bundles);
  $$BundleEntriesTableTableManager get bundleEntries =>
      $$BundleEntriesTableTableManager(_db, _db.bundleEntries);
  $$OpsTableTableManager get ops => $$OpsTableTableManager(_db, _db.ops);
  $$JobsTableTableManager get jobs => $$JobsTableTableManager(_db, _db.jobs);
  $$CacheBlocksTableTableManager get cacheBlocks =>
      $$CacheBlocksTableTableManager(_db, _db.cacheBlocks);
  $$SettingsTableTableManager get settings =>
      $$SettingsTableTableManager(_db, _db.settings);
  $$ParitySetsTableTableManager get paritySets =>
      $$ParitySetsTableTableManager(_db, _db.paritySets);
  $$ParityShardsTableTableManager get parityShards =>
      $$ParityShardsTableTableManager(_db, _db.parityShards);
  $$NodeOcrTableTableManager get nodeOcr =>
      $$NodeOcrTableTableManager(_db, _db.nodeOcr);
  $$NodeTagsTableTableManager get nodeTags =>
      $$NodeTagsTableTableManager(_db, _db.nodeTags);
  $$FavoritesTableTableManager get favorites =>
      $$FavoritesTableTableManager(_db, _db.favorites);
  $$HiddenNodesTableTableManager get hiddenNodes =>
      $$HiddenNodesTableTableManager(_db, _db.hiddenNodes);
  $$RecentSearchEntriesTableTableManager get recentSearchEntries =>
      $$RecentSearchEntriesTableTableManager(_db, _db.recentSearchEntries);
  $$PlaybackPositionsTableTableManager get playbackPositions =>
      $$PlaybackPositionsTableTableManager(_db, _db.playbackPositions);
}
