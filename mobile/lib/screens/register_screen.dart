import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

const companyActivities = {
  'AGENCE_IMMOBILIERE': 'Agence immobilière',
  'PROMOTEUR_IMMOBILIER': 'Promoteur immobilier',
  'ADMINISTRATEUR_BIENS': 'Administrateur de biens',
  'HOTELLERIE_HEBERGEMENT': 'Hôtellerie / hébergement',
  'SALLE_DES_FETES': 'Salle des fêtes',
  'ENTREPOSAGE_FRIGORIFIQUE': 'Entreposage frigorifique',
  'ENTREPOSAGE_NON_FRIGORIFIQUE': 'Entreposage non frigorifique',
  'AUTRES_PROFESSIONNELS': 'Autre professionnel',
};

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  bool pro = false;
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _company = TextEditingController();
  DateTime? _birth;
  String? _activity;
  String _position = 'GERANT';
  bool _accept = false;
  bool _loading = false;
  bool _done = false;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (!pro && _birth == null) {
      showToast(context, 'Indiquez votre date de naissance.', error: true);
      return;
    }
    if (!_accept) {
      showToast(context, 'Acceptez les conditions d\'utilisation.', error: true);
      return;
    }
    setState(() => _loading = true);
    try {
      await context.read<AuthState>().register({
        'userType': pro ? 'SOCIETE' : 'PARTICULIER',
        'email': _email.text.trim().toLowerCase(),
        'password': _password.text,
        'phone': _phone.text.trim(),
        'firstName': _first.text.trim(),
        'lastName': _last.text.trim(),
        if (!pro) 'dateOfBirth': DateFormat('yyyy-MM-dd').format(_birth!),
        if (pro) 'companyName': _company.text.trim(),
        if (pro) 'activityType': _activity,
        if (pro) 'position': _position,
      });
      setState(() => _done = true);
    } catch (e) {
      if (mounted) showToast(context, Api.errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return Scaffold(
        body: EmptyState(
          icon: Icons.mark_email_read_rounded,
          title: 'Activez votre compte',
          message:
              'Un email d\'activation a été envoyé à ${_email.text.trim()}.\nCliquez sur le lien reçu, puis connectez-vous.',
          action: SizedBox(
            width: 240,
            child: GradientButton(label: 'J\'ai compris', onPressed: () => Navigator.pop(context)),
          ),
        ).animate().fadeIn().scale(begin: const Offset(0.9, 0.9)),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Créer un compte')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
              child: Row(children: [
                for (final p in [false, true])
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => pro = p),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          gradient: pro == p ? AppColors.primaryGradient : null,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(p ? Icons.business_rounded : Icons.person_rounded,
                              size: 18, color: pro == p ? Colors.white : AppColors.secondary),
                          const SizedBox(width: 6),
                          Text(p ? 'Professionnel' : 'Particulier',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, color: pro == p ? Colors.white : AppColors.secondary)),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 18),
            AnimatedSize(
              duration: const Duration(milliseconds: 300),
              child: pro
                  ? Column(children: [
                      TextFormField(
                        controller: _company,
                        decoration: const InputDecoration(hintText: 'Nom de la société', prefixIcon: Icon(Icons.business_outlined)),
                        validator: (v) => pro && (v == null || v.trim().isEmpty) ? 'Requis' : null,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _activity,
                        isExpanded: true,
                        decoration: const InputDecoration(hintText: 'Activité', prefixIcon: Icon(Icons.work_outline_rounded)),
                        items: companyActivities.entries
                            .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                            .toList(),
                        onChanged: (v) => setState(() => _activity = v),
                        validator: (v) => pro && v == null ? 'Requis' : null,
                      ),
                      const SizedBox(height: 12),
                      Row(children: [
                        for (final p in const [('GERANT', 'Gérant'), ('SERVICE_COMMERCIAL', 'Service commercial')])
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoicePill(
                                label: p.$2,
                                selected: _position == p.$1,
                                onTap: () => setState(() => _position = p.$1),
                              ),
                            ),
                          ),
                      ]),
                      const SizedBox(height: 12),
                    ])
                  : const SizedBox(width: double.infinity),
            ),
            Row(children: [
              Expanded(
                child: TextFormField(
                  controller: _first,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(hintText: 'Prénom'),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Requis' : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _last,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(hintText: 'Nom'),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Requis' : null,
                ),
              ),
            ]),
            const SizedBox(height: 12),
            if (!pro) ...[
              GestureDetector(
                onTap: () async {
                  final now = DateTime.now();
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _birth ?? DateTime(now.year - 30),
                    firstDate: DateTime(1920),
                    lastDate: DateTime(now.year - 18, now.month, now.day),
                    locale: const Locale('fr'),
                  );
                  if (d != null) setState(() => _birth = d);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.cake_outlined)),
                  child: Text(
                    _birth == null ? 'Date de naissance' : DateFormat('d MMMM y', 'fr').format(_birth!),
                    style: TextStyle(color: _birth == null ? AppColors.textMuted : AppColors.text),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(hintText: 'Adresse email', prefixIcon: Icon(Icons.mail_outline_rounded)),
              validator: (v) => v != null && RegExp(r'^\S+@\S+\.\S+$').hasMatch(v.trim()) ? null : 'Email invalide',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(hintText: 'Téléphone (05…, 06…, 07…)', prefixIcon: Icon(Icons.phone_outlined)),
              validator: (v) => v != null && v.replaceAll(RegExp(r'\D'), '').length >= 9 ? null : 'Numéro invalide',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(hintText: 'Mot de passe (6 caractères min.)', prefixIcon: Icon(Icons.lock_outline_rounded)),
              validator: (v) => v != null && v.length >= 6 ? null : '6 caractères minimum',
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              value: _accept,
              onChanged: (v) => setState(() => _accept = v ?? false),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: AppColors.primary,
              title: const Text('J\'accepte les conditions générales d\'utilisation et la politique de confidentialité',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
            ),
            const SizedBox(height: 10),
            GradientButton(label: 'Créer mon compte', loading: _loading, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
