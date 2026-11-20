import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/dismiss_keyboard.dart';
import '../models/market_catalog_view.dart';

class MarketSearchField extends StatefulWidget {
  const MarketSearchField({
    super.key,
    required this.controller,
    required this.onInput,
    required this.onSearch,
    this.filledColor = AppColors.surfaceDim,
  });

  final TextEditingController controller;
  final ValueChanged<String> onInput;
  final ValueChanged<String> onSearch;
  final Color filledColor;

  @override
  State<MarketSearchField> createState() => _MarketSearchFieldState();
}

class _MarketSearchFieldState extends State<MarketSearchField> {
  Timer? _timer;

  void _applySearch() {
    _timer?.cancel();
    widget.onSearch(widget.controller.text);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.controller,
    builder: (context, value, _) => TextField(
      controller: widget.controller,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) {
        _applySearch();
        chiudiTastiera();
      },
      onChanged: (input) {
        widget.onInput(input);
        _timer?.cancel();
        _timer = Timer(const Duration(milliseconds: 220), _applySearch);
      },
      decoration: InputDecoration(
        hintText: 'Cerca per nome...',
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: AppColors.brandBlue,
        ),
        suffixIcon: value.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Cancella ricerca',
                onPressed: () {
                  widget.controller.clear();
                  widget.onInput('');
                  _applySearch();
                },
                icon: const Icon(Icons.close_rounded),
              ),
        filled: true,
        fillColor: widget.filledColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide.none,
        ),
      ),
    ),
  );
}

class MarketTierFilter extends StatelessWidget {
  const MarketTierFilter({
    super.key,
    required this.tiers,
    required this.selected,
    required this.onSelected,
  });

  final List<String> tiers;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    if (tiers.isEmpty) return const SizedBox.shrink();
    return DropdownButton<String>(
      isExpanded: true,
      value: tiers.contains(selected) ? selected : '',
      items: [
        const DropdownMenuItem(value: '', child: Text('Tutte le fasce')),
        for (final tier in tiers)
          DropdownMenuItem(value: tier, child: Text('Fascia $tier')),
      ],
      onChanged: (value) => onSelected(value == '' ? null : value),
    );
  }
}

class MarketPriceFilter extends StatelessWidget {
  const MarketPriceFilter({
    super.key,
    required this.bounds,
    required this.selected,
    required this.onSelected,
  });

  final MarketPriceRange bounds;
  final MarketPriceRange? selected;
  final ValueChanged<MarketPriceRange?> onSelected;

  @override
  Widget build(BuildContext context) {
    if (bounds.min == bounds.max) return const SizedBox.shrink();
    final min = (selected?.min ?? bounds.min).clamp(bounds.min, bounds.max);
    final max = (selected?.max ?? bounds.max).clamp(min, bounds.max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Prezzo · $min–$max FP', style: AppNumeric.price),
        RangeSlider(
          values: RangeValues(min.toDouble(), max.toDouble()),
          min: bounds.min.toDouble(),
          max: bounds.max.toDouble(),
          divisions: math.min(bounds.max - bounds.min, 100),
          labels: RangeLabels('$min FP', '$max FP'),
          semanticFormatterCallback: (value) => '${value.round()} FP',
          onChanged: (range) {
            final start = range.start.round();
            final end = range.end.round();
            onSelected(
              start == bounds.min && end == bounds.max
                  ? null
                  : (min: start, max: end),
            );
          },
        ),
      ],
    );
  }
}

class MarketNextPage extends StatelessWidget {
  const MarketNextPage({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
    child: Center(
      child: TextButton(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
        onPressed: onPressed,
        child: const Text('Mostra altri atleti'),
      ),
    ),
  );
}
