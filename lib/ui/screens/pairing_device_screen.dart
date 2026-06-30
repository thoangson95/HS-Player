import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/providers.dart';
import '../../providers/auth_provider.dart';
import '../../core/constants/app_colors.dart';
import '../widgets/common/toast.dart';

class PairingDeviceScreen extends ConsumerStatefulWidget {
  const PairingDeviceScreen({super.key});

  @override
  ConsumerState<PairingDeviceScreen> createState() => _PairingDeviceScreenState();
}

class _PairingDeviceScreenState extends ConsumerState<PairingDeviceScreen> {
  final _codeController = TextEditingController();
  bool _isLoading = false;

  void _linkDevice() async {
    final code = _codeController.text.trim();
    if (code.length != 6) {
      if (mounted) context.showToast('Vui lòng nhập đúng mã 6 số', isError: true);
      return;
    }

    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) {
      if (mounted) context.showToast('Bạn cần đăng nhập trên điện thoại trước!', isError: true);
      return;
    }

    setState(() => _isLoading = true);
    
    final fbDs = ref.read(firebaseDataSourceProvider);
    final success = await fbDs.linkDeviceWithCode(
      code,
      currentUser.uid,
      currentUser.email ?? '',
      currentUser.displayName ?? 'Người dùng',
    );
    
    setState(() => _isLoading = false);

    if (success) {
      if (mounted) {
        context.showToast('Ghép nối thành công! TV đã được đăng nhập.');
        Navigator.pop(context);
      }
    } else {
      if (mounted) {
        context.showToast('Mã không hợp lệ hoặc đã hết hạn.', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nhập mã ghép nối TV'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Nhập mã 6 số hiển thị trên TV của bạn:',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: 250,
                child: TextField(
                  controller: _codeController,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  style: const TextStyle(fontSize: 32, letterSpacing: 12, fontWeight: FontWeight.bold),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: '------',
                    hintStyle: TextStyle(color: AppColors.textSecondary.withOpacity(0.3)),
                    filled: true,
                    fillColor: AppColors.surfaceHighlight,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 48),
              _isLoading
                  ? const CircularProgressIndicator(color: AppColors.accent)
                  : ElevatedButton(
                      onPressed: _linkDevice,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
                      ),
                      child: const Text('Xác nhận ghép nối', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
