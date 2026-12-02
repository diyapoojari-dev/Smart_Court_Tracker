import 'package:flutter/material.dart';
import 'main.dart';
import 'db.dart';
import 'api_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'login_screen.dart';
import 'people_screen.dart';
import 'notification_service.dart';

class CaseInfo {
  final String no, title, status;
  const CaseInfo(this.no, this.title, this.status);
}

final casesNotifier = ValueNotifier<List<CaseInfo>>([]);

TextStyle serif(double size, [Color color = ink]) =>
    TextStyle(fontFamily: 'serif', fontSize: size, fontWeight: FontWeight.w600, color: color);

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]} ${d.year}';

// ---------- shared widgets ----------

class AppCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  const AppCard({super.key, required this.child, this.onTap});

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(14);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: r, side: const BorderSide(color: line)),
        child: InkWell(
          borderRadius: r,
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(14), child: child),
        ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  final String text;
  const StatusChip(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    const m = <String, List<int>>{
      'Hearing soon': [0xFFF6E7C4, 0xFF6B4A06],
      'Pending': [0xFFE3E8F3, 0xFF25324F],
      'Disposed': [0xFFDDEEDF, 0xFF1E5128],
    };
    final c = m[text] ?? m['Pending']!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: Color(c[0]), borderRadius: BorderRadius.circular(99)),
      child: Text(text,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(c[1]))),
    );
  }
}

class Header extends StatelessWidget {
  final String title;
  final String? sub;
  final Widget? bottom;
  const Header({super.key, required this.title, this.sub, this.bottom});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: navy,
      padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 20, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (sub != null)
            Text(sub!, style: const TextStyle(color: Color(0xFFC9D0E0), fontSize: 13)),
          Text(title, style: serif(26, Colors.white)),
          if (bottom != null) Padding(padding: const EdgeInsets.only(top: 14), child: bottom),
        ],
      ),
    );
  }
}


class SearchField extends StatefulWidget {
  final String hint;
  final ValueChanged<String>? onChanged;
  final TextEditingController? controller;

  const SearchField(
    this.hint, {
    super.key,
    this.onChanged,
    this.controller,
  });

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  final TextEditingController _internalController = TextEditingController();

  TextEditingController get _controller =>
      widget.controller ?? _internalController;

  void _performSearch() {
    widget.onChanged?.call(_controller.text);
    FocusScope.of(context).unfocus();
  }

  void _clearSearch() {
    _controller.clear();
    widget.onChanged?.call('');
    FocusScope.of(context).unfocus();
    setState(() {});
  }

  @override
  void dispose() {
    _internalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      onChanged: (value) {
        widget.onChanged?.call(value);
        setState(() {});
      },
      onSubmitted: (_) => _performSearch(),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: IconButton(
          tooltip: 'Search',
          icon: const Icon(Icons.search),
          onPressed: _performSearch,
        ),
        suffixIcon: _controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close),
                onPressed: _clearSearch,
              ),
      ),
    );
  }
}

class CaseTile extends StatelessWidget {
  final CaseInfo c;
  const CaseTile(this.c, {super.key});

  @override
  Widget build(BuildContext context) => AppCard(
        onTap: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => DetailsScreen(c))),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.no, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(c.title, style: const TextStyle(color: muted, fontSize: 13)),
                ],
              ),
            ),
            StatusChip(c.status),
          ],
        ),
      );
}

// ---------- screens ----------

class HomeScreen extends StatefulWidget {
  final void Function(int) onTab;
  const HomeScreen({super.key, required this.onTab});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  String searchQuery = '';
  bool showAllCases = false;
  bool refreshingCases = false;

