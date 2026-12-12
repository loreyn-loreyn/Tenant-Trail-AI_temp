import 'package:material_ui/material_ui.dart';

import '../../../backend/models/issue_note.dart';
import '../../../core/theme/issue_details_colors.dart';
import '../utils/detail_format.dart';

class NotesTab extends StatefulWidget {
  const NotesTab({super.key, required this.notes, required this.onAdd});

  final List<IssueNote> notes;

  final Future<bool> Function(String text) onAdd;

  @override
  State<NotesTab> createState() => _NotesTabState();
}

class _NotesTabState extends State<NotesTab> {
  final _controller = TextEditingController();
  bool _sending = false;
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final hasText = _controller.text.trim().isNotEmpty;
      if (hasText != _hasText) setState(() => _hasText = hasText);
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final saved = await widget.onAdd(text);
    if (!mounted) return;
    setState(() => _sending = false);
    if (saved) _controller.clear();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.notes.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 28),
            child: Center(
              child: Column(
                children: [
                  Text(
                    'No notes yet',
                    style: TextStyle(
                      fontSize: 18.5,
                      fontWeight: FontWeight.w700,
                      color: DetailColors.neutral,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Share updates about this repair here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15.5,
                      color: DetailColors.secondary,
                    ),
                  ),
                ],
              ),
            ),
          )
        else ...[
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: DetailColors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: DetailColors.line),
            ),
            child: Column(
              children: [
                for (var i = 0; i < widget.notes.length; i++) ...[
                  _NoteRow(note: widget.notes[i]),
                  if (i < widget.notes.length - 1)
                    const Divider(
                      height: 1,
                      thickness: 1,
                      indent: 70,
                      endIndent: 16,
                      color: DetailColors.line,
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        Container(
          decoration: BoxDecoration(
            color: DetailColors.card,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: DetailColors.line),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  textCapitalization: TextCapitalization.sentences,
                  minLines: 1,
                  maxLines: 4,
                  onSubmitted: (_) => _send(),
                  style: const TextStyle(
                    fontSize: 16.5,
                    color: DetailColors.neutral,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Write a message...',
                    hintStyle: TextStyle(
                      fontSize: 16.5,
                      color: DetailColors.tertiary,
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 15,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  decoration: BoxDecoration(
                    color: _hasText
                        ? DetailColors.primary
                        : DetailColors.surfaceVariant,
                    shape: BoxShape.circle,
                  ),
                  child: Material(
                    color: Colors.transparent,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: (_sending || !_hasText) ? null : _send,
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: Center(
                          child: _sending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(
                                  Icons.arrow_upward_rounded,
                                  size: 20,
                                  color: _hasText
                                      ? Colors.white
                                      : DetailColors.tertiary,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({required this.note});

  final IssueNote note;

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final isLandlord = note.byLandlord;
    final name = note.authorName ?? 'Unknown';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: isLandlord
                  ? DetailColors.primary
                  : DetailColors.surfaceVariant,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              _initials(name),
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
                color: isLandlord ? Colors.white : DetailColors.neutral,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  text: TextSpan(
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: DetailColors.neutral,
                    ),
                    children: [
                      TextSpan(text: name),
                      TextSpan(
                        text: isLandlord ? ' · Landlord' : ' · Tenant',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: isLandlord
                              ? DetailColors.primary
                              : DetailColors.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${fmtDate(note.createdAt)}, ${fmtTime(note.createdAt)}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: DetailColors.tertiary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  note.body,
                  style: const TextStyle(
                    fontSize: 17,
                    height: 1.5,
                    color: DetailColors.neutral,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
