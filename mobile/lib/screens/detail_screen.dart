import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/config.dart';
import '../core/theme.dart';
import '../data/catalog.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import '../widgets/property_card.dart';

class DetailScreen extends StatefulWidget {
  final Announce announce;
  final String heroTag;
  const DetailScreen({super.key, required this.announce, required this.heroTag});

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late Announce a = widget.announce;
  final _gallery = PageController();
  int _photo = 0;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  /// Recharge la fiche complète (et compte la vue, comme sur le site).
  Future<void> _refresh() async {
    try {
      final res = await Api.instance.dio.get('/announces/${a.id}');
      if (mounted && res.data is Map) setState(() => a = Announce((res.data as Map).cast<String, dynamic>()));
    } catch (_) {}
  }

  void _track(String channel) {
    Api.instance.dio.post('/announces/${a.id}/contact', data: {'channel': channel}).ignore();
    if (channel == 'CALL') {
      Api.instance.dio.post('/announces/${a.id}/call').ignore();
    }
  }

  String _intlPhone(String phone) {
    var p = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (p.startsWith('+')) return p.substring(1);
    if (p.startsWith('00')) return p.substring(2);
    if (p.startsWith('0')) return '213${p.substring(1)}';
    return p;
  }

  Future<void> _call(String phone) async {
    _track('CALL');
    await launchUrl(Uri.parse('tel:${phone.replaceAll(' ', '')}'));
  }

  Future<void> _whatsapp(String phone) async {
    _track('WHATSAPP');
    final text = Uri.encodeComponent('Bonjour, je suis intéressé(e) par votre annonce « ${a.title} » (${a.reference}) sur Patrimoine Immobilier.');
    await launchUrl(Uri.parse('https://wa.me/${_intlPhone(phone)}?text=$text'), mode: LaunchMode.externalApplication);
  }

  Future<void> _viber(String phone) async {
    _track('VIBER');
    await launchUrl(Uri.parse('viber://chat?number=%2B${_intlPhone(phone)}'), mode: LaunchMode.externalApplication);
  }

  Future<void> _telegram(String phone) async {
    _track('TELEGRAM');
    await launchUrl(Uri.parse('https://t.me/+${_intlPhone(phone)}'), mode: LaunchMode.externalApplication);
  }