  Future<void> refreshCases() async {
    final user = currentUser;
    if (user == null || refreshingCases) return;
    setState(() => refreshingCases = true);
    try {
      await loadCasesFor(user);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not refresh cases. Check your backend connection.')),
        );
      }
    } finally {
      if (mounted) setState(() => refreshingCases = false);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> logout(BuildContext context) async {
    await NotificationService.unregisterSignedInDevice().timeout(const Duration(seconds: 3), onTimeout: () {});
    if (!context.mounted) return;
    currentUser = null;
    ApiService.instance.clearSession();
    casesNotifier.value = [];
    Navigator.pushAndRemoveUntil(
        context, MaterialPageRoute(builder: (_) => const LoginScreen()), (r) => false);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<CaseInfo>>(
      valueListenable: casesNotifier,
      builder: (context, list, _) {
        final u = currentUser;
        final upcoming = u == null ? <Hearing>[] : hearingsFor(u);
        upcoming.sort((a, b) {
          final da = parseCourtDate(a.date) ?? DateTime(2100);
          final db = parseCourtDate(b.date) ?? DateTime(2100);
          return da.compareTo(db);
        });
        final h = upcoming.isEmpty ? null : upcoming.first;
        final hc = h == null ? null : findCase(h.caseNo);
        final filteredCases = list.where((c) =>
            c.no.toLowerCase().contains(searchQuery) ||
            c.title.toLowerCase().contains(searchQuery)).toList();
        final searching = searchQuery.isNotEmpty;
        return Column(
          children: [
            Header(
                sub: u == null ? 'Smart Court Tracker' : 'Hello, ${u.name}',
                title: 'Your cases',
                bottom: SearchField(
                  'Search by case number or party',
                  controller: _searchController,
                  onChanged: (value) {
                    setState(() {
                      searchQuery = value.trim().toLowerCase();
                    });
                  },
                )),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (!searching) Container(
                    padding: const EdgeInsets.all(16),
                    decoration:
                        BoxDecoration(color: navy, borderRadius: BorderRadius.circular(14)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Next hearing',
                            style: TextStyle(color: Color(0xFFE6C27A), fontSize: 13)),
                        const SizedBox(height: 4),
                        Text(h == null ? 'No upcoming hearings' : (hc?.title ?? h.caseNo),
                            style: serif(20, Colors.white)),
                        if (h != null) ...[
                          const SizedBox(height: 4),
                          Text('${h.date}, ${h.time} · ${h.hall}',
                              style: const TextStyle(color: Colors.white, fontSize: 14)),
                        ],
                      ],
                    ),
                  ),
                  if (!searching) const SizedBox(height: 16),
                  if (!searching) Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: u?.role == 'lawyer' ? () => Navigator.push(context,
                              MaterialPageRoute(builder: (_) => const AddCaseScreen())) : null,
                          child: const Text('Add case'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                            onPressed: () => widget.onTab(3) , child: const Text('Glossary')),
                      ),
                    ],
                  ),
                  if (!searching) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.people_outline),
                      label: Text(u?.role == 'lawyer' ? 'Invite new client' : 'Discover lawyers'),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) =>
                          u?.role == 'lawyer' ? const InviteClientScreen() : const LawyerDiscoveryScreen())),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Row(children: [
                    Expanded(child: Text(searching
                        ? 'Search results (${filteredCases.length})'
                        : 'Tracked cases (${filteredCases.length})', style: serif(18))),
                    IconButton(
                      tooltip: refreshingCases ? 'Refreshing cases' : 'Refresh cases from server',
                      onPressed: refreshingCases ? null : refreshCases,
                      icon: refreshingCases
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.refresh_rounded, color: navy),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  ...filteredCases.take(searching || showAllCases ? filteredCases.length : 8)
                      .map((c) => CaseTile(c)),
                  if (!searching && filteredCases.length > 8)
                    TextButton.icon(
                      onPressed: () => setState(() => showAllCases = !showAllCases),
                      icon: Icon(showAllCases ? Icons.expand_less : Icons.expand_more),
                      label: Text(showAllCases ? 'Show fewer cases' : 'View all ${filteredCases.length} cases'),
                    ),
                  if (filteredCases.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(searching
                          ? 'No matching cases found. Try a case number or party name.'
                          : 'No cases are linked to this account yet.'),
                    ),
                  const SizedBox(height: 10),
                  OutlinedButton(onPressed: () => logout(context), child: const Text('Log out')),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String q = '';

  void refresh() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    casesNotifier.addListener(refresh);
  }

  @override
  void dispose() {
    casesNotifier.removeListener(refresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final found = casesNotifier.value
        .where((c) => '${c.no} ${c.title}'.toLowerCase().contains(q.toLowerCase()));
    return Column(
      children: [
        Header(
            title: 'Search cases',
            bottom: SearchField('Case number or party name',
                onChanged: (v) => setState(() => q = v))),
        Expanded(
          child: ListView(
              padding: const EdgeInsets.all(20),
              children: found.isEmpty
                  ? [const AppCard(child: Text('No matching cases. Try a different case number or party name.'))]
                  : found.map(CaseTile.new).toList()),
        ),
      ],
    );
  }
}

class AddCaseScreen extends StatefulWidget {
  const AddCaseScreen({super.key});

  @override
  State<AddCaseScreen> createState() => _AddCaseScreenState();
}

class _AddCaseScreenState extends State<AddCaseScreen> {
  final caseNo = TextEditingController();
  final court = TextEditingController();
  final clientSearch = TextEditingController();
  final parties = TextEditingController();
  final date = TextEditingController();
  String type = 'Civil';
  List<Map<String, dynamic>> courts = [];
  List<Map<String, dynamic>> clientMatches = [];
  int? selectedCourtId;
  int? selectedClientId;
  String? selectedClientLabel;
  bool loadingReferenceData = true;
  bool searchingClients = false;
  bool hasSearchedClients = false;
  String? clientSearchError;
  String? courtLoadError;

  @override
  void initState() {
    super.initState();
    loadReferenceData();
  }

  Future<void> loadReferenceData() async {
    try {
      final result = await ApiService.instance.getCourts();
      if (!mounted) return;
      setState(() { courts = result; loadingReferenceData = false; });
    } catch (_) {
      if (mounted) setState(() { loadingReferenceData = false; courtLoadError = 'Could not load courts. Check the server connection.'; });
    }
  }

  Future<void> searchForClients() async {
    final q = clientSearch.text.trim();
    if (q.length < 3) {
      setState(() {
        hasSearchedClients = false;
        clientMatches = [];
        selectedClientId = null;
        selectedClientLabel = null;
        clientSearchError = 'Enter at least 3 characters to search.';
      });
      return;
    }
    if (searchingClients) return;
    setState(() {
      searchingClients = true;
      hasSearchedClients = false;
      clientSearchError = null;
      clientMatches = [];
      selectedClientId = null;
      selectedClientLabel = null;
    });
    try {
      final result = await ApiService.instance.searchClients(q);
      if (!mounted) return;
      setState(() {
        clientMatches = result;
        hasSearchedClients = true;
      });
    } catch (e) {
      if (mounted) setState(() => clientSearchError = 'Client search failed: $e');
    } finally {
      if (mounted) setState(() => searchingClients = false);
    }
  }

  Widget field(String label, Widget input) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 4),
            input,
          ],
        ),
      );

  bool saving = false;

  Future<void> save() async {
    final u = currentUser;
    final number = caseNo.text.trim();
    final cId = selectedClientId;
    final ctId = selectedCourtId;
    if (u == null || u.role != 'lawyer') return;
    if (number.isEmpty || parties.text.trim().isEmpty || cId == null || ctId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter the case details and select a client and court from the lists.')));
      return;
    }
    setState(() => saving = true);
    try {
      final filing = DateTime.now();
      final created = await ApiService.instance.createCase({
        'case_number': number, 'title': parties.text.trim(), 'category': type,
        'filing_date': '${filing.year.toString().padLeft(4, '0')}-${filing.month.toString().padLeft(2, '0')}-${filing.day.toString().padLeft(2, '0')}',
        'court_id': ctId, 'client_id': cId,
        'description': 'Registered through Smart Court Tracker',
      });
      final hearingDate = date.text.trim();
      if (hearingDate.isNotEmpty) {
        final parsed = DateTime.tryParse(hearingDate);
        if (parsed != null) {
          await ApiService.instance.createHearing(created['id'] as int, {
            'hearing_date': '${parsed.year.toString().padLeft(4, '0')}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}',
            'hearing_time': '10:00:00', 'courtroom': court.text.trim().isEmpty ? null : court.text.trim(),
            'purpose': 'First hearing',
          });
        }
      }
      await loadCasesFor(u);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Case saved to the server.')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save case: $e')));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void dispose() {
    caseNo.dispose(); court.dispose(); clientSearch.dispose(); parties.dispose(); date.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Register a case', style: serif(20, Colors.white))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          field(
              'Case number',
              TextField(
                  controller: caseNo,
                  decoration: const InputDecoration(hintText: 'e.g. 142/2026'))),
          if (courtLoadError != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(courtLoadError!, style: const TextStyle(color: Colors.red))),
          field('Court', loadingReferenceData
              ? const LinearProgressIndicator()
              : DropdownButtonFormField<int>(
                  initialValue: selectedCourtId,
                  decoration: const InputDecoration(hintText: 'Choose a court'),
                  items: courts.map((c) => DropdownMenuItem<int>(value: c['id'] as int, child: Text('${c['name']} · ${c['city']}', overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: (v) => setState(() { selectedCourtId = v; final found = courts.where((c) => c['id'] == v); court.text = found.isEmpty ? '' : found.first['name'].toString(); }),
                )),
          field('Find client by name or exact email', Column(children: [
            TextField(controller: clientSearch, onChanged: (_) => setState(() { hasSearchedClients = false; clientSearchError = null; clientMatches = []; selectedClientId = null; selectedClientLabel = null; }), decoration: InputDecoration(hintText: 'Type at least 3 letters', suffixIcon: searchingClients ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2)) : IconButton(tooltip: 'Search registered clients', icon: const Icon(Icons.search), onPressed: searchForClients)), onSubmitted: (_) => searchForClients()),
            if (clientSearchError != null) Padding(padding: const EdgeInsets.only(top: 8), child: Align(alignment: Alignment.centerLeft, child: Text(clientSearchError!, style: const TextStyle(color: Colors.red, fontSize: 12)))),
            if (hasSearchedClients && clientMatches.isEmpty) ...[
              const Padding(padding: EdgeInsets.only(top: 8), child: Align(alignment: Alignment.centerLeft,
                child: Text('No registered client found. Invite the person to create an account first.', style: TextStyle(color: muted, fontSize: 12)))),
              OutlinedButton.icon(onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const InviteClientScreen())),
                icon: const Icon(Icons.person_add_outlined), label: const Text('Invite new client')),
            ],
            if (clientMatches.isNotEmpty) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(initialValue: selectedClientId, decoration: const InputDecoration(hintText: 'Select matching client'), items: clientMatches.map((c) => DropdownMenuItem<int>(value: c['id'] as int, child: Text('${c['name']} · ${c['email']}', overflow: TextOverflow.ellipsis))).toList(), onChanged: (v) => setState(() { selectedClientId = v; final found = clientMatches.where((c) => c['id'] == v); selectedClientLabel = found.isEmpty ? null : '${found.first['name']} (${found.first['email']})'; })),
            ],
            if (selectedClientLabel != null) Align(alignment: Alignment.centerLeft, child: Text('Selected: $selectedClientLabel', style: const TextStyle(color: muted, fontSize: 12))),
          ])),
          field(
            'Case type',
            DropdownButtonFormField<String>(
              initialValue: type,
              items: const ['Civil', 'Criminal', 'Family', 'Consumer', 'Property', 'Employment', 'Commercial']
                  .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
              onChanged: (v) => type = v ?? type,
            ),
          ),
          field(
              'Parties',
              TextField(
                  controller: parties,
                  decoration: const InputDecoration(hintText: 'Petitioner v. Respondent'))),
          field(
            'Next hearing date',
            TextField(
              controller: date,
              readOnly: true,
              decoration: const InputDecoration(
                  hintText: 'Pick a date', suffixIcon: Icon(Icons.calendar_today)),
              onTap: () async {
                final d = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100));
                if (d != null) date.text = '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
              },
            ),
          ),
          const AppCard(
            child: Row(children: [
              Icon(Icons.notifications_active_outlined, color: navy),
              SizedBox(width: 10),
              Expanded(child: Text('Automatic reminders are generated for the day before and the day of each scheduled hearing.', style: TextStyle(fontSize: 12, color: muted, height: 1.4))),
            ]),
          ),
          const SizedBox(height: 6),
          FilledButton(onPressed: saving ? null : save, child: saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save case')),
        ],
      ),
    );
  }
}

