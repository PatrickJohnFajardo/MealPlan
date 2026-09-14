class ChefAccount {
  final String id;
  final String name;
  final String pin;

  const ChefAccount({
    required this.id,
    required this.name,
    required this.pin,
  });

  static const chef1 = ChefAccount(id: 'chef_1', name: 'CHEF 1', pin: '1111');
  static const chef2 = ChefAccount(id: 'chef_2', name: 'CHEF 2', pin: '2222');

  static const List<ChefAccount> defaultChefs = [chef1, chef2];
}
