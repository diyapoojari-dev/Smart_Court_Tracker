import 'package:flutter/material.dart';
import 'main.dart';
import 'db.dart';
import 'screens.dart';

class Msg {
  final String text;
  final bool mine;
  final bool urgent;
  const Msg(this.text, this.mine, {this.urgent = false});
}

const _terms = <String, String>{
  'adjournment': 'A hearing is moved to a later date. The court records the new date; confirm it against an official court notice.',
  'affidavit': 'A written statement of facts confirmed by oath or affirmation. The required format and attestation depend on the proceeding.',
  'bail': 'A legal process through which a person may be released from custody while a case continues, subject to the applicable law and conditions.',
  'plaintiff': 'The party who brings a civil lawsuit. In some proceedings, different terms such as claimant or petitioner may be used.',
  'petitioner': 'A person who asks a court to make an order or grant relief through a petition.',
  'respondent': 'The person or organisation responding to a petition or application.',
  'summons': 'An official court document requiring a person to appear or respond. Check the deadline and seek legal advice promptly.',
  'jurisdiction': 'The legal authority of a court to hear a particular matter, based on factors such as subject, territory, and applicable law.',
  'appeal': 'A request for a higher court or authorised body to review a decision. Strict deadlines may apply.',
  'limitation': 'A time limit set by law for starting certain legal proceedings. The applicable period can depend on the facts and type of case.',
  'mediation': 'A process where a neutral person helps parties explore a voluntary settlement.',
  'petition': 'A formal written request asking a court or authority for a particular order or relief.',
  'plaint': 'A document that sets out a plaintiff’s claim in a civil suit, including material facts and the relief requested.',
  'evidence': 'Information or material used to support or challenge facts in a proceeding. What can be used and how it is submitted depends on the rules of the forum.',
  'order': 'A direction or decision made by a court. Read the full order and note any actions or deadlines it sets.',
};

const _disclaimer = 'I’m an informational assistant, not a lawyer or a judicial official. I can explain general concepts and help you organise questions and documents, but I can’t provide a legal opinion, predict an outcome, or replace advice from a qualified advocate.';

String _dateLabel(Hearing h) => '${h.date} at ${h.time}, ${h.hall}';

