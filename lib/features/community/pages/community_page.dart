import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/profile_avatar.dart';
import '../../../shared/widgets/social_share_sheet.dart';
import '../../auth/state/auth_controller.dart';

const communityTags = ['Semua', 'Jumat Berkah', 'Cerita UMKM', 'Apresiasi', 'Cerita Berbagi'];

/// SOCIAL-01 — Komunitas Berbagi (Social Technology & User-Generated Content).
class CommunityPage extends ConsumerStatefulWidget {
  const CommunityPage({super.key});

  @override
  ConsumerState<CommunityPage> createState() => _CommunityPageState();
}

class _CommunityPageState extends ConsumerState<CommunityPage> {
  String _tag = 'Semua';

  void _openComposer() {
    showShSheet<void>(
      context,
      title: 'Bagikan Cerita Kebaikan',
      builder: (ctx) => const _ComposerForm(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final posts = ref.watch(appStoreProvider.select((s) => s.communityPosts));
    final visible = _tag == 'Semua' ? posts : posts.where((p) => p.tag == _tag).toList();

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Komunitas Berbagi',
        actions: [
          ShButton(
            label: 'Tulis Cerita',
            icon: Icons.edit_outlined,
            small: true,
            onPressed: _openComposer,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            soft: true,
            child: Row(
              children: [
                const IconBox(icon: Icons.groups_rounded, bg: AppColors.forest700, fg: AppColors.white, size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Ruang Sosial Shareasa', style: AppText.cardTitle),
                      Text(
                        'Cerita nyata dari Donatur, Mitra UMKM, dan Penerima Manfaat.',
                        style: AppText.caption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ChipRow(
            options: communityTags,
            selected: _tag,
            onSelected: (v) => setState(() => _tag = v),
          ),
          const SizedBox(height: 12),
          if (visible.isEmpty)
            StateBox(
              icon: Icons.forum_outlined,
              title: 'Belum Ada Cerita di Tag Ini',
              message: 'Jadilah yang pertama membagikan pengalaman berbagi Anda.',
              actionLabel: 'Tulis Cerita',
              onAction: _openComposer,
            )
          else
            for (final post in visible) ...[
              ShCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ProfileAvatar(initials: initialsOf(post.authorName), size: 38),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(post.authorName, style: AppText.bodySm.w700),
                              Text('${post.authorRole.label} · ${post.createdAt}', style: AppText.micro.muted),
                            ],
                          ),
                        ),
                        StatusBadge(post.tag, tone: BadgeTone.forest),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(post.title, style: AppText.cardTitle),
                    const SizedBox(height: 4),
                    Text(post.body, style: AppText.bodySm.secondary.copyWith(height: 1.5)),
                    const Divider(height: 20),
                    Row(
                      children: [
                        InkWell(
                          onTap: () => ref.read(appStoreProvider.notifier).toggleLikePost(post.id),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            child: Row(
                              children: [
                                Icon(
                                  post.likedByMe ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                  size: 18,
                                  color: post.likedByMe ? const Color(0xFFE11D48) : AppColors.textMuted,
                                ),
                                const SizedBox(width: 5),
                                Text('${post.likesCount} Suka', style: AppText.caption.w700),
                              ],
                            ),
                          ),
                        ),
                        const Spacer(),
                        ShButton(
                          label: 'Bagikan',
                          icon: Icons.share_outlined,
                          variant: ShButtonVariant.ghost,
                          small: true,
                          onPressed: () => showSocialShareSheet(
                            context,
                            ref,
                            title: post.title,
                            description: '${post.authorName}: ${post.body}',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _ComposerForm extends ConsumerStatefulWidget {
  const _ComposerForm();

  @override
  ConsumerState<_ComposerForm> createState() => _ComposerFormState();
}

class _ComposerFormState extends ConsumerState<_ComposerForm> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  String _tag = 'Cerita Berbagi';

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final role = ref.read(authControllerProvider).role;
    ref.read(appStoreProvider.notifier).addCommunityPost(
          title: _title.text,
          body: _body.text,
          tag: _tag,
          authorRole: role,
        );
    Navigator.of(context).pop();
    showShToast(context, 'Cerita Anda berhasil dipublikasikan!', ToastType.success);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShDropdown<String>(
            label: 'Kategori Cerita',
            value: _tag,
            items: communityTags.where((t) => t != 'Semua').toList(),
            onChanged: (v) => setState(() => _tag = v),
          ),
          const SizedBox(height: 12),
          ShTextField(
            label: 'Judul Cerita',
            controller: _title,
            hint: 'Contoh: Berbagi 10 Porsi Makan Siang di Sukolilo',
            required: true,
            validator: Validators.all([Validators.required(), Validators.minLength(5)]),
          ),
          const SizedBox(height: 12),
          ShTextField(
            label: 'Cerita Anda',
            controller: _body,
            hint: 'Ceritakan pengalaman berbagi atau kesan Anda bersama Shareasa...',
            required: true,
            maxLines: 4,
            minLines: 4,
            validator: Validators.all([Validators.required(), Validators.minLength(12)]),
          ),
          const SizedBox(height: 16),
          ShButton(label: 'Publikasikan Cerita', block: true, onPressed: _save),
        ],
      ),
    );
  }
}
