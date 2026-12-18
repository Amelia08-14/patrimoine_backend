import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/form_kit.dart';

/// Texte brut lisible à partir du HTML des pages légales saisies dans l'administration.
String htmlToText(String html) {
  var s = html
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</(p|div|h[1-6])>', caseSensitive: false), '\n\n')
      .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '• ')
      .replaceAll(RegExp(r'</li>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&rsquo;', '’')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');
  s = s.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  return s.trim();
}

/// FAQ : GET /content/faq (mêmes questions que la page FAQ du site).
class FaqScreen extends StatefulWidget {
  const FaqScreen({super.key});
  @override
  State<FaqScreen> createState() => _FaqScreenState();
}

class _FaqScreenState extends State<FaqScreen> {
  List<Map<String, dynamic>>? items;
  String? error;
  String query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.instance.dio.get('/content/faq');
      items = [for (final e in r.data as List) (e as Map).cast<String, dynamic>()];
    } catch (e) {
      error = Api.errorMessage(e);
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final q = query.toLowerCase();
    final shown = (items ?? [])
        .where((f) => q.isEmpty || '${f['question']} ${f['answer']}'.toLowerCase().contains(q))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Aide et FAQ')),
      body: items == null && error == null
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : error != null
              ? EmptyState(icon: Icons.help_outline_rounded, title: 'FAQ indisponible', message: error)
              : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
                  TextField(
                    decoration: const InputDecoration(hintText: 'Rechercher une question', prefixIcon: Icon(Icons.search_rounded)),
                    onChanged: (v) => setState(() => query = v),
                  ),
                  const SizedBox(height: 14),
                  for (var i = 0; i < shown.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(18)),
                      clipBehavior: Clip.antiAlias,
                      child: Theme(
                        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          iconColor: AppColors.primary,
                          collapsedIconColor: AppColors.textMuted,
                          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          expandedAlignment: Alignment.topLeft,
                          title: Text('${shown[i]['question']}',
                              style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.secondary, fontSize: 14.5)),
                          children: [
                            Text(htmlToText('${shown[i]['answer']}'), style: TextStyle(color: AppColors.text, height: 1.5)),
                          ],
                        ),
                      ),
                    ).animate().fadeIn(delay: (30 * (i % 10)).ms),
                  const SizedBox(height: 10),
                  Center(
                    child: TextButton.icon(
                      onPressed: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => const ContactScreen())),
                      icon: const Icon(Icons.mail_outline_rounded),
                      label: const Text('Vous ne trouvez pas ? Écrivez-nous'),
                    ),
                  ),
                ]),
    );
  }
}

/// Pages légales : GET /content/legal/CGU | CONFIDENTIALITE | A_PROPOS.
class LegalScreen extends StatefulWidget {
  final String page;
  final String title;
  const LegalScreen({super.key, required this.page, required this.title});
  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen> {
  List<Map<String, dynamic>>? sections;
  String? error;

  @override
  void initState() {
    super.initState();
    Api.instance.dio.get('/content/legal/${widget.page}').then((r) {
      sections = [for (final e in r.data as List) (e as Map).cast<String, dynamic>()];
      if (mounted) setState(() {});
    }).catchError((Object e) {
      error = Api.errorMessage(e);
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: sections == null && error == null
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : error != null || sections!.isEmpty
              ? EmptyState(icon: Icons.description_outlined, title: 'Page indisponible', message: error)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 30),
                  children: [
                    for (final s in sections!) ...[
                      if ('${s['title'] ?? ''}'.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 14, bottom: 8),
                          child: Text('${s['title']}',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: AppColors.secondary)),
                        ),
                      Text(htmlToText('${s['body'] ?? ''}'), style: TextStyle(color: AppColors.text, height: 1.6, fontSize: 14)),
                    ],
                  ],
                ),
    );
  }
}

/// Formulaire de contact : POST /contacts (même boîte de réception que la page Contact du site).
class ContactScreen extends StatefulWidget {
  final String? subject;
  final String motif;
  const ContactScreen({super.key, this.subject, this.motif = 'GENERAL'});
  @override
  State<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends State<ContactScreen> {
  final name = TextEditingController();
  final email = TextEditingController();
  final subject = TextEditingController();
  final message = TextEditingController();
  late String motif = widget.motif;
  bool sending = false;
  bool sent = false;

  @override
  void initState() {
    super.initState();
    final u = context.read<AuthState>().user;
    if (u != null) {
      name.text = '${u.firstName} ${u.lastName}'.trim();
      email.text = u.email;
    }
    subject.text = widget.subject ?? '';
  }

  Future<void> _send() async {
    if (name.text.trim().length < 5) return showToast(context, 'Indiquez vos nom et prénom (5 caractères min.).', error: true);
    if (!email.text.contains('@')) return showToast(context, 'Indiquez une adresse e-mail valide.', error: true);
    if (subject.text.trim().isEmpty) return showToast(context, 'Indiquez l\'objet du message.', error: true);
    if (message.text.trim().length < 3) return showToast(context, 'Écrivez votre message.', error: true);
    setState(() => sending = true);
    try {
      await Api.instance.dio.post('/contacts', data: {
        'name': name.text.trim(),
        'email': email.text.trim(),
        'subject': subject.text.trim(),
        'message': message.text.trim(),
        'motif': motif,
      });
      if (mounted) setState(() => sent = true);
    } catch (e) {
      if (mounted) showToast(context, Api.errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (sent) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.mark_email_read_outlined,
          title: 'Message envoyé',
          message: 'Merci ! Notre équipe vous répond par e-mail dans les meilleurs délais.',
          action: TextButton(onPressed: () => Navigator.pop(context), child: const Text('Retour')),
        ).animate().fadeIn().scale(begin: const Offset(0.9, 0.9)),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Nous contacter')),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.of(context).padding.bottom),
        children: [
          FormSection(title: 'Votre message', icon: Icons.mail_outline_rounded, children: [
            LabeledField(
              label: 'Motif',
              child: PillChoices(
                options: const [
                  ('GENERAL', 'Général'),
                  ('COMMERCIAL', 'Commercial'),
                  ('TECHNIQUE', 'Technique'),
                  ('JURIDIQUE', 'Juridique'),
                ],
                isSelected: (id) => motif == id,
                onTap: (id) => setState(() => motif = id),
              ),
            ),
            LabeledField(label: 'Nom et prénom', required: true, child: TextField(controller: name)),
            LabeledField(
              label: 'E-mail',
              required: true,
              child: TextField(controller: email, keyboardType: TextInputType.emailAddress),
            ),
            LabeledField(label: 'Objet', required: true, child: TextField(controller: subject)),
            LabeledField(
              label: 'Message',
              required: true,
              last: true,
              child: TextField(controller: message, maxLines: 6, maxLength: 2000),
            ),
          ]),
          GradientButton(label: 'Envoyer', icon: Icons.send_rounded, loading: sending, onPressed: _send),
        ],
      ),
    );
  }
}
