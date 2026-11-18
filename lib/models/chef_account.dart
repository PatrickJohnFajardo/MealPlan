class ChefAccount {
  final String id;
  final String name;
  final String phone;
  final String pin;
  final String password;
  final bool isAdmin;
  final bool isActive;

  const ChefAccount({
    required this.id,
    required this.name,
    this.phone = '',
    required this.pin,
    this.password = '',
    this.isAdmin = false,
    this.isActive = true,
  });

  static const chef1 = ChefAccount(
    id: 'chef_1',
    name: 'VIP Scale',
    phone: '9150411673',
    pin: '1111',
    password: '',
    isAdmin: true,
    isActive: true,
  );

  static const chef2 = ChefAccount(
    id: 'chef_2',
    name: 'Jen',
    phone: '9072285409',
    pin: '2222',
    password: '',
    isAdmin: false,
    isActive: true,
  );

  static const chef3 = ChefAccount(
    id: 'chef_3',
    name: 'CHEF 3',
    phone: '9111111111',
    pin: '1111',
    password: '',
    isAdmin: false,
    isActive: true,
  );

  static const List<ChefAccount> defaultChefs = [chef1, chef2, chef3];

  /// Normalizes a Philippine mobile number by stripping non-digits,
  /// leading country code (63), and leading zeros.
  static String normalizePhone(String rawPhone) {
    String normalized = rawPhone.replaceAll(RegExp(r'\D'), '');
    if (normalized.startsWith('63')) {
      normalized = normalized.substring(2);
    }
    while (normalized.startsWith('0')) {
      normalized = normalized.substring(1);
    }
    return normalized;
  }

  /// Checks whether [rawPhone] conflicts with any chef in [existingChefs],
  /// optionally excluding [excludeChefId] when editing an existing chef.
  static bool isDuplicatePhone(
    String rawPhone,
    Iterable<ChefAccount> existingChefs, {
    String? excludeChefId,
  }) {
    final target = normalizePhone(rawPhone);
    if (target.isEmpty) return false;
    for (final chef in existingChefs) {
      if (excludeChefId != null && chef.id == excludeChefId) continue;
      if (normalizePhone(chef.phone) == target) {
        return true;
      }
    }
    return false;
  }

  /// Returns an error message if this chef account is not allowed to log in,
  /// or null if the chef is active and eligible to proceed to PIN verification.
  String? validateLoginEligibility() {
    if (!isActive) {
      return 'This chef account has been deactivated. Please contact the administrator.';
    }
    return null;
  }

  ChefAccount copyWith({
    String? id,
    String? name,
    String? phone,
    String? pin,
    String? password,
    bool? isAdmin,
    bool? isActive,
  }) {
    return ChefAccount(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      pin: pin ?? this.pin,
      password: password ?? this.password,
      isAdmin: isAdmin ?? this.isAdmin,
      isActive: isActive ?? this.isActive,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'pin': pin,
      'password': password,
      'isAdmin': isAdmin,
      'isActive': isActive,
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
      isAdmin: data['isAdmin'] as bool? ?? (resolvedId == 'chef_1'),
      isActive: data['isActive'] as bool? ?? true,
    );
  }
}
