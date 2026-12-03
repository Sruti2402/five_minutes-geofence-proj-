class EmployeeModel {
  final int id;
  final String name;
  final String email;
  final String phone;
  final String department;
  final String position;
  final String location;
  final int attendance;
  final int projects;

  EmployeeModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.department,
    required this.position,
    required this.location,
    required this.attendance,
    required this.projects,
  });

  factory EmployeeModel.fromJson(Map<String, dynamic> json) {
    return EmployeeModel(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      phone: json['phone'] ?? '',
      department: json['department'] ?? '',
      position: json['position'] ?? '',
      location: json['location'] ?? '',
      attendance: json['attendance'] ?? 0,
      projects: json['projects'] ?? 0,
    );
  }
}