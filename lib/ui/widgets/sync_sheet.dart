import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models/flipclock_models.dart';
import '../../core/theme/glass_palette.dart';
import 'glass_switch.dart';

/// GitHub Gist private cloud sync card matching `SyncSheet.tsx`.
class SyncSheet extends StatefulWidget {
  const SyncSheet({
    super.key,
    required this.syncInfo,
    required this.syncing,
    required this.syncError,
    required this.palette,
    required this.onConnect,
    required this.onSyncNow,
    required this.onToggleAutoSync,
    required this.onDisconnect,
  });

  final SyncStatusInfo syncInfo;
  final bool syncing;
  final String? syncError;
  final GlassPalette palette;
  final Future<bool> Function(String token, {String? gistId}) onConnect;
  final Future<bool> Function() onSyncNow;
  final Future<void> Function(bool enabled) onToggleAutoSync;
  final Future<void> Function() onDisconnect;

  @override
  State<SyncSheet> createState() => _SyncSheetState();
}

class _SyncSheetState extends State<SyncSheet> {
  final TextEditingController _tokenCtrl = TextEditingController();
  final TextEditingController _gistIdCtrl = TextEditingController();

  @override
  void dispose() {
    _tokenCtrl.dispose();
    _gistIdCtrl.dispose();
    super.dispose();
  }

  String _formatLastSynced(int? ts) {
    if (ts == null) return 'Ainda não sincronizado';
    final d = DateTime.fromMillisecondsSinceEpoch(ts);
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    final mo = d.month.toString().padLeft(2, '0');
    return '$dd/$mo às $hh:$mm';
  }

