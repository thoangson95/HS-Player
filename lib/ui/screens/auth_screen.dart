import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/auth_provider.dart';
import '../../providers/providers.dart';
import '../../core/constants/app_colors.dart';
import '../widgets/common/toast.dart';
import 'link_tv_screen.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  bool _isLoading = false;

  void _signInWithGoogle() async {
    setState(() => _isLoading = true);
    
    try {
      final userCred = await ref.read(authServiceProvider).signInWithGoogle();
      setState(() => _isLoading = false);

      if (userCred != null) {
        if (mounted) context.showToast('Đăng nhập thành công!');
        // Force sync history right after login
        try {
          final count = await ref.read(historyProvider.notifier).syncWithCloud();
          if (mounted) context.showToast('Đã tải $count phim từ Cloud');
        } catch (e) {
          if (mounted) context.showToast('Lỗi đồng bộ lịch sử: $e', isError: true);
        }
        if (mounted && Navigator.canPop(context)) {
          Navigator.pop(context);
        }
      } else {
        if (mounted) context.showToast('Đăng nhập thất bại hoặc đã hủy.', isError: true);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        context.showToast('Thiết bị không hỗ trợ Google Services. Vui lòng dùng "Đăng nhập bằng mã TV"', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(currentUserProvider);
    final linkedUid = ref.watch(linkedUidProvider);

    if (currentUser != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Hồ sơ'), backgroundColor: Colors.transparent, elevation: 0),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 50,
                  backgroundImage: currentUser.photoURL != null ? NetworkImage(currentUser.photoURL!) : null,
                  child: currentUser.photoURL == null ? const Icon(Icons.person, size: 50) : null,
                ),
                const SizedBox(height: 24),
                Text(
                  currentUser.displayName ?? 'Người dùng',
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  currentUser.email ?? '',
                  style: const TextStyle(fontSize: 16, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 48),
                ElevatedButton.icon(
                  onPressed: () {
                    ref.read(authServiceProvider).signOut();
                    context.showToast('Đã đăng xuất');
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text('Đăng xuất'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (linkedUid != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Hồ sơ TV'), backgroundColor: Colors.transparent, elevation: 0),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircleAvatar(
                  radius: 50,
                  backgroundColor: AppColors.surfaceHighlight,
                  child: Icon(Icons.tv, size: 50, color: AppColors.accent),
                ),
                const SizedBox(height: 24),
                const Text(
                  'TV đã được ghép nối',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tài khoản đang liên kết với điện thoại\nUID: ${linkedUid.substring(0, 5)}...',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 48),
                ElevatedButton.icon(
                  onPressed: () {
                    ref.read(linkedUidProvider.notifier).clearLinkedUid();
                    context.showToast('Đã hủy ghép nối');
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text('Hủy ghép nối'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Đăng nhập / Đăng ký'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.account_circle, size: 100, color: AppColors.accent),
              const SizedBox(height: 24),
              const Text(
                'Đăng nhập để đồng bộ lịch sử xem phim trên mọi thiết bị của bạn.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 48),
              _isLoading
                  ? const CircularProgressIndicator(color: AppColors.accent)
                  : ElevatedButton.icon(
                      onPressed: _signInWithGoogle,
                      icon: const Icon(Icons.g_mobiledata, size: 32),
                      label: const Text('Tiếp tục với Google'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(context, MaterialPageRoute(builder: (context) => const LinkTvScreen()));
                },
                icon: const Icon(Icons.tv, size: 24),
                label: const Text('Đăng nhập bằng mã TV (Cho Máy Chiếu)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.surfaceHighlight,
                  foregroundColor: AppColors.textPrimary,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