  void _contactSheet() {
    final contacts = a.contacts;
    if (contacts.isEmpty) {
      showToast(context, 'Aucun numéro renseigné pour cette annonce.');
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Contacter l\'annonceur',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.secondary)),
              const SizedBox(height: 12),
              for (final c in contacts)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.phone_rounded, color: AppColors.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(c.phone, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      ),
                      _MiniAction(icon: Icons.call_rounded, color: AppColors.primary, onTap: () => _call(c.phone)),
                      if (c.whatsapp)
                        _MiniAction(icon: Icons.chat_rounded, color: const Color(0xFF25D366), onTap: () => _whatsapp(c.phone)),
                      if (c.viber)
                        _MiniAction(icon: Icons.phone_in_talk_rounded, color: const Color(0xFF7360F2), onTap: () => _viber(c.phone)),
                      if (c.telegram)
                        _MiniAction(icon: Icons.send_rounded, color: const Color(0xFF229ED9), onTap: () => _telegram(c.phone)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<(IconData, String, String)> _stats() {
    final out = <(IconData, String, String)>[];
    final isLand = a.propertyType?.categoryId == 'TERRAIN_FONCIER';
    final surface = isLand ? (a.landArea ?? a.area) : (a.area ?? a.builtArea);
    if (surface != null) out.add((Icons.square_foot_rounded, '${formatNumber(surface)} m²', 'Surface'));
    if (a.typology != null && a.typology!.isNotEmpty) out.add((Icons.grid_view_rounded, a.typology!, 'Typologie'));
    if (a.rooms != null) out.add((Icons.bed_rounded, '${a.rooms}', 'Chambres'));
    if (a.bathrooms != null) out.add((Icons.bathtub_outlined, '${a.bathrooms}', 'Salles de bain'));
    if (a.floors != null) out.add((Icons.stairs_rounded, '${a.floors}', 'Étages'));
    final park = a.property['parkingCount'];
    if (park is num && park > 0) out.add((Icons.garage_rounded, '$park', 'Garage'));
    return out.take(4).toList();
  }

  List<(String, String)> _characteristics() {
    final p = a.property;
    final out = <(String, String)>[];
    void add(String label, Object? v, {String suffix = ''}) {
      if (v == null) return;
      if (v is String && v.trim().isEmpty) return;
      if (v is num && v == 0) return;
      if (v is bool) {
        out.add((label, v ? 'Oui' : 'Non'));
        return;
      }
      out.add((label, '${v is num ? formatNumber(v) : prettyValue(v)}$suffix'));
    }

    add('Référence', a.reference);
    add('Type de bien', a.typeLabel);
    add('Transaction', a.transactionLabel);
    add('Surface terrain', p['landArea'], suffix: ' m²');
    add('Surface bâtie', p['builtArea'], suffix: ' m²');
    add('Configuration', p['configuration']);
    add('État', p['state']);
    add('Façades', p['facadesCount']);
    add('Salons', p['nbLivingRooms']);
    add('Suites', p['nbSuites']);
    add('WC', p['nbToilets']);
    add('Cuisine', p['kitchenType']);
    add('État cuisine', p['kitchenState']);
    add('Chauffage', p['heatingType']);
    add('Climatisation', p['acType']);
    add('Parking extérieur', p['outdoorParking']);
    add('Crédit bancaire', p['acceptsBankCredit']);
    if (a.type != 'SALE') {
      add('Caution', p['depositMonths'], suffix: ' mois');
      if (p['chargesIncluded'] == true) add('Charges', 'Comprises');
    }
    final avail = DateTime.tryParse(p['availableDate']?.toString() ?? '');
    if (avail != null) add('Disponible le', DateFormat('d MMMM y', 'fr').format(avail));
    add('Prix', a.priceType);
    return out;
  }

  List<String> _equipments() {
    final am = a.amenities;
    final out = <String>{};
    for (final key in ['kitchenEquipment', 'exteriorFeatures', 'utilities', 'securityFeatures', 'connectivity', 'conveniences']) {
      final v = am[key];
      if (v is List) out.addAll(v.map(prettyValue));
    }
    return out.where((e) => e.isNotEmpty).toList();
  }

  @override
  Widget build(BuildContext context) {
    final images = a.images;
    final cat = a.category;
    final stats = _stats();
    final chars = _characteristics();
    final equip = _equipments();
    final owner = a.owner;

    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            expandedHeight: 380,
            pinned: true,
            stretch: true,
            backgroundColor: AppColors.secondary,
            automaticallyImplyLeading: false,
            titleSpacing: 12,
            title: Row(
              children: [
                GlassButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.pop(context)),
                const Spacer(),
                GlassButton(
                  icon: Icons.ios_share_rounded,
                  onTap: () => SharePlus.instance.share(ShareParams(
                      text: '${a.title} - ${formatPrice(a)}\n${AppConfig.siteUrl}/announces/${a.id}')),
                ),
                const SizedBox(width: 10),
                FavoriteButton(announce: a, size: 42),
              ],
            ),
            flexibleSpace: FlexibleSpaceBar(
              stretchModes: const [StretchMode.zoomBackground],
              background: Stack(
                fit: StackFit.expand,
                children: [
                  images.length <= 1
                      ? Hero(tag: widget.heroTag, child: NetImage(images.isEmpty ? null : images.first))
                      : PageView.builder(
                          controller: _gallery,
                          itemCount: images.length,
                          onPageChanged: (i) => setState(() => _photo = i),
                          itemBuilder: (_, i) => GestureDetector(
                            onTap: () => _openViewer(images, i),
                            child: i == 0
                                ? Hero(tag: widget.heroTag, child: NetImage(images[i]))
                                : NetImage(images[i]),
                          ),
                        ),
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0, 0.25, 0.7, 1],
                          colors: [Colors.black.withValues(alpha: 0.35), Colors.transparent, Colors.transparent, Colors.black.withValues(alpha: 0.35)],
                        ),
                      ),
                    ),
                  ),
                  if (images.length > 1)
                    Positioned(
                      right: 16,
                      bottom: 40,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(children: [
                          const Icon(Icons.photo_library_outlined, color: Colors.white, size: 15),
                          const SizedBox(width: 5),
                          Text('${_photo + 1} / ${images.length}',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12)),
                        ]),
                      ),
                    ),
                  if (images.length > 1)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 44,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          images.length.clamp(0, 8),
                          (i) => AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: i == _photo ? 20 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: i == _photo ? Colors.white : Colors.white.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(24),
              child: Container(
                height: 26,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    _Tag(a.transactionLabel, a.isSale ? AppColors.primary : AppColors.secondary, filled: true),
                    _Tag(a.typeLabel, cat?.color ?? defaultCategoryColor, icon: cat?.icon),
                    if (a.exclusive) const _Tag('Exclusivité', Color(0xFFF59E0B), icon: Icons.star_rounded),
                  ]),
                  const SizedBox(height: 12),
                  Text(a.title,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.text, height: 1.25)),
                  const SizedBox(height: 8),
                  Row(children: [
                    const Icon(Icons.location_on_rounded, color: AppColors.primary, size: 18),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        [a.street, a.location].where((e) => e.isNotEmpty).join(', '),
                        style: const TextStyle(color: AppColors.textMuted),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  ShaderMask(
                    shaderCallback: (r) => AppColors.primaryGradient.createShader(r),
                    child: Text(formatPrice(a),
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                  if (a.priceType == 'NEGOTIABLE')
                    const Text('Prix négociable', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                  if (stats.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          for (var i = 0; i < stats.length; i++) ...[
                            if (i > 0) Container(width: 1, height: 36, color: AppColors.border),
                            Expanded(
                              child: Column(children: [
                                Icon(stats[i].$1, color: AppColors.primary, size: 22),
                                const SizedBox(height: 6),
                                Text(stats[i].$2,
                                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.secondary)),
                                Text(stats[i].$3, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                              ]),
                            ),
                          ],
                        ],
                      ),
                    ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.2),
                  ],
                  if (a.description.isNotEmpty) ...[
                    const _H('Description'),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 300),
                      alignment: Alignment.topCenter,
                      child: Text(
                        a.description,
                        maxLines: _expanded ? null : 4,
                        overflow: _expanded ? null : TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xFF4B5563), height: 1.55),
                      ),
                    ),
                    if (a.description.length > 180)
                      GestureDetector(
                        onTap: () => setState(() => _expanded = !_expanded),
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(_expanded ? 'Réduire' : 'Lire la suite',
                              style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
                        ),
                      ),
                  ],
                  if (chars.isNotEmpty) ...[
                    const _H('Caractéristiques'),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.border),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < chars.length; i++)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              decoration: BoxDecoration(
                                color: i.isEven ? Colors.white : AppColors.background,
                                borderRadius: i == 0
                                    ? const BorderRadius.vertical(top: Radius.circular(18))
                                    : i == chars.length - 1
                                        ? const BorderRadius.vertical(bottom: Radius.circular(18))
                                        : null,
                              ),
                              child: Row(children: [
                                Expanded(
                                    child: Text(chars[i].$1,
                                        style: const TextStyle(color: AppColors.textMuted, fontSize: 13.5))),
                                Flexible(
                                  child: Text(chars[i].$2,
                                      textAlign: TextAlign.end,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600, color: AppColors.secondary, fontSize: 13.5)),
                                ),
                              ]),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (equip.isNotEmpty) ...[
                    const _H('Équipements'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final e in equip)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.check_circle_rounded, size: 16, color: AppColors.primary),
                              const SizedBox(width: 6),
                              Text(e, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.secondary)),
                            ]),
                          ),
                      ],
                    ),
                  ],
                  if (a.videos.isNotEmpty || a.mapsLink != null) ...[
                    const _H('Plus d\'informations'),
                    if (a.videos.isNotEmpty)
                      _LinkTile(
                        icon: Icons.play_circle_outline_rounded,
                        label: a.videos.length > 1 ? 'Voir les ${a.videos.length} vidéos' : 'Voir la vidéo',
                        onTap: () => launchUrl(Uri.parse(a.videos.first), mode: LaunchMode.externalApplication),
                      ),
                    if (a.mapsLink != null)
                      _LinkTile(
                        icon: Icons.map_outlined,
                        label: 'Voir sur la carte',
                        onTap: () => launchUrl(Uri.parse(a.mapsLink!), mode: LaunchMode.externalApplication),
                      ),
                  ],
                  if (owner != null) ...[
                    const _H('Annonceur'),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(children: [
                        ClipOval(
                          child: SizedBox(
                            width: 52,
                            height: 52,
                            child: owner.avatar != null && owner.avatar!.isNotEmpty
                                ? NetImage(AppConfig.mediaUrl(owner.avatar))
                                : Container(
                                    decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
                                    alignment: Alignment.center,
                                    child: Text(owner.name.substring(0, 1).toUpperCase(),
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 20)),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(owner.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.secondary)),
                            const SizedBox(height: 2),
                            Row(children: [
                              Icon(owner.isPro ? Icons.verified_rounded : Icons.person_rounded,
                                  size: 14, color: owner.isPro ? AppColors.brandBlue : AppColors.textMuted),
                              const SizedBox(width: 4),
                              Text(owner.isPro ? 'Professionnel' : 'Particulier',
                                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                            ]),
                          ]),
                        ),
                      ]),
                    ),
                  ],
                  const SizedBox(height: 120),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.of(context).padding.bottom),
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: Color(0x1A003B4A), blurRadius: 20, offset: Offset(0, -6))],
        ),
        child: Row(children: [
          if (a.contacts.any((c) => c.whatsapp)) ...[
            GestureDetector(
              onTap: () => _whatsapp(a.contacts.firstWhere((c) => c.whatsapp).phone),
              child: Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: const Color(0xFF25D366).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.chat_rounded, color: Color(0xFF25D366)),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: GradientButton(label: 'Contacter', icon: Icons.call_rounded, onPressed: _contactSheet),
          ),
        ]),
      ).animate().slideY(begin: 1, duration: 450.ms, curve: Curves.easeOutCubic),
    );
  }

  void _openViewer(List<String> images, int start) {
    Navigator.of(context).push(PageRouteBuilder(
      opaque: false,
      pageBuilder: (_, __, ___) => _PhotoViewer(images: images, start: start),
      transitionsBuilder: (_, anim, __, c) => FadeTransition(opacity: anim, child: c),
    ));
  }
}

