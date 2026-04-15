import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../providers/app_state.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _urlCtrl;
  late TextEditingController _keyCtrl;
  late TextEditingController _secretCtrl;

  String? _selectedPrinter;
  double _labelWidth = 57;
  double _labelHeight = 32;
  int _labelColumns = 1;
  int _darkness = 8;
  double _speed = 4;
  String _printMode = 'tspl';
  double _labelGap = 2;
  double _pageWidth = 0;
  double _xOffset = 0;
  bool _allowMultiline = false;
  bool _allowPrice = false;
  String _version = '';

  bool _showSecret = false;

  bool _testing = false;
  bool _saving = false;
  String? _testResult;
  bool _testSuccess = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    _urlCtrl = TextEditingController(text: state.baseUrl);
    _keyCtrl = TextEditingController(text: state.apiKey);
    _secretCtrl = TextEditingController(text: state.apiSecret);
    _selectedPrinter = state.selectedPrinter.isEmpty
        ? null
        : state.selectedPrinter;
    _labelWidth = state.labelWidth;
    _labelHeight = state.labelHeight;
    _labelColumns = state.labelColumns;
    _darkness = state.darkness;
    _speed = state.printSpeed;
    _printMode = state.printMode;
    _labelGap = state.labelGap;
    _pageWidth = state.pageWidth;
    _xOffset = state.xOffset;
    _allowMultiline = state.allowMultiline;
    _allowPrice = state.allowPrice;
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    final info = await PackageInfo.fromPlatform();
    setState(() {
      _version = '${info.version}+${info.buildNumber}';
    });
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    _secretCtrl.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _testing = true;
      _testResult = null;
    });

    final state = context.read<AppState>();
    state.apiService.configure(
      baseUrl: _urlCtrl.text.trim(),
      apiKey: _keyCtrl.text.trim(),
      apiSecret: _secretCtrl.text.trim(),
    );

    final ok = await state.apiService.testConnection();
    setState(() {
      _testing = false;
      _testSuccess = ok;
      _testResult = ok
          ? 'Connection successful ✓'
          : 'Connection failed – check URL and credentials.';
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    await context.read<AppState>().saveSettings(
      baseUrl: _urlCtrl.text.trim(),
      apiKey: _keyCtrl.text.trim(),
      apiSecret: _secretCtrl.text.trim(),
      printer: _selectedPrinter ?? '',
      width: _labelWidth,
      height: _labelHeight,
      columns: _labelColumns,
      darkness: _darkness,
      speed: _speed,
      printMode: _printMode,
      labelGap: _labelGap,
      pageWidth: _pageWidth,
      xOffset: _xOffset,
      multiline: _allowMultiline,
      price: _allowPrice,
    );

    setState(() => _saving = false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Settings saved'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            FilledButton.tonal(onPressed: _save, child: const Text('Save')),
          const SizedBox(width: 12),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // ── ERPNext API ────────────────────────────────────────────────
            _sectionHeader('Setup API', Icons.cloud_outlined),
            const SizedBox(height: 12),
            TextFormField(
              controller: _urlCtrl,
              decoration: const InputDecoration(
                labelText: 'Base URL Dashboard',
                hintText: 'https://domain.com',
                prefixIcon: Icon(Icons.link),
              ),
              validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _keyCtrl,
              decoration: const InputDecoration(
                labelText: 'API Key',
                prefixIcon: Icon(Icons.key_outlined),
              ),
              validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _secretCtrl,
              obscureText: !_showSecret,
              decoration: InputDecoration(
                labelText: 'API Secret',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(
                    _showSecret
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => _showSecret = !_showSecret),
                ),
              ),
              validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton.icon(
                  icon: _testing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.wifi_outlined),
                  label: const Text('Test Connection'),
                  onPressed: _testing ? null : _testConnection,
                ),
                const SizedBox(width: 12),
                if (_testResult != null)
                  Expanded(
                    child: Text(
                      _testResult!,
                      style: TextStyle(
                        color: _testSuccess ? Colors.green : colorScheme.error,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 28),
            const Divider(),
            const SizedBox(height: 20),

            // ── Printer ────────────────────────────────────────────────────
            _sectionHeader('Printer', Icons.print_outlined),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    // ignore: deprecated_member_use
                    value: _selectedPrinter,
                    decoration: const InputDecoration(
                      labelText: 'Select Printer',
                      prefixIcon: Icon(Icons.print_outlined),
                    ),
                    items: state.availablePrinters
                        .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                        .toList(),
                    onChanged: (v) => setState(() => _selectedPrinter = v),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'Select a printer' : null,
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.outlined(
                  tooltip: 'Refresh printer list',
                  icon: const Icon(Icons.refresh),
                  onPressed: () => context.read<AppState>().refreshPrinters(),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Print mode selector
            DropdownButtonFormField<String>(
              value: _printMode,
              decoration: const InputDecoration(
                labelText: 'Print Mode',
                prefixIcon: Icon(Icons.settings_ethernet_outlined),
                helperText: 'TSPL: Postek, TSC, Godex | GDI: Niimbot, others',
              ),
              items: const [
                DropdownMenuItem(
                  value: 'tspl',
                  child: Text('TSPL (Raw Command)'),
                ),
                DropdownMenuItem(
                  value: 'gdi',
                  child: Text('GDI (Image/Driver)'),
                ),
              ],
              onChanged: (v) => setState(() => _printMode = v ?? 'tspl'),
            ),

            const SizedBox(height: 28),
            const Divider(),
            const SizedBox(height: 20),

            // ── Label size ─────────────────────────────────────────────────
            _sectionHeader('Label Size', Icons.crop_outlined),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: _labelWidth.toString(),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Width (mm)',
                      suffixText: 'mm',
                    ),
                    onChanged: (v) =>
                        _labelWidth = double.tryParse(v) ?? _labelWidth,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    initialValue: _labelHeight.toString(),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Height (mm)',
                      suffixText: 'mm',
                    ),
                    onChanged: (v) =>
                        _labelHeight = double.tryParse(v) ?? _labelHeight,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              initialValue: _labelColumns,
              decoration: const InputDecoration(
                labelText: 'Per-row Layout (Columns)',
                prefixIcon: Icon(Icons.view_column_outlined),
              ),
              items: [1, 2, 3]
                  .map(
                    (c) => DropdownMenuItem(
                      value: c,
                      child: Text('$c Column${c > 1 ? 's' : ''}'),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _labelColumns = v ?? 1),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: _labelGap.toString(),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Label Gap (mm)',
                      suffixText: 'mm',
                      helperText: 'Space between labels',
                    ),
                    onChanged: (v) =>
                        _labelGap = double.tryParse(v) ?? _labelGap,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    initialValue: _pageWidth > 0 ? _pageWidth.toString() : '',
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Total Paper Width (mm)',
                      suffixText: 'mm',
                      hintText: 'Auto',
                      helperText: '0 or empty = auto',
                    ),
                    onChanged: (v) => _pageWidth = double.tryParse(v) ?? 0,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              initialValue: _xOffset.toString(),
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Manual X-Offset (mm)',
                suffixText: 'mm',
                helperText: 'Positive = move right, Negative = move left',
                prefixIcon: Icon(Icons.horizontal_distribute_outlined),
              ),
              onChanged: (v) => _xOffset = double.tryParse(v) ?? _xOffset,
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              title: const Text('Print Name 2 Lines'),
              subtitle: const Text('Allow more vertical space if text is long'),
              value: _allowMultiline,
              onChanged: (v) => setState(() {
                _allowMultiline = v;
                if (v) _allowPrice = false;
              }),
              contentPadding: EdgeInsets.zero,
            ),
            SwitchListTile(
              title: const Text('Print Price'),
              subtitle: const Text('Allow price if label with price'),
              value: _allowPrice,
              onChanged: (v) => setState(() {
                _allowPrice = v;
                if (v) _allowMultiline = false;
              }),
              contentPadding: EdgeInsets.zero,
            ),

            // ── Print quality ──────────────────────────────────────────────
            _sectionHeader('Print Quality', Icons.tune_outlined),
            const SizedBox(height: 16),
            Row(
              children: [
                const SizedBox(width: 8),
                const Text('Darkness'),
                const SizedBox(width: 8),
                Expanded(
                  child: Slider(
                    value: _darkness.toDouble(),
                    min: 0,
                    max: 15,
                    divisions: 15,
                    label: _darkness.toString(),
                    onChanged: (v) => setState(() => _darkness = v.toInt()),
                  ),
                ),
                SizedBox(
                  width: 28,
                  child: Text('$_darkness', textAlign: TextAlign.right),
                ),
              ],
            ),
            Row(
              children: [
                const SizedBox(width: 8),
                const Text('Speed'),
                const SizedBox(width: 8),
                Expanded(
                  child: Slider(
                    value: _speed,
                    min: 1,
                    max: 12,
                    divisions: 11,
                    label: _speed.toStringAsFixed(0),
                    onChanged: (v) => setState(() => _speed = v),
                  ),
                ),
                SizedBox(
                  width: 28,
                  child: Text(
                    _speed.toStringAsFixed(0),
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),
            Center(
              child: Text(
                'Version $_version',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, IconData icon) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: colorScheme.primary,
          ),
        ),
      ],
    );
  }
}