  Future<void> _submit() async {
    final token = _tokenCtrl.text.trim();
    if (token.isEmpty || widget.syncing) return;
    final gist = _gistIdCtrl.text.trim();
    final ok = await widget.onConnect(
      token,
      gistId: gist.isNotEmpty ? gist : null,
    );
    if (ok && mounted) {
      _tokenCtrl.clear();
      _gistIdCtrl.clear();
    }
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        fontSize: 11.5,
        color: Color.fromRGBO(210, 224, 248, 0.44),
      ),
      isDense: true,
      filled: true,
      fillColor: const Color.fromRGBO(8, 12, 22, 0.45),
      contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(
          color: Color.fromRGBO(255, 255, 255, 0.14),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: widget.palette.accentBorder),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.syncInfo;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.fromRGBO(255, 255, 255, 0.09),
            Color.fromRGBO(255, 255, 255, 0.03),
          ],
        ),
        border: Border.all(
          color: info.connected
              ? const Color.fromRGBO(78, 224, 166, 0.32)
              : const Color.fromRGBO(255, 255, 255, 0.15),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.cloud,
                size: 14,
                color: info.connected
                    ? const Color(0xFF4EE0A6)
                    : widget.palette.accentStart,
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'Sincronização GitHub Gist (Privado)',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Color.fromRGBO(246, 250, 255, 0.94),
                  ),
                ),
              ),
              if (info.connected)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: const Color.fromRGBO(78, 224, 166, 0.16),
                    border: Border.all(
                      color: const Color.fromRGBO(78, 224, 166, 0.42),
                    ),
                  ),
                  child: const Text(
                    'Conectado',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF8BF2C6),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (!info.connected) ...[
            const Text(
              'Crie um Personal Access Token no GitHub com permissão gist. Ele fica salvo apenas neste dispositivo e encontra seu Gist automaticamente no Linux, Windows e Android.',
              style: TextStyle(
                fontSize: 11,
                height: 1.4,
                color: Color.fromRGBO(214, 226, 248, 0.72),
              ),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 460;
                final tokenField = TextField(
                  controller: _tokenCtrl,
                  obscureText: true,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _submit(),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color.fromRGBO(246, 249, 255, 0.95),
                  ),
                  decoration: _inputDecoration('ghp_... (GitHub Token)'),
                );
                final gistField = TextField(
                  controller: _gistIdCtrl,
                  onSubmitted: (_) => _submit(),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color.fromRGBO(246, 249, 255, 0.95),
                  ),
                  decoration: _inputDecoration('Gist ID (opcional)'),
                );
                final connectBtn = _SyncPillButton(
                  label: widget.syncing ? 'Conectando...' : 'Conectar',
                  icon: LucideIcons.refreshCw,
                  primary: true,
                  disabled: widget.syncing || _tokenCtrl.text.trim().isEmpty,
                  palette: widget.palette,
                  onTap: _submit,
                );

                if (narrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      tokenField,
                      const SizedBox(height: 7),
                      gistField,
                      const SizedBox(height: 8),
                      Align(alignment: Alignment.centerRight, child: connectBtn),
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(flex: 3, child: tokenField),
                    const SizedBox(width: 7),
                    Expanded(flex: 2, child: gistField),
                    const SizedBox(width: 7),
                    connectBtn,
                  ],
                );
              },
            ),
          ] else ...[
            Wrap(
              spacing: 14,
              runSpacing: 5,
              children: [
                _MetaPair(label: 'Token:', value: info.maskedToken),
                if (info.gistId != null && info.gistId!.isNotEmpty)
                  _MetaPair(
                    label: 'Gist:',
                    value:
                        '${info.gistId!.substring(0, info.gistId!.length > 8 ? 8 : info.gistId!.length)}…',
                  ),
                _MetaPair(
                  label: 'Último sync:',
                  value: _formatLastSynced(info.lastSyncedAt),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                GlassSwitch(
                  checked: info.autoSync,
                  onChanged: (v) => widget.onToggleAutoSync(v),
                  label: 'Sync automático',
                  palette: widget.palette,
                ),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    _SyncPillButton(
                      label: widget.syncing
                          ? 'Sincronizando...'
                          : 'Sincronizar agora',
                      icon: LucideIcons.refreshCw,
                      primary: true,
                      disabled: widget.syncing,
                      palette: widget.palette,
                      onTap: widget.onSyncNow,
                    ),
                    _SyncPillButton(
                      label: 'Desconectar',
                      icon: LucideIcons.cloudOff,
                      primary: false,
                      disabled: widget.syncing,
                      palette: widget.palette,
                      onTap: widget.onDisconnect,
                    ),
                  ],
                ),
              ],
            ),
          ],
          if (widget.syncError != null && widget.syncError!.isNotEmpty) ...[
            const SizedBox(height: 9),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: const Color.fromRGBO(244, 118, 156, 0.14),
                border: Border.all(
                  color: const Color.fromRGBO(244, 118, 156, 0.38),
                ),
              ),
              child: Text(
                widget.syncError!,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFFFFB2C8),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetaPair extends StatelessWidget {
  const _MetaPair({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            color: Color.fromRGBO(210, 224, 248, 0.64),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: Color.fromRGBO(242, 247, 255, 0.92),
          ),
        ),
      ],
    );
  }
}

class _SyncPillButton extends StatelessWidget {
  const _SyncPillButton({
    required this.label,
    required this.icon,
    required this.primary,
    required this.disabled,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool primary;
  final bool disabled;
  final GlassPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: disabled ? 0.45 : 1.0,
      child: MouseRegion(
        cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
        child: GestureDetector(
          onTap: disabled ? null : onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: primary
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        palette.accentStart.withValues(alpha: 0.32),
                        palette.accentEnd.withValues(alpha: 0.14),
                      ],
                    )
                  : const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color.fromRGBO(255, 255, 255, 0.10),
                        Color.fromRGBO(255, 255, 255, 0.03),
                      ],
                    ),
              border: Border.all(
                color: primary
                    ? palette.accentBorder
                    : const Color.fromRGBO(255, 255, 255, 0.16),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 12.5,
                  color: const Color.fromRGBO(246, 250, 255, 0.94),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: Color.fromRGBO(246, 250, 255, 0.94),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
