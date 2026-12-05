import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:traccar_client_sdk/traccar_client_sdk.dart';
import 'package:traccar_manager/tracking/tracking_service.dart';
import 'package:traccar_manager/tracking/tracking_settings.dart';

class TrackingScreen extends StatefulWidget {
  const TrackingScreen({super.key, this.service, this.initialSettings});

  final TrackingController? service;
  final TrackingSettings? initialSettings;

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen>
    with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _server = TextEditingController();
  final _device = TextEditingController();
  final _distance = TextEditingController();
  final _interval = TextEditingController();
  final _angle = TextEditingController();
  final _heartbeat = TextEditingController();
  late final TrackingController _service;
  Accuracy _accuracy = Accuracy.medium;
  bool _buffer = true;
  bool _wakeLock = false;
  bool _preferPlatformProviders = false;
  bool _stopDetection = true;
  bool _tracking = false;
  bool _loading = true;
  bool _busy = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? TrackingService();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _server.dispose();
    _device.dispose();
    _distance.dispose();
    _interval.dispose();
    _angle.dispose();
    _heartbeat.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !_loading &&
        !_busy &&
        _loadError == null) {
      _refreshTracking();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final settings = widget.initialSettings ?? await _service.loadSettings();
      final tracking = await _service.isTracking();
      if (!mounted) return;
      _server.text = settings.serverUrl;
      _device.text = settings.deviceId;
      _distance.text = settings.distanceMeters.toString();
      _interval.text = settings.intervalSeconds.toString();
      _angle.text = settings.angleDegrees.toString();
      _heartbeat.text = settings.heartbeatIntervalSeconds.toString();
      setState(() {
        _accuracy = settings.accuracy;
        _buffer = settings.buffer;
        _wakeLock = settings.wakeLock;
        _preferPlatformProviders = settings.preferPlatformProviders;
        _stopDetection = settings.stopDetection;
        _tracking = tracking;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Unable to load tracking settings or status: $error';
        _loading = false;
      });
    }
  }

  Future<void> _refreshTracking() async {
    try {
      final tracking = await _service.isTracking();
      if (mounted && !_busy) setState(() => _tracking = tracking);
    } catch (error) {
      if (mounted) _showError('Unable to check tracking status', error);
    }
  }

  void _showError(String message, Object error) {
    final detail =
        error is PlatformException
            ? error.message ?? error.code
            : error.toString();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$message: $detail')));
  }

  String? _validateUrl(String? value) {
    final uri = Uri.tryParse(value?.trim() ?? '');
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.userInfo.isNotEmpty) {
      return 'Enter a valid HTTP or HTTPS tracking URL.';
    }
    return null;
  }

  String? _validateNumber(String? value, {int max = 2147483647}) {
    final number = int.tryParse(value ?? '');
    if (number == null || number < 0 || number > max) {
      return 'Enter a number between 0 and $max.';
    }
    return null;
  }

  String? _validateHeartbeat(String? value) {
    final error = _validateNumber(value);
    if (error != null) return error;
    final seconds = int.parse(value!);
    return seconds > 0 && seconds < 60
        ? 'Use 0 to disable or at least 60 seconds.'
        : null;
  }

  TrackingSettings _settingsFromForm() => TrackingSettings(
    serverUrl: _server.text.trim(),
    deviceId: _device.text.trim(),
    accuracy: _accuracy,
    distanceMeters: int.parse(_distance.text),
    intervalSeconds: int.parse(_interval.text),
    angleDegrees: int.parse(_angle.text),
    heartbeatIntervalSeconds: int.parse(_heartbeat.text),
    buffer: _buffer,
    wakeLock: _wakeLock,
    preferPlatformProviders: _preferPlatformProviders,
    stopDetection: _stopDetection,
  );

  Future<void> _save({bool start = false}) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_validateNumber(_angle.text, max: 360) != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter an angle between 0 and 360 in Advanced settings.',
          ),
        ),
      );
      return;
    }
    if (_validateHeartbeat(_heartbeat.text) != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter 0 or at least 60 seconds for the heartbeat in Advanced settings.',
          ),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await _service.saveSettings(_settingsFromForm());
      if (start) await _service.start();
      final tracking = await _service.isTracking();
      if (!mounted) return;
      setState(() => _tracking = tracking);
      final message =
          start
              ? (tracking
                  ? 'Tracking started.'
                  : 'Tracking could not be confirmed as active.')
              : 'Tracking settings saved.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      _showError(
        start ? 'Unable to start tracking' : 'Unable to save settings',
        error,
      );
      try {
        final tracking = await _service.isTracking();
        if (mounted) setState(() => _tracking = tracking);
      } catch (_) {
        // Keep the existing status if the SDK cannot report it.
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stop() async {
    setState(() => _busy = true);
    try {
      await _service.stop();
      final tracking = await _service.isTracking();
      if (mounted) setState(() => _tracking = tracking);
    } catch (error) {
      if (mounted) _showError('Unable to stop tracking', error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Phone tracking')),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : _loadError != null
              ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(_loadError!),
                    ),
                    TextButton(onPressed: _load, child: const Text('Retry')),
                  ],
                ),
              )
              : Form(
                key: _formKey,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'When enabled, the app collects and sends this phone’s location to the configured tracking server, including while the app is in the background.',
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Phone tracking'),
                        subtitle: Text(_tracking ? 'On' : 'Off'),
                        value: _tracking,
                        onChanged:
                            _busy
                                ? null
                                : (enabled) =>
                                    enabled ? _save(start: true) : _stop(),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _server,
                        enabled: !_busy,
                        decoration: const InputDecoration(
                          labelText: 'Tracking server URL',
                          helperText:
                              'The location upload endpoint, which may differ from the Manager URL.',
                          helperMaxLines: 2,
                        ),
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        validator: _validateUrl,
                      ),
                      TextFormField(
                        controller: _device,
                        enabled: !_busy,
                        decoration: const InputDecoration(
                          labelText: 'Device ID',
                          helperText:
                              'Must match the unique ID of a device on your Traccar server.',
                          helperMaxLines: 2,
                        ),
                        autocorrect: false,
                        validator:
                            (value) =>
                                value == null || value.trim().isEmpty
                                    ? 'Enter a device ID.'
                                    : null,
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<Accuracy>(
                        initialValue: _accuracy,
                        decoration: InputDecoration(
                          labelText: 'Accuracy',
                          helperText:
                              _accuracy == Accuracy.highest
                                  ? 'Highest requests location updates at the maximum rate; distance, time and angle filter the positions accepted for upload.'
                                  : null,
                          helperMaxLines: 3,
                        ),
                        items:
                            Accuracy.values
                                .map(
                                  (accuracy) => DropdownMenuItem(
                                    value: accuracy,
                                    child: Text(
                                      accuracy.name[0].toUpperCase() +
                                          accuracy.name.substring(1),
                                    ),
                                  ),
                                )
                                .toList(),
                        onChanged:
                            _busy
                                ? null
                                : (value) => setState(() => _accuracy = value!),
                      ),
                      TextFormField(
                        controller: _distance,
                        enabled: !_busy,
                        decoration: const InputDecoration(
                          labelText: 'Distance (meters)',
                          helperText: '0 disables the distance filter.',
                        ),
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        validator: _validateNumber,
                      ),
                      TextFormField(
                        controller: _interval,
                        enabled: !_busy,
                        decoration: const InputDecoration(
                          labelText: 'Interval (seconds)',
                          helperText: '0 disables the time filter.',
                        ),
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        validator: _validateNumber,
                      ),
                      ExpansionTile(
                        title: const Text('Advanced'),
                        children: [
                          TextFormField(
                            controller: _angle,
                            enabled: !_busy,
                            decoration: const InputDecoration(
                              labelText: 'Angle (degrees)',
                              helperText: '0 disables the angle filter.',
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            validator:
                                (value) => _validateNumber(value, max: 360),
                          ),
                          TextFormField(
                            controller: _heartbeat,
                            enabled: !_busy,
                            decoration: const InputDecoration(
                              labelText: 'Stationary heartbeat (seconds)',
                              helperText:
                                  'Only used with stop detection. 0 disables it; otherwise use at least 60 seconds.',
                              helperMaxLines: 3,
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            validator: _validateHeartbeat,
                          ),
                          if (defaultTargetPlatform == TargetPlatform.android)
                            SwitchListTile(
                              title: const Text(
                                'Use platform location provider',
                              ),
                              subtitle: const Text(
                                'Prefer Android LocationManager over Google Play Services.',
                              ),
                              value: _preferPlatformProviders,
                              onChanged:
                                  _busy
                                      ? null
                                      : (value) => setState(
                                        () => _preferPlatformProviders = value,
                                      ),
                            ),
                          if (defaultTargetPlatform == TargetPlatform.android)
                            SwitchListTile(
                              title: const Text('Wake lock'),
                              subtitle: const Text(
                                'Keep the CPU awake while tracking (Android only).',
                              ),
                              value: _wakeLock,
                              onChanged:
                                  _busy
                                      ? null
                                      : (value) =>
                                          setState(() => _wakeLock = value),
                            ),
                          SwitchListTile(
                            title: const Text('Offline buffer'),
                            subtitle: const Text(
                              'Queue positions while offline and retry later.',
                            ),
                            value: _buffer,
                            onChanged:
                                _busy
                                    ? null
                                    : (value) =>
                                        setState(() => _buffer = value),
                          ),
                          SwitchListTile(
                            title: const Text('Stop detection'),
                            subtitle: const Text(
                              'Pause GPS while stationary to save battery.',
                            ),
                            value: _stopDetection,
                            onChanged:
                                _busy
                                    ? null
                                    : (value) =>
                                        setState(() => _stopDetection = value),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _busy ? null : () => _save(),
                        child: const Text('Save settings'),
                      ),
                    ],
                  ),
                ),
              ),
    );
  }
}
