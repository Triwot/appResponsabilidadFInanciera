import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/sync/sync_service.dart';

/// Indicador discreto de sincronización para el AppBar del Dashboard.
class SyncStatusBadge extends ConsumerWidget {
  const SyncStatusBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncState = ref.watch(syncStateProvider);
    final colorScheme = Theme.of(context).colorScheme;

    final (IconData icon, String label, Color tint) = _resolveVisuals(
      syncState,
      colorScheme,
    );

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: syncState.isSyncing
            ? null
            : () async {
                final ok = await ref.read(syncStateProvider.notifier).syncNow();
                if (!context.mounted) return;
                if (!syncState.isConfigured) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Modo Solo Local activo. Configura Supabase para sincronizar.',
                      ),
                    ),
                  );
                } else if (ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Sincronización completada')),
                  );
                }
              },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: tint.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (syncState.isSyncing)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: tint),
                )
              else
                Icon(icon, size: 15, color: tint),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: tint,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  (IconData, String, Color) _resolveVisuals(
    SyncState state,
    ColorScheme scheme,
  ) {
    if (!state.isConfigured) {
      return (Icons.cloud_off_outlined, 'Solo local', scheme.onSurfaceVariant);
    }
    if (state.isSyncing) {
      return (Icons.sync, 'Sincronizando', scheme.primary);
    }
    if (!state.isOnline) {
      return (
        Icons.wifi_off_outlined,
        state.pendingCount > 0 ? '${state.pendingCount} pend.' : 'Sin red',
        const Color(0xFFD97706),
      );
    }
    if (state.pendingCount > 0) {
      return (
        Icons.cloud_upload_outlined,
        '${state.pendingCount} pend.',
        const Color(0xFFD97706),
      );
    }
    return (Icons.cloud_done_outlined, 'En línea', const Color(0xFF16A34A));
  }
}
