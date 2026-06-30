import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/providers.dart';
import '../../providers/auth_provider.dart';
import '../../core/constants/app_colors.dart';
import '../widgets/common/toast.dart';
import 'dart:async';

class LinkTvScreen extends ConsumerStatefulWidget {
  const LinkTvScreen({super.key});

  @override
  ConsumerState<LinkTvScreen> createState() => _LinkTvScreenState();
}

class _LinkTvScreenState extends ConsumerState<LinkTvScreen> {
  String? _pairingCode;
  bool _isLoading = true;
  StreamSubscription? _subscription;

  @override
  void initState() {
    super.initState();
    _generateCode();
  }

  void _generateCode() async {
    setState(() => _isLoading = true);
    final fbDs = ref.read(firebaseDataSourceProvider);
    
    try {
      _pairingCode = await fbDs.createPairingCode("TV Device");
      setState(() => _isLoading = false);

      _subscription = fbDs.listenToPairingCodeRest(_pairingCode!).listen((data) {
        if (data == null) return;
        
        if (data['status'] == 'linked') {
          final uid = data['uid'];
          if (uid != null) {
            // Lưu UID vào local để tự đăng nhập
            ref.read(linkedUidProvider.notifier).setLinkedUid(uid).then((_) {
              if (mounted) {
                context.showToast('Ghép nối thành công!');
                Navigator.pop(context);
              }
            });
          }
        }
      });
    } catch (e) {
      if (mounted) {
        context.showToast('Không thể kết nối máy chủ. Vui lòng kiểm tra mạng.', isError: true);
        Navigator.pop(context);
      }
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Đăng nhập trên TV'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.tv, size: 80, color: AppColors.accent),
              const SizedBox(height: 24),
              const Text(
                'Mở ứng dụng HS Stream trên điện thoại của bạn,\nvào Cài đặt > Ghép nối TV và nhập mã bên dưới:',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 48),
              _isLoading
                  ? const CircularProgressIndicator(color: AppColors.accent)
                  : Container(
                      padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 24),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceHighlight,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.accent, width: 2),
                      ),
                      child: Text(
                        _pairingCode ?? '------',
                        style: const TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 12,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
              const SizedBox(height: 48),
              const Text(
                'Mã này sẽ hết hạn sau 5 phút.',
                style: TextStyle(color: Colors.redAccent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
