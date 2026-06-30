import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/providers.dart';
import '../../providers/auth_provider.dart';
import '../widgets/common/toast.dart';
import 'auth_screen.dart';
import 'link_tv_screen.dart';
import 'pairing_device_screen.dart';
import '../../core/constants/app_colors.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _urlController = TextEditingController();
  final _nameController = TextEditingController();

  void _showAddPlaylistDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Thêm nguồn phim'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'Tên nguồn',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _urlController,
                decoration: InputDecoration(
                  labelText: 'URL (m3u)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () async {
                final name = _nameController.text.trim();
                final url = _urlController.text.trim();
                if (url.isNotEmpty && name.isNotEmpty) {
                  context.showToast('Đang thêm nguồn...', isInfo: true);
                  try {
                    await ref.read(playlistRepositoryProvider).syncPlaylist(url, name: name);
                    ref.invalidate(playlistsProvider);
                    if (context.mounted) {
                      Navigator.pop(context);
                      context.showToast('Thêm thành công!');
                    }
                  } catch (e) {
                    if (context.mounted) context.showToast('Lỗi: $e', isError: true);
                  }
                }
              },
              child: const Text('Thêm'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final playlists = ref.watch(playlistsProvider);
    final settings = ref.watch(settingsProvider);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cài đặt', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildSectionTitle('Tùy chỉnh Trình phát'),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 2,
            margin: const EdgeInsets.only(bottom: 24),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Hiển thị thời gian thực', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('Hiện đồng hồ trên góc màn hình video'),
                    secondary: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.access_time, color: Colors.blue),
                    ),
                    value: settings.showClockInPlayer,
                    onChanged: (val) {
                      ref.read(settingsProvider.notifier).updateShowClock(val);
                    },
                  ),

                  const Divider(),
                  SwitchListTile(
                    title: const Text('Chế độ máy yếu', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.red)),
                    subtitle: const Text('Tắt hiệu ứng, tối ưu cực đại cho ijkplayer để giảm giật lag trên máy chiếu/TV cũ.'),
                    secondary: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.speed, color: Colors.red),
                    ),
                    value: settings.lowPerformanceMode,
                    onChanged: (val) {
                      ref.read(settingsProvider.notifier).updateLowPerfMode(val);
                    },
                  ),

                  // User Profile Section
                  Consumer(
                    builder: (context, ref, child) {
                      final currentUser = ref.watch(currentUserProvider);
                      final linkedUid = ref.watch(linkedUidProvider);
                      final isTv = MediaQuery.of(context).size.width > 600;

                      if (currentUser != null) {
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundImage: currentUser.photoURL != null ? NetworkImage(currentUser.photoURL!) : null,
                            child: currentUser.photoURL == null ? const Icon(Icons.person) : null,
                          ),
                          title: Text(currentUser.displayName ?? 'Người dùng'),
                          subtitle: Text(currentUser.email ?? ''),
                          trailing: IconButton(
                            icon: const Icon(Icons.logout, color: Colors.red),
                            onPressed: () {
                              ref.read(authServiceProvider).signOut();
                            },
                          ),
                        );
                      } else if (isTv && linkedUid != null) {
                        return ListTile(
                          leading: const CircleAvatar(child: Icon(Icons.tv)),
                          title: const Text('TV đã được ghép nối'),
                          subtitle: Text('UID: ${linkedUid.substring(0, 5)}...'),
                          trailing: IconButton(
                            icon: const Icon(Icons.logout, color: Colors.red),
                            onPressed: () {
                              ref.read(linkedUidProvider.notifier).clearLinkedUid();
                            },
                          ),
                        );
                      } else {
                        return ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: AppColors.surfaceHighlight,
                            child: Icon(Icons.person_outline),
                          ),
                          title: const Text('Đăng nhập'),
                          subtitle: const Text('Đồng bộ lịch sử xem phim'),
                          onTap: () {
                            if (isTv) {
                              Navigator.push(context, MaterialPageRoute(builder: (_) => const LinkTvScreen()));
                            } else {
                              Navigator.push(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
                            }
                          },
                        );
                      }
                    },
                  ),
                  
                  if (!MediaQuery.of(context).size.width.isFinite) ...[ // Chỉ hiện trên Phone, ko cần check kỹ, cứ check width > 600
                  ],
                  Consumer(
                    builder: (context, ref, child) {
                      final isTv = MediaQuery.of(context).size.width > 600;
                      if (!isTv && ref.watch(currentUserProvider) != null) {
                        return Column(
                          children: [
                            const Divider(),
                            ListTile(
                              leading: const Icon(Icons.tv, color: AppColors.accent),
                              title: const Text('Ghép nối với TV'),
                              subtitle: const Text('Đăng nhập nhanh trên TV'),
                              onTap: () {
                                Navigator.push(context, MaterialPageRoute(builder: (_) => const PairingDeviceScreen()));
                              },
                            ),
                          ],
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),

                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.orange.withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.fast_forward, color: Colors.orange),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Bước tua video', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    width: 150,
                                    child: TextFormField(
                                      initialValue: settings.seekStepSeconds.toString(),
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                      decoration: InputDecoration(
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        suffixText: 'giây',
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                      onChanged: (val) {
                                        final intVal = int.tryParse(val);
                                        if (intVal != null && intVal > 0) {
                                          ref.read(settingsProvider.notifier).updateSeekStepSeconds(intVal);
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                ],
              ),
            ),
          ),

          _buildSectionTitle('Dữ liệu & Cập nhật'),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 2,
            margin: const EdgeInsets.only(bottom: 24),
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.autorenew, color: Colors.green),
                ),
                title: const Text('Tự động làm mới nguồn', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    isExpanded: true,
                    value: settings.autoRefreshInterval,
                    icon: const Icon(Icons.keyboard_arrow_down),
                    items: const [
                      DropdownMenuItem(value: 0, child: Text('Mỗi lần mở app')),
                      DropdownMenuItem(value: 2, child: Text('Mỗi 2 giờ')),
                      DropdownMenuItem(value: 4, child: Text('Mỗi 4 giờ')),
                      DropdownMenuItem(value: 6, child: Text('Mỗi 6 giờ')),
                      DropdownMenuItem(value: 24, child: Text('Mỗi 1 ngày')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        ref.read(settingsProvider.notifier).updateAutoRefreshInterval(val);
                      }
                    },
                  ),
                ),
              ),
            ),
          ),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildSectionTitle('Nguồn phim'),
              Row(
                children: [
                  IconButton(
                    onPressed: () async {
                      if (playlists.isEmpty) return;
                      context.showToast('Đang cập nhật dữ liệu...', isInfo: true);
                      try {
                        for (var p in playlists) {
                          await ref.read(playlistRepositoryProvider).syncPlaylist(p.url, name: p.name);
                        }
                        ref.invalidate(playlistsProvider);
                        ref.invalidate(activePlaylistProvider);
                        ref.invalidate(channelsProvider);
                        if (context.mounted) context.showToast('Cập nhật thành công!');
                      } catch (e) {
                        if (context.mounted) context.showToast('Lỗi cập nhật: $e', isError: true);
                      }
                    },
                    icon: const Icon(Icons.sync, color: AppColors.accent),
                    tooltip: 'Cập nhật tất cả nguồn phim',
                  ),
                  TextButton.icon(
                    onPressed: _showAddPlaylistDialog,
                    icon: const Icon(Icons.add),
                    label: const Text('Thêm mới'),
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).primaryColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...playlists.map((p) {
            final isCurrent = p.id == playlists.firstWhere((e) => e.isActive, orElse: () => playlists.first).id;
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: isCurrent 
                  ? BorderSide(color: Theme.of(context).primaryColor, width: 2) 
                  : BorderSide.none,
              ),
              elevation: isCurrent ? 4 : 1,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                title: Text(p.name, style: TextStyle(fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500, fontSize: 16)),
                subtitle: Text(p.url, maxLines: 1, overflow: TextOverflow.ellipsis),
                leading: Radio<String>(
                  value: p.id,
                  groupValue: playlists.firstWhere((e) => e.isActive, orElse: () => playlists.first).id,
                  onChanged: (val) async {
                    if (val != null) {
                      await ref.read(playlistRepositoryProvider).setActivePlaylist(val);
                      ref.invalidate(playlistsProvider);
                    }
                  },
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () async {
                    await ref.read(playlistRepositoryProvider).removePlaylist(p.id);
                    ref.invalidate(playlistsProvider);
                  },
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 12),
      child: Text(
        title,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 0.5),
      ),
    );
  }
}
