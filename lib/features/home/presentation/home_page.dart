// lib/features/home/presentation/home_page.dart
import 'package:flutter/material.dart';

import '../../garmin/presentation/garmin_debug_page.dart';
import '../../story/presentation/story_setup_page.dart';
import '../../advice/presentation/running_advice_page.dart';
import '../../advice/presentation/running_advice_sim_page.dart'; // ★ 테스트용 시뮬레이터 페이지
import '../../profile/presentation/profile_page.dart'; // ★ 프로필

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  void _openGarminPage(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const GarminDebugPage()));
  }

  void _openStoryPage(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const StorySetupPage()));
  }

  void _openAdvicePage(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const RunningAdvicePage()));
  }

  void _openAdviceSimPage(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const RunningAdviceSimPage()));
  }

  void _openProfilePage(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const ProfilePage()));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('러닝 코치 홈'), centerTitle: true),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _HomeNavCard(
              icon: Icons.person_outline,
              title: '프로필 설정',
              description: '이름 / 나이를 저장하고 러닝 분석 정확도 향상',
              color: Colors.orange.withOpacity(0.15),
              iconColor: Colors.orange,
              onTap: () => _openProfilePage(context),
            ),
            const SizedBox(height: 16),

            _HomeNavCard(
              icon: Icons.watch_outlined,
              title: '가민 러닝',
              description: '가민 연결, 심박/속도 확인',
              color: Colors.blueAccent.withOpacity(0.15),
              iconColor: Colors.blueAccent,
              onTap: () => _openGarminPage(context),
            ),
            const SizedBox(height: 16),

            _HomeNavCard(
              icon: Icons.menu_book_outlined,
              title: '스토리 생성',
              description: '러닝 테마와 서사를 만들고 모험을 설계',
              color: Colors.deepPurple.withOpacity(0.12),
              iconColor: Colors.deepPurple,
              onTap: () => _openStoryPage(context),
            ),
            const SizedBox(height: 16),

            _HomeNavCard(
              icon: Icons.record_voice_over_outlined,
              title: '조언 받기',
              description: '가민 심박/거리/FSM 기반 실전 러닝 조언',
              color: Colors.teal.withOpacity(0.12),
              iconColor: Colors.teal,
              onTap: () => _openAdvicePage(context),
            ),
            const SizedBox(height: 16),

            _HomeNavCard(
              icon: Icons.science_outlined,
              title: '조언 시뮬레이터 (5km)',
              description: '내부 심박/거리 시뮬레이션으로 LLM 조언 테스트',
              color: Colors.green.withOpacity(0.12),
              iconColor: Colors.green,
              onTap: () => _openAdviceSimPage(context),
            ),

            const Spacer(),
            Text(
              '오늘 러닝을 어떻게 설계할지 선택해보세요.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withOpacity(0.6),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _HomeNavCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final Color color;
  final Color iconColor;
  final VoidCallback onTap;

  const _HomeNavCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Ink(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 28, color: iconColor),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withOpacity(0.7),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}
