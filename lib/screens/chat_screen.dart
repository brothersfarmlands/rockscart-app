
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../chatbot.dart';
import '../models.dart';
import '../pricing.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

class _Message {
  _Message({required this.fromUser, required this.text, this.links = const [], this.products = const []});
  final bool fromUser;
  final String text;
  final List<BotLink> links;
  final List<Product> products;
}

/// Chat assistant with ready-made answers. The conversation starts fresh each time.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final List<_Message> _messages = [_Message(fromUser: false, text: welcomeMessage)];
  final _draft = TextEditingController();
  final _scroll = ScrollController();
  bool _typing = false;

  @override
  void dispose() {
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }

  void _send(String raw) {
    final text = raw.trim();
    if (text.isEmpty || _typing) return;
    _draft.clear();
    setState(() {
      _messages.add(_Message(fromUser: true, text: text));
      _typing = true;
    });
    _toEnd();
    final store = context.read<Store>();
    askBot(store.api, text, orders: store.orders).then((answer) {
      if (!mounted) return;
      setState(() {
        _messages.add(_Message(fromUser: false, text: answer.text, links: answer.links, products: answer.products));
        _typing = false;
      });
      _toEnd();
    });
  }

  void _open(String route) => tabRoutes.contains(route) ? context.goTab(route) : context.go(route);

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final canSend = _draft.text.trim().isNotEmpty && !_typing;
    Widget avatar() => IconTile(Icons.smart_toy_outlined, size: 32, round: true, background: c.leafSoft);
    Widget bubble(String text, {required bool user, bool muted = false}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: user ? c.primary : c.card,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(user ? 16 : 6),
              bottomRight: Radius.circular(user ? 6 : 16),
            ),
            boxShadow: user ? null : c.cardShadow,
          ),
          child: Text(text, style: sans(14, color: user ? c.onPrimary : (muted ? c.mutedForeground : c.foreground), height: 1.5)),
        );

    return RcPage(
      nav: false,
      cartBar: false,
      header: const RcTopBar(title: botName, subtitle: 'Usually replies instantly'),
      bottomBar: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: 32,
          child: Semantics(
            label: 'Suggested questions',
            container: true,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: quickReplies.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => Semantics(
                button: true,
                child: GestureDetector(
                  onTap: () => _send(quickReplies[i]),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.secondary, borderRadius: BorderRadius.circular(99)),
                    child: Text(quickReplies[i], style: sans(12, weight: FontWeight.w700, color: c.primary)),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(children: [
            Expanded(
              child: Semantics(
                label: 'Type your message',
                child: TextField(
                  controller: _draft,
                  textInputAction: TextInputAction.send,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: _send,
                  style: sans(14, color: c.foreground),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Type your message…',
                    hintStyle: sans(14, color: c.mutedForeground),
                    filled: true,
                    fillColor: c.background,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: c.input)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: c.leaf, width: 2)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Opacity(
              opacity: canSend ? 1 : 0.5,
              child: CircleIconButton(icon: Icons.send_rounded, label: 'Send message', size: 44, background: c.primary, color: c.onPrimary, onTap: () => _send(_draft.text)),
            ),
          ]),
        ),
      ]),
      body: Semantics(
        label: 'Conversation',
        container: true,
        liveRegion: true,
        child: ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
          for (final m in _messages)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(mainAxisAlignment: m.fromUser ? MainAxisAlignment.end : MainAxisAlignment.start, crossAxisAlignment: CrossAxisAlignment.end, children: [
                if (!m.fromUser) ...[avatar(), const SizedBox(width: 8)],
                Flexible(
                  child: FractionallySizedBox(
                    widthFactor: 0.86,
                    alignment: m.fromUser ? Alignment.centerRight : Alignment.centerLeft,
                    child: Column(crossAxisAlignment: m.fromUser ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
                      Semantics(label: m.fromUser ? 'You' : 'Assistant', child: bubble(m.text, user: m.fromUser)),
                      for (final p in m.products)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: RcCard(
                            padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
                            onTap: () => context.go('/product/${p.id}'),
                            child: Row(children: [
                              RcImage(p.image, width: 48, height: 48, radius: 12, cacheWidth: 150),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(14, weight: FontWeight.w700, color: c.foreground)),
                                  Text(p.variants.first.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(12, color: c.mutedForeground)),
                                ]),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(8)),
                                child: Text(formatINR(p.variants.first.price), style: sans(12, weight: FontWeight.w800, color: c.onPrimary)),
                              ),
                            ]),
                          ),
                        ),
                      if (m.links.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Wrap(spacing: 8, runSpacing: 8, children: [
                            for (final l in m.links)
                              Semantics(
                                button: true,
                                child: GestureDetector(
                                  onTap: () => _open(l.route),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(99), border: Border.all(color: c.primary.withValues(alpha: 0.3))),
                                    child: Text(l.label, style: sans(12, weight: FontWeight.w700, color: c.primary)),
                                  ),
                                ),
                              ),
                          ]),
                        ),
                    ]),
                  ),
                ),
              ]),
            ),
          if (_typing)
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [avatar(), const SizedBox(width: 8), bubble('Typing…', user: false, muted: true)]),
        ]),
      ),
    );
  }
}
