import 'package:flutter/material.dart';

import '../state/loadable.dart';
import 'solo_feedback_widgets.dart';

/// Renders a [Loadable] with the shared loading, error and empty states.
/// Starts the first load itself.
final class LoadableView<T> extends StatefulWidget {
  const LoadableView({
    super.key,
    required this.source,
    required this.builder,
    this.isEmpty,
    this.emptyTitle = 'Nothing here yet',
    this.emptyMessage = 'There is nothing to show.',
    this.emptyActionLabel,
    this.onEmptyAction,
    this.loadingMessage = 'Loading...',
  });

  final Loadable<T> source;
  final Widget Function(BuildContext context, T data) builder;
  final bool Function(T data)? isEmpty;
  final String emptyTitle;
  final String emptyMessage;
  final String? emptyActionLabel;
  final VoidCallback? onEmptyAction;
  final String loadingMessage;

  @override
  State<LoadableView<T>> createState() => _LoadableViewState<T>();
}

final class _LoadableViewState<T> extends State<LoadableView<T>> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.source.hasData && !widget.source.isLoading) {
        widget.source.load();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.source,
      builder: (context, _) {
        final source = widget.source;
        final data = source.data;

        if (data == null) {
          if (source.failure != null) {
            return SoloErrorState(
              failure: source.failure!,
              onRetry: source.load,
            );
          }

          return SoloLoadingIndicator(message: widget.loadingMessage);
        }

        if (widget.isEmpty?.call(data) ?? false) {
          return RefreshIndicator(
            onRefresh: source.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: 360,
                  child: SoloEmptyState(
                    title: widget.emptyTitle,
                    message: widget.emptyMessage,
                    actionLabel: widget.emptyActionLabel,
                    onAction: widget.onEmptyAction,
                  ),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: source.load,
          child: widget.builder(context, data),
        );
      },
    );
  }
}
