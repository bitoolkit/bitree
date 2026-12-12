import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/platform/campus_card_platform.dart';
import '../../l10n/l10n.dart';
import '../../ui/app_dialog.dart';
import '../../ui/app_menu_anchor.dart';
import '../../ui/app_notice.dart';
import '../../ui/app_page.dart';
import '../../ui/design.dart';
import '../../ui/section_label.dart';
import '../controller.dart';
import '../errors.dart';
import '../model.dart';

class CampusCardScreen extends StatefulWidget {
  const CampusCardScreen({
    super.key,
    required this.controller,
    required this.platform,
    this.disclaimerAccepted = false,
    this.onAcceptDisclaimer,
    this.clock,
  });

  final CampusCardController controller;
  final CampusCardPlatform platform;
  final bool disclaimerAccepted;
  final Future<void> Function()? onAcceptDisclaimer;
  final DateTime Function()? clock;

  @override
  State<CampusCardScreen> createState() => _CampusCardScreenState();
}

class _CampusCardScreenState extends State<CampusCardScreen>
    with WidgetsBindingObserver {
  final _setupTextController = TextEditingController();
  CampusCardCapabilities _capabilities = CampusCardCapabilities.unsupported;
  Timer? _ticker;
  late bool _disclaimerAccepted;
  bool _disclaimerPrompted = false;
  bool _resumed = true;
  bool _brightnessBoosted = false;
  bool _verifyingSetup = false;
  String? _setupError;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _disclaimerAccepted = widget.disclaimerAccepted;
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_onControllerChanged);
    if (!_disclaimerAccepted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_promptDisclaimer());
      });
    }
    unawaited(_init());
  }

  Future<void> _init() async {
    final capabilitiesFuture = widget.platform.capabilities();
    await widget.controller.load();
    final capabilities = await capabilitiesFuture;
    if (!mounted) return;
    setState(() => _capabilities = capabilities);
    _syncBrightness();
    _syncTicker();
    if (_disclaimerAccepted) _refreshIfStale();
  }

  void _refreshIfStale() {
    if (!widget.controller.hasLink || widget.controller.loading) return;
    final code = widget.controller.code;
    if (code == null ||
        _now().difference(code.fetchedAt) >= const Duration(seconds: 15)) {
      unawaited(widget.controller.refresh());
    }
  }

  Future<void> _promptDisclaimer() async {
    if (_disclaimerAccepted || _disclaimerPrompted || !mounted) return;
    _disclaimerPrompted = true;
    final accepted = await showAppDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final l10n = dialogContext.l10n;
        final scheme = Theme.of(dialogContext).colorScheme;
        return AppDialog(
          title: Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: scheme.error, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.campusCardDisclaimerTitle,
                  style: TextStyle(color: scheme.error),
                ),
              ),
            ],
          ),
          content: Text(l10n.campusCardDisclaimerBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l10n.campusCardDisclaimerDecline),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(l10n.campusCardDisclaimerAccept),
            ),
          ],
        );
      },
    );
    if (!mounted) return;
    if (accepted != true) {
      unawaited(Navigator.of(context).maybePop());
      return;
    }
    setState(() => _disclaimerAccepted = true);
    unawaited(widget.onAcceptDisclaimer?.call());
    _syncBrightness();
    _syncTicker();
    _refreshIfStale();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final wasResumed = _resumed;
    _resumed = state == AppLifecycleState.resumed;
    _syncBrightness();
    _syncTicker();
    if (!wasResumed && _resumed && _disclaimerAccepted) {
      _refreshIfStale();
    }
  }

  void _onControllerChanged() {
    _syncBrightness();
    _syncTicker();
  }

  void _syncBrightness() {
    final shouldBoost =
        _resumed && _disclaimerAccepted && widget.controller.hasLink;
    if (shouldBoost == _brightnessBoosted) return;
    _brightnessBoosted = shouldBoost;
    unawaited(widget.platform.setMaxBrightness(shouldBoost));
  }

  void _syncTicker() {
    final shouldTick =
        _resumed && _disclaimerAccepted && widget.controller.hasLink;
    if (!shouldTick) {
      _ticker?.cancel();
      _ticker = null;
      return;
    }
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final code = widget.controller.code;
      if (code != null &&
          !widget.controller.loading &&
          widget.controller.error == null &&
          code.isExpired(_now())) {
        unawaited(widget.controller.refresh());
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onControllerChanged);
    if (_brightnessBoosted) {
      _brightnessBoosted = false;
      unawaited(widget.platform.setMaxBrightness(false));
    }
    _setupTextController.dispose();
    super.dispose();
  }

  String _describeFailure(AppLocalizations l10n, CampusCardFailure failure) =>
      switch (failure.issue) {
        CampusCardIssue.invalidLink => l10n.campusCardErrorInvalidLink,
        CampusCardIssue.authFailed =>
          failure.detail != null && failure.detail!.isNotEmpty
              ? l10n.campusCardErrorAuthDetail(failure.detail!)
              : l10n.campusCardErrorAuth,
        CampusCardIssue.networkFailed => l10n.campusCardErrorNetwork,
        CampusCardIssue.timeout => l10n.campusCardErrorTimeout,
        CampusCardIssue.storageUnavailable => l10n.campusCardErrorStorage,
      };

  Future<void> _pasteInto(TextEditingController target) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      showAppNotice(context, context.l10n.campusCardClipboardEmpty);
      return;
    }
    target.text = text;
    target.selection = TextSelection.collapsed(offset: text.length);
  }

  Future<void> _submitSetup() async {
    if (_verifyingSetup) return;
    final input = _setupTextController.text;
    setState(() {
      _verifyingSetup = true;
      _setupError = null;
    });
    try {
      await widget.controller.saveLink(input);
      if (!mounted) return;
      _setupTextController.clear();
      setState(() {
        _verifyingSetup = false;
        _setupError = null;
      });
    } on CampusCardFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _verifyingSetup = false;
        _setupError = _describeFailure(context.l10n, failure);
      });
    }
  }

  Future<void> _showChangeLinkDialog() async {
    final changed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => _ChangeLinkDialog(
        controller: widget.controller,
        describeFailure: (failure) =>
            _describeFailure(dialogContext.l10n, failure),
        pasteInto: _pasteInto,
      ),
    );
    if (changed == true && mounted) {
      showAppNotice(context, context.l10n.campusCardLinkSaved);
    }
  }

  Future<void> _confirmClearLink() async {
    final l10n = context.l10n;
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.campusCardClearConfirmTitle,
      body: l10n.campusCardClearConfirmBody,
      confirmLabel: l10n.campusCardClearLink,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await widget.controller.clearLink();
      if (mounted) showAppNotice(context, l10n.campusCardCleared);
    } on CampusCardFailure catch (failure) {
      if (mounted) showAppNotice(context, _describeFailure(l10n, failure));
    }
  }

  Future<void> _pinToHome() async {
    final l10n = context.l10n;
    final pinned = await widget.platform.pinShortcut();
    if (!mounted) return;
    if (!pinned) {
      showAppNotice(context, l10n.campusCardPinUnsupported);
    }
  }

  Future<void> _addQuickTile() async {
    final l10n = context.l10n;
    final result = await widget.platform.requestAddTile();
    if (!mounted) return;
    switch (result) {
      case TileAddResult.added:
        showAppNotice(context, l10n.campusCardTileAdded);
      case TileAddResult.alreadyAdded:
        showAppNotice(context, l10n.campusCardTileAlreadyAdded);
      case TileAddResult.dismissed:
        break;
      case TileAddResult.unsupported:
      case TileAddResult.failed:
        showAppNotice(context, l10n.campusCardTileManualHint);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final l10n = context.l10n;
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      final controller = widget.controller;
      final actions = controller.hasLink
          ? <Widget>[
              IconButton(
                tooltip: l10n.campusCardRefresh,
                onPressed: controller.loading ? null : controller.refresh,
                icon: const Icon(Icons.refresh_rounded, size: 21),
              ),
              AppMenuAnchor(
                menuChildren: [
                  AppMenuItemButton(
                    leadingIcon: const Icon(Icons.link_rounded, size: 18),
                    onPressed: _showChangeLinkDialog,
                    child: Text(l10n.campusCardChangeLink),
                  ),
                  AppMenuItemButton(
                    leadingIcon: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: scheme.error,
                    ),
                    style: MenuItemButton.styleFrom(
                      foregroundColor: scheme.error,
                    ),
                    onPressed: _confirmClearLink,
                    child: Text(l10n.campusCardClearLink),
                  ),
                ],
                builder: (context, menu, _) => IconButton(
                  tooltip: l10n.more,
                  onPressed: () => menu.isOpen ? menu.close() : menu.open(),
                  icon: const Icon(Icons.more_vert_rounded, size: 21),
                ),
              ),
            ]
          : const <Widget>[];

      return AppRoutePage(
        title: l10n.campusCardPay,
        maxWidth: 640,
        showProgress: controller.loading || _verifyingSetup,
        actions: actions,
        child: !controller.loaded
            ? const Center(child: CircularProgressIndicator())
            : controller.hasLink
            ? _buildCodeView(context)
            : _buildSetupView(context),
      );
    },
  );

  Widget _buildSetupView(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;

    Widget step(int number, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 24,
            child: Text(
              '$number',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Material(
          color: dark
              ? scheme.surfaceContainerLow
              : scheme.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: scheme.outlineVariant.withValues(
                alpha: dark ? 0.55 : 0.72,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                step(1, l10n.campusCardSetupStepOpen),
                step(2, l10n.campusCardSetupStepCopy),
                step(3, l10n.campusCardSetupStepPaste),
                const SizedBox(height: 16),
                TextField(
                  controller: _setupTextController,
                  enabled: !_verifyingSetup,
                  minLines: 1,
                  maxLines: 3,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => unawaited(_submitSetup()),
                  onChanged: (_) {
                    if (_setupError != null) setState(() => _setupError = null);
                  },
                  decoration: InputDecoration(
                    labelText: l10n.campusCardLinkLabel,
                    hintText: l10n.campusCardLinkHint,
                    errorText: _setupError,
                    errorMaxLines: 3,
                    suffixIcon: IconButton(
                      tooltip: l10n.campusCardPaste,
                      onPressed: _verifyingSetup
                          ? null
                          : () => unawaited(_pasteInto(_setupTextController)),
                      icon: const Icon(Icons.content_paste_rounded, size: 20),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _verifyingSetup ? null : _submitSetup,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_verifyingSetup) ...[
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        _verifyingSetup
                            ? l10n.campusCardVerifying
                            : l10n.campusCardSaveAndShow,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        _buildDisclaimer(context),
      ],
    );
  }

  Widget _buildCodeView(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final controller = widget.controller;
    final code = controller.code;
    final error = controller.error;
    final now = _now();
    final remaining = code?.remaining(now);
    final expired = code != null && code.isExpired(now);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 88),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: AspectRatio(
              aspectRatio: 1,
              child: Material(
                color: code != null
                    ? Colors.white
                    : (dark
                          ? scheme.surfaceContainerLow
                          : scheme.surfaceContainerLowest),
                elevation: dark ? 0 : 0.6,
                shadowColor: Colors.black.withValues(alpha: 0.08),
                shape: RoundedRectangleBorder(
                  borderRadius: AppCorners.panel,
                  side: BorderSide(
                    color: scheme.outlineVariant.withValues(
                      alpha: dark ? 0.32 : 0.72,
                    ),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: _buildQrPanelContent(
                  context,
                  code: code,
                  error: error,
                  loading: controller.loading,
                  expired: expired,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (code?.balance case final balance?)
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  l10n.campusCardBalance,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.campusCardBalanceAmount(balance),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Center(
            child: _buildStatusLine(
              context,
              code: code,
              error: error,
              loading: controller.loading,
              remaining: remaining,
              expired: expired,
            ),
          ),
        ),
        if (_capabilities.supportsQuickEntries) ...[
          const SizedBox(height: 24),
          AppSectionHeader(l10n.campusCardQuickAccess),
          Material(
            color: dark
                ? scheme.surfaceContainerLow
                : scheme.surfaceContainerLowest,
            elevation: dark ? 0 : 0.4,
            shadowColor: Colors.black.withValues(alpha: 0.06),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: scheme.outlineVariant.withValues(
                  alpha: dark ? 0.55 : 0.72,
                ),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  leading: Icon(
                    Icons.add_to_home_screen_rounded,
                    size: 21,
                    color: scheme.onSurfaceVariant,
                  ),
                  title: Text(
                    l10n.campusCardPinToHome,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.65),
                  ),
                  onTap: _pinToHome,
                ),
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: 52,
                  endIndent: 16,
                  color: scheme.outlineVariant.withValues(alpha: 0.48),
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  leading: Icon(
                    Icons.dashboard_customize_outlined,
                    size: 21,
                    color: scheme.onSurfaceVariant,
                  ),
                  title: Text(
                    l10n.campusCardAddTile,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.65),
                  ),
                  onTap: _addQuickTile,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        _buildDisclaimer(context),
      ],
    );
  }

  Widget _buildDisclaimer(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.errorContainer.withValues(alpha: dark ? 0.36 : 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: scheme.error.withValues(alpha: dark ? 0.5 : 0.35),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 17,
                  color: scheme.error,
                ),
                const SizedBox(width: 6),
                Text(
                  l10n.campusCardDisclaimerTitle,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              l10n.campusCardDisclaimerBody,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onErrorContainer,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQrPanelContent(
    BuildContext context, {
    required CampusCardCode? code,
    required CampusCardFailure? error,
    required bool loading,
    required bool expired,
  }) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (code != null) {
      return Semantics(
        button: true,
        label: l10n.campusCardQrSemantics,
        child: InkWell(
          onTap: loading ? null : widget.controller.refresh,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: const EdgeInsets.all(24),
                child: Opacity(
                  opacity: expired ? 0.3 : 1,
                  child: Image.memory(
                    code.qrImageBytes,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.none,
                    gaplessPlayback: true,
                  ),
                ),
              ),
              if (expired && !loading)
                Center(
                  child: FilledButton.icon(
                    onPressed: widget.controller.refresh,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(l10n.campusCardRefresh),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (error != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded, size: 32, color: scheme.error),
            const SizedBox(height: 12),
            Text(
              _describeFailure(l10n, error),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (error.issue == CampusCardIssue.authFailed)
                  FilledButton(
                    onPressed: _showChangeLinkDialog,
                    child: Text(l10n.campusCardChangeLink),
                  ),
                OutlinedButton(
                  onPressed: widget.controller.refresh,
                  child: Text(l10n.campusCardRetry),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildStatusLine(
    BuildContext context, {
    required CampusCardCode? code,
    required CampusCardFailure? error,
    required bool loading,
    required Duration? remaining,
    required bool expired,
  }) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (loading) {
      return Text(
        l10n.campusCardRefreshing,
        style: theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      );
    }

    if (error != null && code != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _describeFailure(l10n, error),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            alignment: WrapAlignment.center,
            children: [
              if (error.issue == CampusCardIssue.authFailed)
                TextButton(
                  onPressed: _showChangeLinkDialog,
                  child: Text(l10n.campusCardChangeLink),
                ),
              TextButton(
                onPressed: widget.controller.refresh,
                child: Text(l10n.campusCardRetry),
              ),
            ],
          ),
        ],
      );
    }

    if (code != null && remaining != null) {
      final text = expired
          ? l10n.campusCardExpired
          : l10n.campusCardAutoRefreshIn(remaining.inSeconds);
      return Text(
        text,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall?.copyWith(
          color: expired ? scheme.error : scheme.onSurfaceVariant,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

class _ChangeLinkDialog extends StatefulWidget {
  const _ChangeLinkDialog({
    required this.controller,
    required this.describeFailure,
    required this.pasteInto,
  });

  final CampusCardController controller;
  final String Function(CampusCardFailure) describeFailure;
  final Future<void> Function(TextEditingController) pasteInto;

  @override
  State<_ChangeLinkDialog> createState() => _ChangeLinkDialogState();
}

class _ChangeLinkDialogState extends State<_ChangeLinkDialog> {
  final _textController = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.controller.saveLink(_textController.text);
      if (mounted) Navigator.pop(context, true);
    } on CampusCardFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = widget.describeFailure(failure);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppDialog(
      title: Text(l10n.campusCardChangeLink),
      content: TextField(
        controller: _textController,
        enabled: !_saving,
        autofocus: true,
        minLines: 1,
        maxLines: 3,
        keyboardType: TextInputType.url,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => unawaited(_submit()),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        decoration: InputDecoration(
          labelText: l10n.campusCardLinkLabel,
          hintText: l10n.campusCardLinkHint,
          errorText: _error,
          errorMaxLines: 3,
          suffixIcon: IconButton(
            tooltip: l10n.campusCardPaste,
            onPressed: _saving
                ? null
                : () => unawaited(widget.pasteInto(_textController)),
            icon: const Icon(Icons.content_paste_rounded, size: 20),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_saving) ...[
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                _saving ? l10n.campusCardVerifying : l10n.campusCardSaveLink,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