String botReply(String input, {String? role}) {
  final q = input.toLowerCase().trim();
  if (q.isEmpty) return 'Please type your question. You can ask about a legal term, prepare to file a case, organise documents, or check a tracked hearing.';
  final highStakes = [
    'should i plead guilty', 'will i go to jail', 'can i sue', 'should i sue',
    'what should i tell the judge', 'what should i plead', 'am i liable',
    'is this legal', 'can i be arrested', 'urgent legal', 'police case',
    'divorce case', 'custody', 'criminal charge', 'restraining order',
    'limitation period', 'deadline to appeal', 'legal notice reply',
    'court notice reply', 'eviction notice', 'sign this agreement',
  ];
  if (highStakes.any((phrase) => q.contains(phrase))) {
    return 'This sounds specific to your circumstances and could have important legal consequences. I shouldn’t tell you what decision to make or draft a definitive legal response. Please consult a qualified advocate or the relevant legal-aid service promptly, especially if a court date or deadline is near.\n\nI can still help you prepare: gather the notice/order, dates, relevant messages and documents; write a short timeline of events; and list the questions you want to ask.\n\n$_disclaimer';
  }

  if (q.contains('file a case') || q.contains('filing a case') || q.contains('start a case') ||
      q.contains('how do i file') || q.contains('file complaint') || q.contains('file a complaint')) {
    return 'Absolutely — I can help you prepare for a conversation with an advocate and understand the usual steps. The exact process depends on the issue and location.\n\n**Step 1 — Identify the matter**\nIs it mainly about money/property or a contract, family matters, consumer services, employment, a police/criminal issue, or something else?\n\n**Step 2 — Make a short timeline**\nWrite what happened, when it happened, who was involved, and what outcome you are seeking. Keep it factual.\n\n**Step 3 — Gather records**\nKeep relevant agreements, receipts, messages, notices, identity/contact details, and any official orders together. Do not alter originals.\n\n**Step 4 — Confirm the right forum and deadlines**\nA qualified advocate or legal-aid service can check jurisdiction, limitation periods, required forms, fees, and the correct filing method.\n\nTell me your general type of issue and state/country (please avoid names, case-sensitive details, or other private information), and I can explain general preparation steps.\n\n$_disclaimer';
  }
  if (q.contains('document') || q.contains('paperwork') || q.contains('what do i need') || q.contains('documents for')) {
    return 'A general preparation checklist is:\n• A dated timeline of events.\n• Agreements, receipts, invoices, relevant messages, photographs, or other records.\n• Copies of notices, prior complaints, and court orders, if any.\n• Names and contact details of the parties and any witnesses, stored securely.\n• A clear note of the outcome you are asking for.\n\nThe exact documents, format, copies, affidavits, fees, and filing channel vary by case type and court. Ask an advocate or the court’s official help desk to verify the checklist before filing. Do not share sensitive personal documents here.\n\n$_disclaimer';
  }
  if (q.contains('next hearing') || q.contains('hearing date') || q.contains('when is my hearing')) {
    final user = currentUser;
    final mine = user == null ? <Hearing>[] : hearingsFor(user);
    mine.sort((a, b) {
      final da = parseCourtDate(a.date) ?? DateTime(2100);
      final db = parseCourtDate(b.date) ?? DateTime(2100);
      return da.compareTo(db);
    });
    final upcoming = mine.where((h) {
      final d = parseCourtDate(h.date);
      return d != null && !d.isBefore(DateTime.now().subtract(const Duration(days: 1)));
    }).toList();
    if (upcoming.isEmpty) {
      return 'I couldn’t find a future hearing in the sample records linked to this account. Check the case details and verify the latest date with the official court record or your advocate.\n\n$_disclaimer';
    }
    return 'Here are the next hearings currently in this demo account:\n\n${upcoming.take(5).map((h) => '• ${h.caseNo} — ${_dateLabel(h)}').join('\n')}\n\nThese are sample records, not live court data. If a date has been changed by the court, verify it through an official source or your advocate.\n\n$_disclaimer';
  }
  if (q.contains('case status') || q.contains('status of') || q == 'my cases' || q.contains('list my cases') || q.contains('show my cases')) {
    final user = currentUser;
    final mine = user == null ? <CaseRecord>[] : casesFor(user);
    if (mine.isEmpty) return 'There are no cases linked to this demo account yet. You can use **Add case** to create a sample tracking record. Verify real case status with the official court portal or your advocate.';
    return 'Cases linked to this ${(role ?? user!.role) == 'lawyer' ? 'workspace' : 'account'}:\n\n${mine.map((c) => '• ${c.no} — ${c.title}\n  Status: ${c.status}\n  Next hearing: ${c.nextHearing}').join('\n')}\n\nThis tracker currently uses local demo data and is not connected to live court systems.\n\n$_disclaimer';
  }
  for (final entry in _terms.entries) {
    if (q.contains(entry.key)) {
      return '**${entry.key[0].toUpperCase()}${entry.key.substring(1)}**\n${entry.value}\n\nIf you have a document using this term, I can help explain its general wording. For advice about what it means for your own case, consult an advocate.\n\n$_disclaimer';
    }
  }
  if (q.contains('prepare') || q.contains('advocate') || q.contains('lawyer') || q.contains('consult')) {
    return 'To prepare for a meeting with an advocate:\n1. Write a brief timeline with dates.\n2. Put notices, orders, agreements, receipts, and relevant messages in date order.\n3. Write what you hope to resolve.\n4. Ask about the applicable law, forum, deadlines, costs, risks, and next steps.\n5. Ask what must be done before the next hearing or deadline.\n\nI can help you turn your facts into a neutral timeline or a list of questions, without deciding legal strategy.\n\n$_disclaimer';
  }
  if (q.contains('hello') || q == 'hi' || q.contains('hey')) {
    return 'Hello! I can help you navigate the legal process in plain language. Choose a topic below or tell me what you need:\n\n• **Prepare to file a case** — understand general steps and organise documents.\n• **Explain a legal term** — for example, affidavit, summons, appeal, or jurisdiction.\n• **Check tracked hearings** — show dates recorded in this demo account.\n• **Prepare for an advocate** — make a timeline and questions list.\n\n$_disclaimer';
  }
  return 'I can help with general legal information and practical preparation, rather than deciding what you should do in a specific case. Try one of these:\n\n• “How do I prepare to file a case?”\n• “What documents should I organise?”\n• “Explain summons / affidavit / appeal.”\n• “Show my next hearing.”\n• “Help me prepare questions for an advocate.”\n\nIf this involves an urgent deadline, police action, a court order, or a decision that could affect your rights, contact a qualified advocate or legal-aid service promptly.\n\n$_disclaimer';
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final msgs = <Msg>[
    const Msg('Hi, I’m your Smart Court guide. I can explain legal terms, help you prepare to file a case, organise documents, and show hearing dates recorded in this demo account.\n\nI’m not a lawyer and don’t replace advice from an advocate. Please don’t share private or identifying case details.', false),
  ];

  final suggestions = const [
    'How do I prepare to file a case?',
    'What documents should I organise?',
    'Show my next hearing',
    'Explain summons',
  ];

  void send([String? suggested]) {
    final t = (suggested ?? input.text).trim();
    if (t.isEmpty) return;
    setState(() {
      msgs.add(Msg(t, true));
      final answer = botReply(t, role: currentUser?.role);
      msgs.add(Msg(answer, false, urgent: answer.contains('important legal consequences')));
    });
    input.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
      }
    });
  }

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Header(title: 'Court guide', sub: 'Plain-language legal information'),
        Container(
          width: double.infinity,
          color: const Color(0xFFECE6D8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: const Row(
            children: [
              Icon(Icons.info_outline, size: 17, color: goldText),
              SizedBox(width: 8),
              Expanded(child: Text('Informational guidance only · Not a lawyer', style: TextStyle(fontSize: 11, color: ink))),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: scroll,
            padding: const EdgeInsets.all(16),
            itemCount: msgs.length + (msgs.length == 1 ? 1 : 0),
            itemBuilder: (context, i) {
              if (i == msgs.length && msgs.length == 1) {
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: suggestions.map((s) => ActionChip(
                      label: Text(s, style: const TextStyle(fontSize: 11)),
                      onPressed: () => send(s),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: line),
                    )).toList(),
                  ),
                );
              }
              final m = msgs[i];
              return Align(
                alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 11),
                  padding: const EdgeInsets.all(13),
                  constraints: const BoxConstraints(maxWidth: 330),
                  decoration: BoxDecoration(
                    color: m.mine ? navy : Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(18),
                      topRight: const Radius.circular(18),
                      bottomLeft: Radius.circular(m.mine ? 18 : 5),
                      bottomRight: Radius.circular(m.mine ? 5 : 18),
                    ),
                    border: m.mine ? null : Border.all(color: m.urgent ? const Color(0xFFE4B5A9) : line),
                  ),
                  child: SelectableText(
                    m.text,
                    style: TextStyle(color: m.mine ? Colors.white : ink, height: 1.45, fontSize: 13),
                  ),
                ),
              );
            },
          ),
        ),
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: SafeArea(
            top: false,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: input,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => send(),
                    decoration: InputDecoration(
                      hintText: 'Ask your court guide…',
                      prefixIcon: const Icon(Icons.chat_outlined),
                      filled: true,
                      fillColor: cream,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: send,
                  tooltip: 'Send message',
                  style: IconButton.styleFrom(backgroundColor: navy, minimumSize: const Size(48, 48)),
                  icon: const Icon(Icons.arrow_upward_rounded),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
