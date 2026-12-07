class BodyMeasurement {
  final int? id;
  final int profileId;
  final int monthNumber; // 0 = «До»
  final double? weight;
  final double? neck;
  final double? chest;
  final double? waist;
  final double? hips;
  final double? armLeft;
  final double? armRight;
  final double? thighLeft;
  final double? thighRight;
  final double? calfLeft;
  final double? calfRight;
  final DateTime createdAt;

  const BodyMeasurement({
    this.id,
    required this.profileId,
    required this.monthNumber,
    this.weight,
    this.neck,
    this.chest,
    this.waist,
    this.hips,
    this.armLeft,
    this.armRight,
    this.thighLeft,
    this.thighRight,
    this.calfLeft,
    this.calfRight,
    required this.createdAt,
  });

  factory BodyMeasurement.fromMap(Map<String, dynamic> map) {
    return BodyMeasurement(
      id: map['id'] as int?,
      profileId: map['profile_id'] as int,
      monthNumber: map['month_number'] as int,
      weight: (map['weight'] as num?)?.toDouble(),
      neck: (map['neck'] as num?)?.toDouble(),
      chest: (map['chest'] as num?)?.toDouble(),
      waist: (map['waist'] as num?)?.toDouble(),
      hips: (map['hips'] as num?)?.toDouble(),
      armLeft: (map['arm_left'] as num?)?.toDouble(),
      armRight: (map['arm_right'] as num?)?.toDouble(),
      thighLeft: (map['thigh_left'] as num?)?.toDouble(),
      thighRight: (map['thigh_right'] as num?)?.toDouble(),
      calfLeft: (map['calf_left'] as num?)?.toDouble(),
      calfRight: (map['calf_right'] as num?)?.toDouble(),
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'profile_id': profileId,
      'month_number': monthNumber,
      'weight': weight,
      'neck': neck,
      'chest': chest,
      'waist': waist,
      'hips': hips,
      'arm_left': armLeft,
      'arm_right': armRight,
      'thigh_left': thighLeft,
      'thigh_right': thighRight,
      'calf_left': calfLeft,
      'calf_right': calfRight,
      'created_at': createdAt.toIso8601String(),
    };
  }
}
