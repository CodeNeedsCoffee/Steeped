import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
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
        return [
          PercolatePad(
            child: Builder(
              builder: (context) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (codes != null) ...[
                    Text(l10n.percolateRecoveryKeep, style: _soft(context)),
                    const SizedBox(height: 12),
                    SelectableText(
                      codes.join('\n'),
                      textAlign: TextAlign.center,
                      style: _key(context),
                    ),
                    const SizedBox(height: 16),
                    PercolateMainButton(
                      label: l10n.percolateCopyCodes,
                      onPressed: () => percolateCopy(context, codes.join('\n')),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => setState(() => _codes = null),
                      child: Text(l10n.percolateSavedCodes),
                    ),
                  ] else if (factors.isEmpty && setup == null) ...[
                    Text(l10n.percolateTwoFactorOff, style: _soft(context)),
                    const SizedBox(height: 16),
                    PercolateMainButton(
                      label: l10n.percolateTwoFactorOn,
                      onPressed: () => act(() async {
                        _setup = await api.enrollFactor();
                      }),
                    ),
                  ] else if (factors.isEmpty && setup != null) ...[
                    Text(
                      l10n.percolateAuthenticatorSteps,
                      style: _soft(context),
                    ),
                    const SizedBox(height: 16),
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
                    const SizedBox(height: 12),
                    SelectableText(
                      setup.secret,
                      textAlign: TextAlign.center,
                      style: _key(context),
                    ),
                    TextButton(
                      onPressed: () => percolateCopy(context, setup.secret),
                      child: Text(l10n.percolateCopyKey),
                    ),
                    TextField(
                      controller: _code,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: l10n.percolateCode,
                      ),
                    ),
                    const SizedBox(height: 16),
                    PercolateMainButton(
                      label: l10n.continueLabel,
                      onPressed: () => act(() async {
                        await api.passFactor(setup.id, _code.text.trim());
                        _setup = null;
                        _code.clear();
                        _codes = await api.createRecoveryCodes();
                      }),
                    ),
                  ] else ...[
                    Text(l10n.percolateTwoFactorIsOn, style: _soft(context)),
                    if (strong) ...[
                      const SizedBox(height: 16),
                      PercolateSideButton(
                        label: l10n.percolateNewCodes,
                        onPressed: () => act(() async {
                          _codes = await api.createRecoveryCodes();
                        }),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.error,
                        ),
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
              ),
            ),
          ),
        ];
      },
    );
  }

  static TextStyle _soft(BuildContext context) =>
      percolateSoft(context).copyWith(fontSize: 15);

  /// Something to copy by eye, so its letters are evenly spaced.
  static TextStyle _key(BuildContext context) =>
      Theme.of(context).textTheme.titleMedium!.copyWith(
        letterSpacing: 1,
        height: 1.6,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}
