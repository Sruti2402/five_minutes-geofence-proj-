class AttendanceModel {
  final String date;
  final String checkIn;
  final String checkOut;
  final String hours;
  final String status;

  AttendanceModel({
    required this.date,
    required this.checkIn,
    required this.checkOut,
    required this.hours,
    required this.status,
  });

  factory AttendanceModel.fromJson(Map<String, dynamic> json) {
    return AttendanceModel(
      date: json['date'] ?? '',
      checkIn: json['check_in'] ?? '',
      checkOut: json['check_out'] ?? '',
      hours: json['hours'] ?? '',
      status: json['status'] ?? '',
    );
  }
}