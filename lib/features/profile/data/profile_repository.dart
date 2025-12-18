// lib/features/profile/data/profile_repository.dart
import 'package:shared_preferences/shared_preferences.dart';

/// 프로필 데이터 구조 (이름 + 선택적 나이)
class BasicProfile {
  final String name;
  final int? age;

  BasicProfile({required this.name, this.age});
}

class ProfileRepository {
  static const _keyName = 'profile_name';
  static const _keyAge = 'profile_age';

  Future<void> saveProfile(BasicProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyName, profile.name);
    if (profile.age != null) {
      await prefs.setInt(_keyAge, profile.age!);
    } else {
      await prefs.remove(_keyAge);
    }
  }

  Future<BasicProfile?> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_keyName);
    final age = prefs.getInt(_keyAge);

    if (name == null || name.trim().isEmpty) {
      return null;
    }
    return BasicProfile(name: name, age: age);
  }
}
