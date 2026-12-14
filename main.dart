import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const FaisalTatkalApp());

class FaisalTatkalApp extends StatelessWidget {
  const FaisalTatkalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Faisal AI Tatkal',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF1257A6), useMaterial3: true),
      home: const HomePage(),
    );
  }
}

class Passenger {
  String name;
  String age;
  String gender;
  String berth;
  Passenger({required this.name, required this.age, required this.gender,
    required this.berth});

  Map<String, dynamic> toJson() => {
    'name': name, 'age': age, 'gender': gender, 'berth': berth,
  };

  factory Passenger.fromJson(Map<String, dynamic> j) => Passenger(
    name: j['name'] ?? '', age: j['age'] ?? '', gender: j['gender'] ?? 'Male',
    berth: j['berth'] ?? 'No preference',
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const storage = FlutterSecureStorage();
  final List<Passenger> passengers = [];
  final from = TextEditingController(text: 'Hatia (HTE)');
  final to = TextEditingController(text: 'Pune (PUNE)');
  final journeyDate = TextEditingController();
  final trainName = TextEditingController();
  final trainNumber = TextEditingController();
  String travelClass = '3A';
  String quota = 'Tatkal';
  bool selectedTrainLocked = true;
  final Set<int> selectedPassengerIndexes = {};
  String status = 'Passenger profiles are stored securely on this device.';
  bool loading = true;
  Timer? _ticker;
  String countdownText = 'Choose a journey date to calculate the Tatkal opening time.';
  String apiBaseUrl = '';
  String apiToken = '';
  bool availabilityLoading = false;
  String availabilityResult = 'Live availability is not connected yet. Add an authorised API backend in Settings.';

  @override
  void initState() {
    super.initState();
    _loadPassengers();
    _loadApiSettings();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _updateCountdown());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    from.dispose();
    to.dispose();
    journeyDate.dispose();
    trainName.dispose();
    trainNumber.dispose();
    super.dispose();
  }