class _PhotoViewer extends StatefulWidget {
  final List<String> images;
  final int start;
  const _PhotoViewer({required this.images, required this.start});
  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final controller = PageController(initialPage: widget.start);
  late int index = widget.start;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        PageView.builder(
          controller: controller,
          itemCount: widget.images.length,
          onPageChanged: (i) => setState(() => index = i),
          itemBuilder: (_, i) => InteractiveViewer(
            minScale: 1,
            maxScale: 4,
            child: Center(child: NetImage(widget.images[i], fit: BoxFit.contain)),
          ),
        ),
        Positioned(
          top: MediaQuery.of(context).padding.top + 8,
          left: 12,
          right: 16,
          child: Row(children: [
            GlassButton(icon: Icons.close_rounded, onTap: () => Navigator.pop(context)),
            const Spacer(),
            Text('${index + 1} / ${widget.images.length}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ]),
        ),
      ]),
    );
  }
}

class _H extends StatelessWidget {
  final String text;
  const _H(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 12),
        child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.secondary)),
      );
}

class _Tag extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  final bool filled;
  const _Tag(this.text, this.color, {this.icon, this.filled = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: filled ? color : color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: filled ? Colors.white : color), const SizedBox(width: 5)],
          Text(text,
              style: TextStyle(color: filled ? Colors.white : color, fontWeight: FontWeight.w700, fontSize: 12)),
        ]),
      );
}

class _MiniAction extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _MiniAction({required this.icon, required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Material(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: SizedBox(width: 42, height: 42, child: Icon(icon, color: color, size: 21)),
          ),
        ),
      );
}

class _LinkTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _LinkTile({required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Icon(icon, color: AppColors.primary),
                const SizedBox(width: 12),
                Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.secondary))),
                const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
              ]),
            ),
          ),
        ),
      );
}