class DetailsScreen extends StatefulWidget {
  final CaseInfo c;
  const DetailsScreen(this.c, {super.key});

  @override
  State<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends State<DetailsScreen> {
  CaseInfo get c => widget.c;
  bool changingHearing = false;

  Future<void> changeHearingStatus(String status) async {
    final candidates = hearings.where((h) =>
      h.caseNo == c.no && h.id != null && h.status == 'scheduled').toList()
      ..sort((a, b) => (parseCourtDate(a.date) ?? DateTime(2100))
          .compareTo(parseCourtDate(b.date) ?? DateTime(2100)));
    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No scheduled hearing available to change.')));
      return;
    }
    final target = candidates.first;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${status == 'cancelled' ? 'Cancel' : 'Postpone'} hearing?'),
        content: Text('This changes the hearing on ${target.date} for ${c.no}. '
            'The linked Google Calendar event will be removed for connected users.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Go back')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => changingHearing = true);
    try {
      await ApiService.instance.updateHearing(target.id!, {'status': status});
      await loadCasesFor(currentUser!);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
          'Hearing ${status == 'cancelled' ? 'cancelled' : 'postponed'}. Check Google Calendar and Alerts.')));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update hearing: $e')));
      }
    } finally {
      if (mounted) setState(() => changingHearing = false);
    }
  }


  Widget row(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(a, style: const TextStyle(color: muted, fontSize: 13)),
          Flexible(child: Text(b, textAlign: TextAlign.right)),
        ]),
      );

  Widget event(String title, String sub, {bool last = false}) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: const BoxDecoration(
                      color: Color(0xFFB8862B), shape: BoxShape.circle),
                ),
                if (!last) Expanded(child: Container(width: 2, color: const Color(0xFFD8D2C0))),
              ],
            ),
            const SizedBox(width: 12),
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(sub, style: const TextStyle(color: muted, fontSize: 13)),
                ],
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final r = findCase(c.no);
    var events = timelineFor(c.no);
    if (events.isEmpty && r != null) {
      events = [TimelineEvent(c.no, r.filedOn, 'Case filed', 'Registered')];
    }
    final next = (r == null || r.status == 'Disposed' || r.nextHearing == '-') ? '' : ' The next hearing is on ${r.nextHearing}.';
    final summary = r == null
        ? 'No details available yet.'
        : 'This is a ${r.type.toLowerCase()} case at ${r.court}. Current status: ${r.status}.$next';
    return Scaffold(
      appBar: AppBar(title: Text(c.no)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(c.title, style: serif(24)),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerLeft, child: StatusChip(r?.status ?? c.status)),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Plain-language summary',
                    style: TextStyle(color: goldText, fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 6),
                Text(summary, style: const TextStyle(height: 1.45)),
              ],
            ),
          ),
          AppCard(
            child: Column(children: [
              row('Court', r?.court ?? '-'),
              row('Type', r?.type ?? '-'),
              row('Judge', r?.judge ?? '-'),
              row('Filed on', r?.filedOn ?? '-'),
              row('Next hearing', r?.status == 'Disposed' ? 'None — case disposed' : (r?.nextHearing ?? '-')),
            ]),
          ),
          if (currentUser?.role == 'lawyer' && r?.id != null) ...[
            const SizedBox(height: 8),
            AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Lawyer actions', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (r?.status != 'Disposed') OutlinedButton.icon(
                  icon: const Icon(Icons.event_available), label: const Text('Reschedule hearing'),
                  onPressed: () async {
                    final nextHearing = hearings.where((h) => h.caseNo == c.no && h.id != null && h.status == 'scheduled').toList()..sort((a, b) => (parseCourtDate(a.date) ?? DateTime(2100)).compareTo(parseCourtDate(b.date) ?? DateTime(2100)));
                    final selected = await showDatePicker(context: context, initialDate: DateTime.now().add(const Duration(days: 7)), firstDate: DateTime.now(), lastDate: DateTime(2100));
                    if (selected == null) return;
                    final iso = '${selected.year.toString().padLeft(4, '0')}-${selected.month.toString().padLeft(2, '0')}-${selected.day.toString().padLeft(2, '0')}';
                    try {
                      if (nextHearing.isNotEmpty) {
                        await ApiService.instance.updateHearing(nextHearing.first.id!, {'hearing_date': iso, 'status': 'scheduled'});
                      } else {
                        await ApiService.instance.createHearing(r!.id!, {'hearing_date': iso, 'hearing_time': '10:00:00', 'purpose': 'Scheduled hearing'});
                      }
                      await loadCasesFor(currentUser!);
                      if (mounted) setState(() {});
                      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Hearing updated and linked notifications created.')));
                    } catch (e) {
                      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Update failed: $e')));
                    }
                  },
                ),
                if (r?.status != 'Disposed') ...[
                  OutlinedButton.icon(
                    onPressed: changingHearing ? null : () => changeHearingStatus('postponed'),
                    icon: const Icon(Icons.event_busy), label: const Text('Postpone hearing'),
                  ),
                  OutlinedButton.icon(
                    onPressed: changingHearing ? null : () => changeHearingStatus('cancelled'),
                    icon: const Icon(Icons.cancel_outlined), label: const Text('Cancel hearing'),
                  ),
                ],
                if (r?.status != 'Disposed') OutlinedButton(
                  onPressed: () async {
                    try {
                      await ApiService.instance.updateCaseStatus(r!.id!, 'disposed');
                      await loadCasesFor(currentUser!);
                      if (mounted) setState(() {});
                      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Case marked as disposed; future hearings cancelled.')));
                    } catch (e) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Update failed: $e'))); }
                  }, child: const Text('Mark disposed'),
                ),
              ]),
            ])),
          ],
          const SizedBox(height: 10),
          Text('Timeline', style: serif(18)),
          const SizedBox(height: 10),
          if (r?.id != null)
            FutureBuilder<List<Map<String, dynamic>>>(
              future: ApiService.instance.getTimeline(r!.id!),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                if (snapshot.hasError) return Text('Timeline could not be loaded: ${snapshot.error}');
                final remote = snapshot.data ?? [];
                if (remote.isEmpty) return const Text('No timeline events yet.');
                return Column(children: List.generate(remote.length, (i) {
                  final item = remote[i];
                  final stamp = item['created_at']?.toString() ?? '';
                  return event(item['event_type']?.toString().replaceAll('_', ' ') ?? 'Update', '${stamp.isEmpty ? '' : stamp.substring(0, stamp.length > 10 ? 10 : stamp.length)} · ${item['message'] ?? ''}', last: i == remote.length - 1);
                }));
              },
            )
          else
            ...List.generate(events.length, (i) {
              final e = events[i];
              return event(e.title, '${e.date} · ${e.note}', last: i == events.length - 1);
            }),
        ],
      ),
    );
  }
}

