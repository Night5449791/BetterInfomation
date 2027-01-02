import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../widgets.dart';

/// All `getprop` properties with live filtering and tap-to-copy.
class PropsPage extends StatefulWidget {
  const PropsPage({super.key, required this.props});

  final Map<String, String> props;

  @override
  State<PropsPage> createState() => _PropsPageState();
}

class _PropsPageState extends State<PropsPage> {
  final _search = TextEditingController();
  final _snack = MiuixSnackbarHostState();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    _snack.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = MiuixTheme.of(context);
    final colors = theme.colors;
    final ts = theme.textStyles;
    final q = _query.trim().toLowerCase();
    final entries = widget.props.entries
        .where(
          (e) =>
              q.isEmpty ||
              e.key.toLowerCase().contains(q) ||
              e.value.toLowerCase().contains(q),
        )
        .toList();

    return AppToastScope(
      snackbar: _snack,
      child: MiuixScaffold(
        topBar: MiuixSmallTopAppBar(
          title: '系统属性',
          subtitle: '${entries.length} / ${widget.props.length} 项',
          navigationIcon: MiuixIconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: MiuixIcon(icon: Icons.arrow_back_rounded, size: 24),
          ),
        ),
        snackbarHost: MiuixSnackbarHost(state: _snack, blurSigma: 30),
        content: (padding) => Padding(
          padding: padding,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                child: MiuixTextField(
                  controller: _search,
                  label: '搜索属性名或值',
                  useLabelAsPlaceholder: true,
                  leadingIcon: MiuixIcon(
                    icon: Icons.search_rounded,
                    size: 20,
                    tint: colors.onSurfaceVariantSummary,
                  ),
                  singleLine: true,
                  insideMargin: const EdgeInsets.all(12),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              Expanded(
                child: entries.isEmpty
                    ? Center(
                        child: MiuixText(
                          '没有匹配的属性',
                          style: ts.body2,
                          color: colors.onSurfaceVariantSummary,
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
                        itemCount: entries.length,
                        itemBuilder: (context, i) {
                          final e = entries[i];
                          final empty = e.value.isEmpty;
                          final value = empty ? '（空）' : e.value;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: MiuixCard(
                              cornerRadius: 14,
                              insideMargin: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => copyWithToast(
                                  context,
                                  empty ? e.key : e.value,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    MiuixText(
                                      e.key,
                                      style: ts.footnote1,
                                      fontWeight: FontWeight.w600,
                                      color: colors.primary,
                                    ),
                                    const SizedBox(height: 3),
                                    MiuixText(
                                      value,
                                      style: ts.body2,
                                      color: colors.onSurface,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
