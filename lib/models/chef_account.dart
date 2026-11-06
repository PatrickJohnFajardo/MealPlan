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
    name: 'VIP Scale',
    phone: '9150411673',
    pin: '1111',
    password: '',
  );

  static const chef2 = ChefAccount(
    id: 'chef_2',
    name: 'Jen',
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
    final resolvedId = docId ?? data['id'] ?? '';
    String resolvedName = data['name'] ?? '';
    if (resolvedName.toUpperCase() == 'CHEF 1' ||
        (resolvedId == 'chef_1' && resolvedName.isEmpty)) {
      resolvedName = chef1.name;
    } else if (resolvedName.toUpperCase() == 'CHEF 2' ||
        (resolvedId == 'chef_2' && resolvedName.isEmpty)) {
      resolvedName = chef2.name;
    }
    return ChefAccount(
      id: resolvedId,
      name: resolvedName,
      phone: data['phone']?.toString() ?? '',
      pin: data['pin']?.toString() ?? '1111',
      password: data['password']?.toString() ?? '',
    );
  }
}