  void _updateCountdown() {
    if (journeyDate.text.isEmpty) return;
    try {
      final parts = journeyDate.text.split('-');
      final journey = DateTime(int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
      final hour = (travelClass == 'SL') ? 11 : 10;
      final opening = DateTime(journey.year, journey.month, journey.day)
          .subtract(const Duration(days: 1)).add(Duration(hours: hour));
      final diff = opening.difference(DateTime.now());
      String value;
      if (diff.inSeconds <= 0) {
        value = 'Scheduled Tatkal opening time has passed. Check current IRCTC availability.';
      } else {
        final d = diff.inDays;
        final h = diff.inHours % 24;
        final m = diff.inMinutes % 60;
        final sec = diff.inSeconds % 60;
        value = 'Tatkal opening in ${d}d ${h}h ${m}m ${sec}s';
      }
      if (mounted && value != countdownText) setState(() => countdownText = value);
    } catch (_) {}
  }

  Future<void> _openIrctc() async {
    final uri = Uri.parse('https://www.irctc.co.in/nget/train-search');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) setState(() => status = 'Could not open the official IRCTC website.');
    }
  }

  Future<void> _loadApiSettings() async {
    apiBaseUrl = await storage.read(key: 'availability_api_base_url') ?? '';
    apiToken = await storage.read(key: 'availability_api_token') ?? '';
    if (mounted) setState(() {});
  }

  Future<void> _configureApi() async {
    final urlController = TextEditingController(text: apiBaseUrl);
    final tokenController = TextEditingController(text: apiToken);
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Live availability API'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: urlController, keyboardType: TextInputType.url,
          decoration: const InputDecoration(labelText: 'Authorised HTTPS backend URL', hintText: 'https://your-server.example.com')),
        TextField(controller: tokenController, obscureText: true,
          decoration: const InputDecoration(labelText: 'API token (optional)', helperText: 'Stored in secure device storage; never share it.')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save'))],
    ));
    if (ok == true) {
      final value = urlController.text.trim().replaceAll(RegExp(r'/+$'), '');
      final parsed = Uri.tryParse(value);
      if (value.isNotEmpty && (parsed == null || parsed.scheme != 'https' || parsed.host.isEmpty)) {
        if (mounted) setState(() => availabilityResult = 'For safety, backend URL must be a valid HTTPS address.');
      } else {
        apiBaseUrl = value;
        apiToken = tokenController.text.trim();
        await storage.write(key: 'availability_api_base_url', value: apiBaseUrl);
        await storage.write(key: 'availability_api_token', value: apiToken);
        if (mounted) setState(() => availabilityResult = value.isEmpty ? 'API backend removed.' : 'HTTPS backend settings saved. Live data still depends on a valid authorised provider.');
      }
    }
    urlController.dispose();
    tokenController.dispose();
  }

  Future<void> _checkAvailability() async {
    if (apiBaseUrl.isEmpty) {
      setState(() => availabilityResult = 'Set an authorised API backend first using the settings icon.');
      return;
    }
    if (trainNumber.text.trim().isEmpty || journeyDate.text.trim().isEmpty || from.text.trim().isEmpty || to.text.trim().isEmpty) {
      setState(() => availabilityResult = 'Enter train number, journey date, From and To stations first.');
      return;
    }
    setState(() { availabilityLoading = true; availabilityResult = 'Checking with your configured provider…'; });
    try {
      final uri = Uri.parse('$apiBaseUrl/availability').replace(queryParameters: {
        'trainNumber': trainNumber.text.trim(), 'from': from.text.trim(), 'to': to.text.trim(),
        'journeyDate': journeyDate.text.trim(), 'travelClass': travelClass, 'quota': quota,
      });
      final headers = <String, String>{'Accept': 'application/json'};
      if (apiToken.isNotEmpty) headers['Authorization'] = 'Bearer $apiToken';
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) throw Exception('Provider returned HTTP ${response.statusCode}');
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final available = data['availability'] ?? data['status'] ?? 'Unknown';
      final seats = data['availableSeats'] ?? data['seats'] ?? 'Not supplied';
      final fare = data['fare'] ?? 'Not supplied';
      final provider = data['provider'] ?? 'Configured provider';
      setState(() => availabilityResult = 'Provider: $provider\nTrain: ${trainNumber.text.trim()} • $travelClass • $quota\nAvailability: $available\nSeats: $seats\nFare: $fare\nData is provider-supplied; confirm on IRCTC before payment.');
    } catch (e) {
      setState(() => availabilityResult = 'Availability request failed: $e\nCheck your backend URL and provider configuration.');
    } finally {
      if (mounted) setState(() => availabilityLoading = false);
    }
  }

  Future<void> _loadPassengers() async {
    try {
      final raw = await storage.read(key: 'passenger_profiles');
      if (raw != null) {
        final decoded = jsonDecode(raw) as List;
        passengers.addAll(decoded.map((e) => Passenger.fromJson(Map<String, dynamic>.from(e))));
      }
    } catch (_) {
      status = 'Could not read saved profiles. You can add them again.';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _savePassengers() async {
    await storage.write(
      key: 'passenger_profiles',
      value: jsonEncode(passengers.map((p) => p.toJson()).toList()),
    );
    if (mounted) setState(() => status = 'Saved securely on this device.');
  }

  Future<void> _addPassenger() async {
    final name = TextEditingController();
    final age = TextEditingController();
    String gender = 'Male';
    String berth = 'No preference';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
        title: const Text('Add passenger profile'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Full name as per ID')),
          TextField(controller: age, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Age')),
          DropdownButtonFormField<String>(value: gender, decoration: const InputDecoration(labelText: 'Gender'),
            items: ['Male', 'Female', 'Other'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: (v) => refresh(() => gender = v ?? 'Male')),
          DropdownButtonFormField<String>(value: berth, decoration: const InputDecoration(labelText: 'Berth preference'),
            items: ['No preference', 'Lower', 'Middle', 'Upper', 'Side Lower', 'Side Upper']
              .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: (v) => refresh(() => berth = v ?? 'No preference')),
          const Text('Aadhaar details are intentionally not collected in this prototype.', style: TextStyle(fontSize: 12)),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save profile')),
        ],
      )),
    );
    if (ok == true) {
      if (name.text.trim().isEmpty || int.tryParse(age.text) == null) {
        setState(() => status = 'Please enter a passenger name and valid age.');
      } else {
        setState(() => passengers.add(Passenger(
          name: name.text.trim(), age: age.text.trim(), gender: gender,
          berth: berth,
        )));
        await _savePassengers();
      }
    }
    name.dispose(); age.dispose();
  }

  Future<void> _deletePassenger(int index) async {
    setState(() {
      passengers.removeAt(index);
      selectedPassengerIndexes.clear();
    });
    await _savePassengers();
  }

  Future<void> _editPassenger(int index) async {
    final p = passengers[index];
    final name = TextEditingController(text: p.name);
    final age = TextEditingController(text: p.age);
    String gender = p.gender;
    String berth = p.berth;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AlertDialog(
        title: const Text('Edit passenger profile'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Full name as per ID')),
          TextField(controller: age, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Age')),
          DropdownButtonFormField<String>(value: gender, decoration: const InputDecoration(labelText: 'Gender'),
            items: ['Male', 'Female', 'Other'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: (v) => refresh(() => gender = v ?? gender)),
          DropdownButtonFormField<String>(value: berth, decoration: const InputDecoration(labelText: 'Berth preference'),
            items: ['No preference', 'Lower', 'Middle', 'Upper', 'Side Lower', 'Side Upper']
              .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: (v) => refresh(() => berth = v ?? berth)),
        ])),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save changes'))],
      ),
    ));
    if (ok == true) {
      if (name.text.trim().isEmpty || int.tryParse(age.text) == null) {
        setState(() => status = 'Please enter a passenger name and valid age.');
      } else {
        setState(() { passengers[index] = Passenger(name: name.text.trim(), age: age.text.trim(), gender: gender, berth: berth); });
        await _savePassengers();
      }
    }
    name.dispose(); age.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now, lastDate: now.add(const Duration(days: 365)));
    if (picked != null) {
      journeyDate.text = '${picked.day.toString().padLeft(2, '0')}-'
        '${picked.month.toString().padLeft(2, '0')}-${picked.year}';
      _updateCountdown();
      setState(() {});
    }
  }

  Widget _section(String title, Widget child) => Card(
    margin: const EdgeInsets.only(bottom: 14),
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Text(title, style: Theme.of(context).textTheme.titleMedium), const SizedBox(height: 12), child],
    )),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Faisal AI Tatkal'), actions: [
        IconButton(tooltip: 'Availability API settings', onPressed: _configureApi, icon: const Icon(Icons.settings)),
        IconButton(tooltip: 'About', onPressed: () => showAboutDialog(context: context,
          applicationName: 'Faisal AI Tatkal', applicationVersion: '0.5 secure API connector prototype',
          children: const [Text('Booking assistant prototype. It does not log in to IRCTC or issue tickets.')]),
          icon: const Icon(Icons.info_outline)),
      ]),
      body: loading ? const Center(child: CircularProgressIndicator()) : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(18)),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Tatkal-first booking assistant', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              SizedBox(height: 6),
              Text('Save passenger profiles and prepare your journey before the booking window opens.'),
            ]),
          ),
          const SizedBox(height: 14),
          _section('Journey details', Column(children: [
            TextField(controller: from, decoration: const InputDecoration(labelText: 'From station')),
            TextField(controller: to, decoration: const InputDecoration(labelText: 'To station')),
            TextField(controller: journeyDate, readOnly: true, onTap: _pickDate,
              decoration: const InputDecoration(labelText: 'Journey date', suffixIcon: Icon(Icons.calendar_month))),
            TextField(controller: trainName, decoration: const InputDecoration(labelText: 'Your selected train name')),
            TextField(controller: trainNumber, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Selected train number')),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Lock booking to this train only'),
              subtitle: const Text('No automatic switch to another train'),
              value: selectedTrainLocked,
              onChanged: (v) => setState(() => selectedTrainLocked = v),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(value: travelClass, decoration: const InputDecoration(labelText: 'Class'),
              items: {'1A':'1AC', '2A':'2AC', '3A':'3AC', '3E':'3E', 'SL':'Sleeper'}
                .entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
              onChanged: (v) => setState(() => travelClass = v ?? '3A')),
            DropdownButtonFormField<String>(value: quota, decoration: const InputDecoration(labelText: 'Quota'),
              items: ['Tatkal', 'General'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: (v) => setState(() => quota = v ?? 'Tatkal')),
          ])),
          _section('Saved passengers (${passengers.length})', Column(children: [
            if (passengers.isEmpty)
              const Align(alignment: Alignment.centerLeft, child: Text('No profiles saved yet. Add each passenger separately.')),
            ...passengers.asMap().entries.map((entry) {
              final p = entry.value;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Checkbox(
                  value: selectedPassengerIndexes.contains(entry.key),
                  onChanged: (checked) => setState(() {
                    if (checked == true) { selectedPassengerIndexes.add(entry.key); }
                    else { selectedPassengerIndexes.remove(entry.key); }
                  }),
                ),
                title: Text(p.name),
                subtitle: Text('${p.age} • ${p.gender} • ${p.berth}'),
                trailing: Wrap(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(tooltip: 'Edit passenger', icon: const Icon(Icons.edit_outlined), onPressed: () => _editPassenger(entry.key)),
                  IconButton(tooltip: 'Delete passenger', icon: const Icon(Icons.delete_outline), onPressed: () => _deletePassenger(entry.key)),
                ]),
              );
              /* return CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: selectedPassengerIndexes.contains(entry.key),
                onChanged: (checked) => setState(() {
                  if (checked == true) { selectedPassengerIndexes.add(entry.key); }
                  else { selectedPassengerIndexes.remove(entry.key); }
                }),
                secondary: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(p.name),
                subtitle: Text('${p.age} • ${p.gender} • ${p.berth}'),
                controlAffinity: ListTileControlAffinity.leading,
              ); */
            }),
            const SizedBox(height: 8),
            Align(alignment: Alignment.centerLeft,
              child: Text('${selectedPassengerIndexes.length} passenger(s) selected for this journey')),
            SizedBox(width: double.infinity, child: OutlinedButton.icon(
              onPressed: _addPassenger, icon: const Icon(Icons.person_add_alt_1), label: const Text('Add passenger'))),
          ])),
          _section('Live train availability', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(apiBaseUrl.isEmpty ? 'Provider: Not configured' : 'Provider backend: configured'),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: availabilityLoading ? null : _checkAvailability,
              icon: availabilityLoading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.search),
              label: Text(availabilityLoading ? 'Checking…' : 'Check live availability'))),
            const SizedBox(height: 10),
            SelectableText(availabilityResult, style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 6),
            const Text('Requires an authorised provider backend exposing GET /availability. No live data is shown until a valid provider is connected.', style: TextStyle(fontSize: 11)),
          ])),
          _section('Tatkal timing reminder', const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('AC classes: 10:00 AM • Non-AC classes: 11:00 AM'),
            SizedBox(height: 6),
            Text('Tatkal usually opens one day before the train departs from its originating station. Confirm the applicable date and current rules on IRCTC before booking.',
              style: TextStyle(fontSize: 12)),
          ])),
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Tatkal countdown', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(countdownText),
          ]))),
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: _openIrctc, icon: const Icon(Icons.open_in_new), label: const Text('Open official IRCTC booking page')),
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: () {
            final validTrain = trainName.text.trim().isNotEmpty && trainNumber.text.trim().isNotEmpty;
            if (from.text.trim().isEmpty || to.text.trim().isEmpty ||
                journeyDate.text.trim().isEmpty || !validTrain ||
                selectedPassengerIndexes.isEmpty) {
              setState(() => status = 'Enter journey date, selected train name/number and select at least one passenger.');
              return;
            }
            final chosen = selectedPassengerIndexes
                .where((i) => i >= 0 && i < passengers.length)
                .map((i) => passengers[i].name).join(', ');
            setState(() => status =
              'Prepared: ${trainName.text.trim()} (${trainNumber.text.trim()}) • $travelClass • $quota • Passengers: $chosen • '
              '${selectedTrainLocked ? 'Train locked: no alternate train' : 'Train lock off'}. '
              'No ticket has been booked.');
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Journey prepared — booking is not submitted.')));
          }, icon: const Icon(Icons.bolt), label: const Text('Prepare Tatkal booking')),
          const SizedBox(height: 10),
          Text(status, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 20),
          const Text('Safety: This prototype does not store Aadhaar numbers, passwords, OTPs or payment data. It does not bypass CAPTCHA, queue controls or IRCTC rules. Ticket booking requires an authorised integration and your own verification/payment.',
            style: TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}