class TrackedScreen extends StatelessWidget {
  const TrackedScreen({super.key});

  Widget hearing(Hearing h) {
    final parts = h.date.split(' ');
    final day = parts.isNotEmpty ? parts[0] : '';
    final mon = parts.length > 1 ? parts[1].toUpperCase() : '';
    return AppCard(
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Column(children: [
              Text(day, style: serif(24)),
              Text(mon, style: const TextStyle(color: muted, fontSize: 13)),
            ]),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(findCase(h.caseNo)?.title ?? h.caseNo,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('${h.time} · ${h.hall}',
                    style: const TextStyle(color: muted, fontSize: 13)),
              ],
            ),
          ),
          StatusChip(h.purpose),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<CaseInfo>>(
      valueListenable: casesNotifier,
      builder: (context, _, _) {
        final u = currentUser;
        final list = u == null ? <Hearing>[] : hearingsFor(u);
        return Column(
          children: [
            const Header(title: 'Hearings', sub: 'Upcoming dates and reminders'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: list.isEmpty
                    ? [const Text('No upcoming hearings.')]
                    : [
                        const Padding(
                          padding: EdgeInsets.only(bottom: 8, top: 4),
                          child: Text('UPCOMING',
                              style: TextStyle(
                                  color: goldText, fontWeight: FontWeight.w600, fontSize: 13)),
                        ),
                        ...list.map(hearing),
                      ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class GlossaryScreen extends StatefulWidget {
  const GlossaryScreen({super.key});

  @override
  State<GlossaryScreen> createState() => _GlossaryScreenState();
}

class _GlossaryScreenState extends State<GlossaryScreen> {
  String q = '';
  static const terms = {
    'Adjournment': 'A postponement of a hearing to a later date.',
    'Affidavit': 'A written statement made under oath.',
    'Bail': 'Temporary release of an accused person while the case continues.',
    'Plaintiff': 'The person who starts a civil case against another.',
    'Summons': 'An official order requiring a person to appear in court or respond.',
    'Petitioner': 'A person who asks a court or authority to grant relief.',
    'Respondent': 'The person or organisation responding to a petition.',
    'Jurisdiction': 'The legal authority of a court to hear a particular matter.',
    'Appeal': 'A request for a higher court or authorised body to review a decision.',
    'Limitation': 'A time limit set by law for starting certain legal proceedings.',
    'Mediation': 'A process where a neutral person helps parties explore settlement.',
    'Plaint': 'A document setting out the plaintiff’s claim in a civil suit.',
    'Evidence': 'Information or material used to support or challenge facts in a proceeding.',
    'Order': 'A direction or decision made by a court.',
  };

  @override
  Widget build(BuildContext context) {
    final found = terms.entries.where((e) => e.key.toLowerCase().contains(q.toLowerCase()));
    return Column(
      children: [
        Header(
            title: 'Legal glossary',
            bottom: SearchField('Search a legal term', onChanged: (v) => setState(() => q = v))),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: found
                .map((e) => AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.key, style: const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text(e.value, style: const TextStyle(color: muted, height: 1.45)),
                        ],
                      ),
                    ))
                .toList(),
          ),
        ),
      ],
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<List<Map<String, dynamic>>> remoteNotifications;
  late Future<Map<String, dynamic>> calendarStatus;
  @override
  void initState() {
    super.initState();
    remoteNotifications = ApiService.instance.getNotifications();
    calendarStatus = ApiService.instance.getCalendarStatus();
  }

  void reloadNotifications() => setState(() { remoteNotifications = ApiService.instance.getNotifications(); });
  void reloadCalendarStatus() => setState(() { calendarStatus = ApiService.instance.getCalendarStatus(); });

  @override
  Widget build(BuildContext context) {
    final user = currentUser;
    final visibleCases = user == null ? <CaseRecord>[] : casesFor(user);
    final visibleNos = visibleCases.map((c) => c.no).toSet();
    final upcoming = user == null ? <Hearing>[] : hearingsFor(user);
    upcoming.sort((a, b) {
      final da = parseCourtDate(a.date) ?? DateTime(2100);
      final db = parseCourtDate(b.date) ?? DateTime(2100);
      return da.compareTo(db);
    });

    return Column(
      children: [
        const Header(title: 'Alerts & reminders', sub: 'Hearing changes and upcoming dates'),
        Expanded(
          child: ValueListenableBuilder<List<UpdateNote>>(
            valueListenable: notifications,
            builder: (context, notes, _) {
              final mine = notes.where((n) => visibleNos.contains(n.caseNo)).toList();
              return ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: navy,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Icon(Icons.notifications_active_outlined, color: Color(0xFFE9CB88)),
                          SizedBox(width: 8),
                          Text('Reminder automation', style: TextStyle(color: Color(0xFFE9CB88), fontWeight: FontWeight.w700)),
                        ]),
                        SizedBox(height: 8),
                        Text(
                          'Hearing changes are stored by the backend for both linked parties. Scheduled reminders are processed by the server worker; device push delivery still needs Firebase setup.',
                          style: TextStyle(color: Colors.white, height: 1.45, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  FutureBuilder<Map<String, dynamic>>(
                    future: calendarStatus,
                    builder: (context, snapshot) {
                      final connected = snapshot.data?['connected'] == true;
                      return AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [const Icon(Icons.calendar_month, color: navy), const SizedBox(width: 8), Text('Google Calendar', style: serif(18))]),
                        const SizedBox(height: 6),
                        Text(snapshot.hasError ? 'Calendar status unavailable. Check backend configuration.' : connected ? 'Connected. Hearing events can sync to your primary calendar.' : 'Not connected. Connect your Google account to add hearing events to your calendar.', style: const TextStyle(color: muted, fontSize: 12, height: 1.4)),
                        const SizedBox(height: 10),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          TextButton.icon(onPressed: reloadCalendarStatus, icon: const Icon(Icons.refresh), label: const Text('Refresh status')),
                          OutlinedButton.icon(onPressed: snapshot.connectionState == ConnectionState.waiting ? null : () async { try { final url = await ApiService.instance.startCalendarConnection(); final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication); if (!ok && context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open Google authorization page.'))); } catch (e) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Calendar connection unavailable: $e'))); } }, icon: const Icon(Icons.link), label: const Text('Connect Google')),
                          FilledButton.tonalIcon(onPressed: connected ? () async { try { final result = await ApiService.instance.syncCalendar(); if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Calendar: ${result['synced']} synced, ${result['removed']} removed, ${(result['failed'] as List?)?.length ?? 0} failed.'))); } catch (e) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Calendar sync failed: $e'))); } } : null, icon: const Icon(Icons.sync), label: const Text('Sync hearings')),
                        ]),
                      ]));
                    },
                  ),
                  const SizedBox(height: 18),
                  Text('Your hearing schedule', style: serif(19)),
                  const SizedBox(height: 10),
                  if (upcoming.isEmpty)
                    const AppCard(child: Text('No hearing dates are linked to this account yet.'))
                  else
                    ...upcoming.map((h) => AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(findCase(h.caseNo)?.title ?? h.caseNo,
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text('${h.caseNo} · ${h.date} · ${h.time}',
                              style: const TextStyle(color: muted, fontSize: 12)),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                simulateCourtPostponement(h.caseNo);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Demo update added for ${h.caseNo}. Both linked roles can see the alert.')),
                                );
                              },
                              icon: const Icon(Icons.update_rounded, size: 18),
                              label: const Text('Simulate court postponement'),
                            ),
                          ),
                        ],
                      ),
                    )),
                  const SizedBox(height: 18),
                  Text('Server notifications', style: serif(19)),
                  const SizedBox(height: 10),
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: remoteNotifications,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
                      if (snapshot.hasError) return AppCard(child: Text('Could not load server notifications: ${snapshot.error}'));
                      final items = snapshot.data ?? [];
                      if (items.isEmpty) return const AppCard(child: Text('No server notifications yet. Hearing changes will appear here.'));
                      return Column(children: items.map((item) => AppCard(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Icon(Icons.notifications_active_outlined, color: navy), const SizedBox(width: 10),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(item['title']?.toString() ?? 'Update', style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4), Text(item['body']?.toString() ?? ''),
                          Text(item['created_at']?.toString() ?? '', style: const TextStyle(color: muted, fontSize: 11)),
                          if (item['read_at'] == null) Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () async { try { await ApiService.instance.markNotificationRead(item['id'] as int); reloadNotifications(); } catch (e) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not mark as read: $e'))); } }, child: const Text('Mark as read'))),
                        ])),
                      ]))).toList());
                    },
                  ),
                  const SizedBox(height: 14),
                  Text('Local demo notifications', style: serif(19)),
                  const SizedBox(height: 10),
                  if (mine.isEmpty)
                    const AppCard(child: Text('No notifications yet. Hearing updates will appear here.'))
                  else
                    ...mine.map((n) => AppCard(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1EBDD),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.notifications_none_rounded, color: navy),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(n.message, style: const TextStyle(height: 1.4)),
                                const SizedBox(height: 5),
                                Text('${n.caseNo} · ${n.time}', style: const TextStyle(color: muted, fontSize: 11)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )),
                  const SizedBox(height: 12),
                  const Text(
                    'Important: these are simulated updates based on sample data, not verified court notifications. Real automatic updates require an official court data integration and a backend/notification service.',
                    style: TextStyle(color: muted, fontSize: 11, height: 1.4),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
