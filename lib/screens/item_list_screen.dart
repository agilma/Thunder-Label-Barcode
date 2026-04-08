import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/item.dart';
import '../providers/app_state.dart';
import '../widgets/item_card.dart';
import 'print_preview_screen.dart';

class ItemListScreen extends StatefulWidget {
  const ItemListScreen({super.key});

  @override
  State<ItemListScreen> createState() => _ItemListScreenState();
}

class _ItemListScreenState extends State<ItemListScreen> {
  final _searchCtrl = TextEditingController();
  final _brandCtrl = TextEditingController();
  final _categoryCtrl = TextEditingController();
  Timer? _debounce;

  List<Item> _items = [];
  bool _loading = false;
  String? _error;
  int _offset = 0;
  bool _hasMore = true;
  static const _limit = 100;

  bool _showFilters = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadItems());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _brandCtrl.dispose();
    _categoryCtrl.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _loadItems({bool reset = false}) async {
    if (_loading) return;

    if (reset) {
      _offset = 0;
      _hasMore = true;
    }

    setState(() {
      _loading = true;
      _error = null;
      if (reset) _items = [];
    });

    try {
      final state = context.read<AppState>();

      // Prevent API call if settings are not configured yet
      if (!state.isConfigured) {
        setState(() {
          _loading = false;
          _error = 'Please configure ERPNext API in Settings first.';
        });
        return;
      }

      final results = await state.apiService.fetchItems(
        search: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
        brand: _brandCtrl.text.trim().isEmpty ? null : _brandCtrl.text.trim(),
        itemGroup: _categoryCtrl.text.trim().isEmpty ? null : _categoryCtrl.text.trim(),
        limit: _limit,
        offset: _offset,
      );

      setState(() {
        if (reset) {
          _items = results;
        } else {
          _items.addAll(results);
        }
        _offset += results.length;
        _hasMore = results.length == _limit;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      _loadItems(reset: true);
    });
  }

  void _openPreview(Item item) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PrintPreviewScreen(item: item),
      ),
    );
  }

  void _quickPrint(Item item) {
    final state = context.read<AppState>();
    if (!state.isConfigured) {
      _showConfigWarning();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PrintPreviewScreen(item: item, autoPrint: true),
      ),
    );
  }

  void _showConfigWarning() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Please configure API and printer in Settings first.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Items'),
        actions: [
          IconButton(
            icon: Icon(_showFilters ? Icons.filter_alt_off : Icons.filter_alt),
            tooltip: 'Toggle Filters',
            onPressed: () => setState(() => _showFilters = !_showFilters),
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(_showFilters ? 130 : 64),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: SearchBar(
                  controller: _searchCtrl,
                  hintText: 'Search items by name or code…',
                  leading: const Icon(Icons.search),
                  trailing: [
                    if (_searchCtrl.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          _loadItems(reset: true);
                        },
                      ),
                  ],
                  onChanged: _onSearchChanged,
                ),
              ),
              if (_showFilters)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _brandCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Filter Brand...',
                            prefixIcon: Icon(Icons.branding_watermark_outlined, size: 20),
                            contentPadding: EdgeInsets.symmetric(vertical: 0),
                          ),
                          onChanged: _onSearchChanged,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _categoryCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Filter Category...',
                            prefixIcon: Icon(Icons.folder_outlined, size: 20),
                            contentPadding: EdgeInsets.symmetric(vertical: 0),
                          ),
                          onChanged: _onSearchChanged,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      body: _buildBody(colorScheme),
    );
  }

  Widget _buildBody(ColorScheme colorScheme) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_outlined,
                  size: 56, color: colorScheme.error),
              const SizedBox(height: 12),
              Text(
                'Failed to load items',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
                onPressed: () => _loadItems(reset: true),
              ),
            ],
          ),
        ),
      );
    }

    if (_loading && _items.isEmpty) {
      return ListView.builder(
        itemCount: 10,
        itemBuilder: (_, __) => const _ItemSkeletonCard(),
      );
    }

    if (_items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inventory_2_outlined,
                size: 56, color: colorScheme.outline),
            const SizedBox(height: 12),
            const Text('No items found'),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadItems(reset: true),
      child: ListView.builder(
        itemCount: _items.length + (_hasMore ? 1 : 0),
        itemBuilder: (ctx, i) {
          if (i == _items.length) {
            // Load more trigger button
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              child: Center(
                child: _loading
                    ? const CircularProgressIndicator()
                    : FilledButton.tonalIcon(
                        onPressed: _loadItems,
                        icon: const Icon(Icons.download),
                        label: const Text('Load More'),
                      ),
              ),
            );
          }
          return ItemCard(
            item: _items[i],
            onTap: () => _openPreview(_items[i]),
            onPrintQuick: () => _quickPrint(_items[i]),
          );
        },
      ),
    );
  }
}

class _ItemSkeletonCard extends StatefulWidget {
  const _ItemSkeletonCard();

  @override
  State<_ItemSkeletonCard> createState() => _ItemSkeletonCardState();
}

class _ItemSkeletonCardState extends State<_ItemSkeletonCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.2, end: 0.5).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) {
        final shimmerColor = colorScheme.outlineVariant.withOpacity(_anim.value);
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colorScheme.outlineVariant.withOpacity(0.3)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: shimmerColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(width: 150, height: 16, color: shimmerColor),
                      const SizedBox(height: 8),
                      Container(width: 100, height: 12, color: shimmerColor),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: shimmerColor),
              ],
            ),
          ),
        );
      },
    );
  }
}
