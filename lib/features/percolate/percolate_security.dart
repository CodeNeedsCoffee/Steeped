import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_privacy.dart';
import 'percolate_widgets.dart';

/// Sets up the second sign-in step and its recovery codes.
class PercolateSecurityScreen extends StatefulWidget {
  const PercolateSecurityScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  State<PercolateSecurityScreen> createState() =>
      _PercolateSecurityScreenState();
}

class _PercolateSecurityScreenState extends State<PercolateSecurityScreen> {
  ({String id, String secret, String uri})? _setup;
  List<String>? _codes;
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final api = widget.api;
    return PercolatePage<List<String>>(
      title: l10n.percolateSecurity,
      load: api.secondFactors,
      builder: (context, factors, act) {
        final setup = _setup;
        final codes = _codes;
        // only a session that used the second factor may change it
        final strong = assuranceLevel(api.session!.accessToken) == 'aal2';
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (codes != null) ...[
              Text(l10n.percolateRecoveryKeep),
              const SizedBox(height: 8),
              for (final c in codes) SelectableText(c),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => percolateCopy(context, codes.join('\n')),
                child: Text(l10n.percolateCopyCodes),
              ),
              TextButton(
                onPressed: () => setState(() => _codes = null),
                child: Text(l10n.percolateSavedCodes),
              ),
            ] else if (factors.isEmpty && setup == null) ...[
              Text(l10n.percolateTwoFactorOff),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => act(() async {
                  _setup = await api.enrollFactor();
                }),
                child: Text(l10n.percolateTwoFactorOn),
              ),
            ] else if (factors.isEmpty && setup != null) ...[
              Text(l10n.percolateAuthenticatorSteps),
              const SizedBox(height: 8),
              if (setup.uri.isNotEmpty)
                Center(
                  child: QrImageView(
                    data: setup.uri,
                    size: 200,
                    // scanners need dark on light, whatever the theme
                    backgroundColor: Colors.white,
                    semanticsLabel: l10n.percolateQrLabel,
                  ),
                ),
              SelectableText(setup.secret),
              OutlinedButton(
                onPressed: () => percolateCopy(context, setup.secret),
                child: Text(l10n.percolateCopyKey),
              ),
              TextField(
                controller: _code,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l10n.percolateCode),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () => act(() async {
                  await api.passFactor(setup.id, _code.text.trim());
                  _setup = null;
                  _code.clear();
                  _codes = await api.createRecoveryCodes();
                }),
                child: Text(l10n.continueLabel),
              ),
            ] else ...[
              Text(l10n.percolateTwoFactorIsOn),
              const SizedBox(height: 16),
              if (strong) ...[
                OutlinedButton(
                  onPressed: () => act(() async {
                    _codes = await api.createRecoveryCodes();
                  }),
                  child: Text(l10n.percolateNewCodes),
                ),
                TextButton(
                  onPressed: () async {
                    if (await percolateConfirm(
                      context,
                      title: l10n.percolateTwoFactorOff2,
                      body: l10n.percolateTwoFactorOffBody,
                      action: l10n.percolateTwoFactorOff2,
                    )) {
                      await act(() async {
                        for (final f in factors) {
                          await api.removeFactor(f);
                        }
                      });
                    }
                  },
                  child: Text(l10n.percolateTwoFactorOff2),
                ),
              ],
            ],
          ],
        );
      },
    );
  }
}
