class ChefAccount {
  final String id;
  final String name;
  final String phone;
  final String pin;
  final String password;

  const ChefAccount({
    required this.id,
    required this.name,
    this.phone = '',
    required this.pin,
    this.password = '',
  });

  static const chef1 = ChefAccount(
    id: 'chef_1',
    name: 'CHEF 1',
    phone: '9150411673',
    pin: '1111',
    password: '',
  );

  static const chef2 = ChefAccount(
    id: 'chef_2',
    name: 'CHEF 2',
    phone: '9072285409',
    pin: '2222',
    password: '',
  );

  static const chef3 = ChefAccount(
    id: 'chef_3',
    name: 'CHEF 3',
    phone: '9111111111',
    pin: '1111',
    password: '',
  );

  static const List<ChefAccount> defaultChefs = [chef1, chef2, chef3];

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'pin': pin,
      'password': password,
    };
  }

  factory ChefAccount.fromFirestore(Map<String, dynamic> data, [String? docId]) {
    return ChefAccount(
      id: docId ?? data['id'] ?? '',
      name: data['name'] ?? '',
      phone: data['phone']?.toString() ?? '',
      pin: data['pin']?.toString() ?? '1111',
      password: data['password']?.toString() ?? '',
    );
  }
}
