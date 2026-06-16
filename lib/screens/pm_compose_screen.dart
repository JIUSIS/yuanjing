import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/private_message.dart';
import '../services/forum_repository.dart';
import '../widgets/surface_card.dart';

class PmComposeScreen extends StatefulWidget {
  const PmComposeScreen({
    super.key,
    required this.repository,
    this.referer,
    this.initialRecipient,
  });

  final ForumRepository repository;
  final String? referer;
  final String? initialRecipient;

  @override
  State<PmComposeScreen> createState() => _PmComposeScreenState();
}

class _PmComposeScreenState extends State<PmComposeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _recipientController = TextEditingController();
  final _messageController = TextEditingController();

  PrivateMessageFormInfo? _form;
  bool _loading = true;
  bool _submitting = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _recipientController.text = widget.initialRecipient ?? '';
    _load();
  }

  @override
  void dispose() {
    _recipientController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final form = await widget.repository.preparePrivateMessageComposeForm(
        referer: widget.referer,
      );
      if (!mounted) return;
      if (_recipientController.text.trim().isEmpty &&
          form.recipientName?.isNotEmpty == true) {
        _recipientController.text = form.recipientName!;
      }
      setState(() {
        _form = form;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _submit() async {
    final form = _form;
    if (form == null || _submitting) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final result = await widget.repository.submitPrivateMessage(
        form: form,
        recipient: _recipientController.text,
        message: _messageController.text,
      );
      if (!mounted) return;
      if (result.success) {
        Navigator.of(context).pop(result);
        return;
      }
      setState(() {
        _error = result.message ?? '消息发送失败';
        _submitting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('发送消息'),
        actions: [
          IconButton(
            tooltip: '发送',
            onPressed: _loading || _submitting ? null : _submit,
            icon: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send),
          ),
        ],
      ),
      body: SafeArea(child: _buildBody(context)),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && _form == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ErrorBox(message: '发送表单加载失败\n$_error'),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            label: const Text('重试'),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        SurfaceCard(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '新私信',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppPalette.text,
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _recipientController,
                  enabled: !_submitting,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: '收件人',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return '请输入收件人';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _messageController,
                  enabled: !_submitting,
                  minLines: 8,
                  maxLines: 14,
                  textInputAction: TextInputAction.newline,
                  decoration: const InputDecoration(
                    labelText: '内容',
                    alignLabelWithHint: true,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return '请输入消息内容';
                    }
                    return null;
                  },
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  _ErrorBox(message: '消息发送失败\n$_error'),
                ],
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _submitting ? null : _submit,
                  icon: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                  label: Text(_submitting ? '发送中' : '发送'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.errorContainer,
      borderRadius: AppRadii.card,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          message,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onErrorContainer,
          ),
        ),
      ),
    );
  }
}
