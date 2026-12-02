import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'api_service.dart';
import 'main.dart';

/// Secure one-time invitation code. No automated email provider is configured.
class InviteClientScreen extends StatefulWidget {
  const InviteClientScreen({super.key});
  @override
  State<InviteClientScreen> createState() => _InviteClientScreenState();
}

class _InviteClientScreenState extends State<InviteClientScreen> {
  final email = TextEditingController();
  bool busy = false;
  String? code;
  String? error;
  @override
  void dispose() { email.dispose(); super.dispose(); }

  Future<void> invite() async {
    if (busy || !email.text.contains('@')) {
      if (!busy) setState(() => error = 'Enter the new client’s email address.');
      return;
    }
    setState(() { busy = true; error = null; code = null; });
    try {
      final data = await ApiService.instance.inviteClient(email.text);
      if (mounted) setState(() => code = data['invitation_code']?.toString());
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Invite a new client')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Invite a client', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      const Text('Generate a private invitation code for a client who does not yet have an account. The code expires after 7 days and can be used once. Email sending is not automated.'),
      const SizedBox(height: 18),
      TextField(controller: email, keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(labelText: 'Client email', prefixIcon: Icon(Icons.mail_outline))),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: const TextStyle(color: Colors.red))),
      const SizedBox(height: 14),
      FilledButton.icon(onPressed: busy ? null : invite,
        icon: const Icon(Icons.person_add_alt_1), label: Text(busy ? 'Creating…' : 'Generate invitation')),
      if (code != null) ...[
        const SizedBox(height: 24),
        const Text('Invitation created', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        const Text('Share this code privately. The client selects Client → Create account and enters it using the same email address.'),
        const SizedBox(height: 10),
        SelectableText(code!, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: () => Clipboard.setData(ClipboardData(text: code!)),
          icon: const Icon(Icons.copy), label: const Text('Copy invitation code')),
      ],
    ]),
  );
}

class LawyerDiscoveryScreen extends StatefulWidget {
  const LawyerDiscoveryScreen({super.key});
  @override
  State<LawyerDiscoveryScreen> createState() => _LawyerDiscoveryScreenState();
}

class _LawyerDiscoveryScreenState extends State<LawyerDiscoveryScreen> {
  String category = 'All';
  late Future<List<Map<String, dynamic>>> result;
  static const categories = ['All', 'Civil', 'Criminal', 'Family', 'Consumer', 'Property', 'Employment', 'Commercial'];
  @override
  void initState() { super.initState(); load(); }
  void load() { result = ApiService.instance.discoverLawyers(category == 'All' ? '' : category); }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Discover lawyers')),
    body: ListView(padding: const EdgeInsets.all(18), children: [
      const Text('Find a lawyer by case category', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      const Text('Directory of registered lawyers. Case counts reflect tracked records, not verified wins or success rates. Demo accounts are labelled.'),
      const SizedBox(height: 14),
      DropdownButtonFormField<String>(
        initialValue: category,
        decoration: const InputDecoration(labelText: 'Case category'),
        items: categories.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
        onChanged: (v) { if (v != null) setState(() { category = v; load(); }); },
      ),
      const SizedBox(height: 12),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: result,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return snapshot.hasError ? Text('Could not load lawyers: ${snapshot.error}')
              : const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()));
          }
          if (snapshot.data!.isEmpty) return const Text('No registered lawyers found.');
          return Column(children: snapshot.data!.map((lawyer) => Card(
            child: Padding(padding: const EdgeInsets.all(16), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text(lawyer['name']?.toString() ?? 'Lawyer', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
                if (lawyer['demo_profile'] == true) const Chip(label: Text('DEMO'))]),
              Text('Specialization: ${lawyer['specialization'] ?? 'General practice'}'),
              const SizedBox(height: 6),
              Text('Tracked cases: ${lawyer['tracked_cases'] ?? 0} • Concluded cases: ${lawyer['concluded_cases'] ?? 0}', style: const TextStyle(color: muted)),
              if (lawyer['category_match'] == true) const Padding(padding: EdgeInsets.only(top: 8), child: Text('Matches selected category', style: TextStyle(color: navy, fontWeight: FontWeight.w600))),
            ])),
          )).toList());
        },
      ),
    ]),
  );
}
