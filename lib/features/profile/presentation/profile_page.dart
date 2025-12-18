// lib/features/profile/presentation/profile_page.dart

import 'package:flutter/material.dart';

import '../data/profile_repository.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  final _repo = ProfileRepository();

  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final profile = await _repo.loadProfile();

    if (!mounted) return;

    if (profile != null) {
      _nameController.text = profile.name;
      if (profile.age != null) {
        _ageController.text = profile.age.toString();
      }
    }

    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final name = _nameController.text.trim();
      final ageText = _ageController.text.trim();
      final age = ageText.isEmpty ? null : int.tryParse(ageText);

      final profile = BasicProfile(name: name, age: age);
      await _repo.saveProfile(profile);

      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('프로필이 저장되었습니다.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('프로필 저장 중 오류가 발생했습니다: $e')));
    } finally {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('프로필 설정')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    // 이름
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: '이름',
                        border: OutlineInputBorder(),
                      ),
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return '이름을 입력해 주세요.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // 나이 (선택)
                    TextFormField(
                      controller: _ageController,
                      decoration: const InputDecoration(
                        labelText: '나이 (선택)',
                        border: OutlineInputBorder(),
                        hintText: '예: 29',
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        final text = value?.trim() ?? '';
                        if (text.isEmpty) {
                          return null; // 선택값
                        }
                        final parsed = int.tryParse(text);
                        if (parsed == null || parsed <= 0 || parsed > 120) {
                          return '유효한 나이를 입력해 주세요.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),

                    // (선택) HRmax 정보 안내
                    if (_ageController.text.trim().isNotEmpty)
                      Builder(
                        builder: (context) {
                          final age = int.tryParse(_ageController.text.trim());
                          if (age == null || age <= 0) {
                            return const SizedBox.shrink();
                          }
                          final hrMax = (208 - 0.7 * age)
                              .round(); // FSM에서 쓰는 공식과 동일
                          return Text(
                            '참고용 최대심박(HRmax) ≈ $hrMax bpm',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.grey[600],
                            ),
                          );
                        },
                      ),
                    const SizedBox(height: 24),

                    // 저장 버튼
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _isSaving ? null : _saveProfile,
                        icon: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(_isSaving ? '저장 중...' : '프로필 저장'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
