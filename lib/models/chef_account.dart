class ChefAccount {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String pin;
  final String password;
  final bool isAdmin;
  final bool isActive;
  final String householdId;
  final String householdName;
  final String role; // 'admin' | 'chef' | 'helper' | 'voter'
  final bool pushNotificationsEnabled;
  final String firebaseUid;

  const ChefAccount({
    required this.id,
    required this.name,
    this.email = '',
    this.phone = '',
    required this.pin,
    this.password = '',
    this.isAdmin = false,
    this.isActive = true,
    this.householdId = 'dish_family',
    this.householdName = 'Dish Family',
    this.role = 'chef',
    this.pushNotificationsEnabled = true,
    this.firebaseUid = '',
  });

  /// True for Kitchen Chefs and Administrators.
  bool get isChefOrAdmin =>
      isAdmin || role == 'admin' || role == 'chef';

  /// True for Kitchen Helpers (can manage Pantry & Market List and view Kitchen Queue).
  bool get isHelper => role == 'helper';

  /// True for any Merchant / Kitchen staff (`admin`, `chef`, or `helper`).
  bool get isKitchenStaff => isChefOrAdmin || isHelper;

  /// True for standard food-requesting / voting Users.
  bool get isVoter => !isKitchenStaff;

  /// Human-readable badge label for Profile and headers.
  String get roleDisplayLabel {
    if (isAdmin || role == 'admin') return 'Admin';
    if (role == 'chef') return 'Chef';
    if (role == 'helper') return 'Helper';
    return 'User';
  }

  /// Short 2-character badge label (e.g. "CHEF 3" -> "C3", "VIP Scale" -> "VS").
  String get initials {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'U';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return trimmed.length >= 2
        ? trimmed.substring(0, 2).toUpperCase()
        : trimmed[0].toUpperCase();
  }

  static const chef1 = ChefAccount(
    id: 'chef_1',
    name: 'VIP Scale',
    phone: '9150411673',
    pin: '1111',
    password: '',
    isAdmin: true,
    isActive: true,
    role: 'admin',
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
    String? email,
    String? phone,
    String? pin,
    String? password,
    bool? isAdmin,
    bool? isActive,
    String? householdId,
    String? householdName,
    String? role,
    bool? pushNotificationsEnabled,
    String? firebaseUid,
  }) {
    return ChefAccount(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      pin: pin ?? this.pin,
      password: password ?? this.password,
      isAdmin: isAdmin ?? this.isAdmin,
      isActive: isActive ?? this.isActive,
      householdId: householdId ?? this.householdId,
      householdName: householdName ?? this.householdName,
      role: role ?? this.role,
      pushNotificationsEnabled:
          pushNotificationsEnabled ?? this.pushNotificationsEnabled,
      firebaseUid: firebaseUid ?? this.firebaseUid,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'name': name,
      if (email.isNotEmpty) 'email': email.trim().toLowerCase(),
      'phone': phone,
      'pin': pin,
      'password': password,
      'isAdmin': isAdmin,
      'isActive': isActive,
      'householdId': householdId,
      'householdName': householdName,
      'role': isAdmin ? 'admin' : role,
      'pushNotificationsEnabled': pushNotificationsEnabled,
      if (firebaseUid.isNotEmpty) 'firebaseUid': firebaseUid,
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
    final resolvedIsAdmin = data['isAdmin'] as bool? ?? (resolvedId == 'chef_1');
    return ChefAccount(
      id: resolvedId,
      name: resolvedName,
      email: (data['email'] as String?)?.trim().toLowerCase() ?? '',
      phone: data['phone']?.toString() ?? '',
      pin: data['pin']?.toString() ?? '1111',
      password: data['password']?.toString() ?? '',
      isAdmin: resolvedIsAdmin,
      isActive: data['isActive'] as bool? ?? true,
      householdId: (data['householdId'] as String?) ?? 'dish_family',
      householdName: (data['householdName'] as String?) ?? 'Dish Family',
      role: (data['role'] as String?) ?? (resolvedIsAdmin ? 'admin' : 'chef'),
      pushNotificationsEnabled:
          data['pushNotificationsEnabled'] as bool? ?? true,
      firebaseUid: (data['firebaseUid'] as String?) ?? '',
    );
  }
}
