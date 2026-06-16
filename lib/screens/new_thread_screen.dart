import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/forum_board.dart';
import '../models/forum_new_thread.dart';
import '../services/forum_repository.dart';
import '../widgets/surface_card.dart';
import 'login_screen.dart';

class NewThreadScreen extends StatefulWidget {
  const NewThreadScreen({
    super.key,
    required this.repository,
    required this.board,
  });

  final ForumRepository repository;
  final ForumBoard board;

  @override
  State<NewThreadScreen> createState() => _NewThreadScreenState();
}

class _NewThreadScreenState extends State<NewThreadScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _messageController = TextEditingController();

  NewThreadFormInfo? _postForm;
  String? _selectedTypeId;
  bool _loading = true;
  bool _submitting = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadPostForm());
  }

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadPostForm() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final loggedIn = await _ensureLoggedIn();
      if (!mounted) return;
      if (!loggedIn) {
        setState(() {
          _loading = false;
          _error = const ForumAuthException('请先登录');
        });
        return;
      }

      final form = await widget.repository.prepareNewThreadForm(
        boardUrl: widget.board.url,
      );
      if (!mounted) return;
      setState(() {
        _postForm = form;
        _selectedTypeId = _initialTypeId(form);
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

  Future<bool> _ensureLoggedIn() async {
    if (widget.repository.isLoggedIn) return true;
    final session = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LoginScreen(repository: widget.repository),
      ),
    );
    return session != null;
  }

  String? _initialTypeId(NewThreadFormInfo form) {
    final existing = form.formFields['typeid'];
    if (existing != null) return existing;
    if (form.typeOptions.isEmpty) return null;
    return form.typeOptions.first.value;
  }

  Future<void> _submit() async {
    final form = _postForm;
    if (form == null || _submitting) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final result = await widget.repository.submitThread(
        form: form,
        title: _titleController.text,
        message: _messageController.text,
        typeId: _selectedTypeId,
      );
      if (!mounted) return;

      if (result.success) {
        Navigator.of(context).pop(result);
        return;
      }

      setState(() {
        _error = result.message ?? '主题发布失败';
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
        title: const Text('发表主题'),
        actions: [
          IconButton(
            tooltip: '发布',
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
      body: SafeArea(
        child: _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && _postForm == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Material(
            color: Theme.of(context).colorScheme.errorContainer,
            borderRadius: AppRadii.card,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                '发帖表单加载失败\n$_error',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _loadPostForm,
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
                Center(
                  child: Text(
                    '发布到 ${widget.board.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: AppPalette.text,
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                ),
                const SizedBox(height: 16),
                if (_postForm?.typeOptions.isNotEmpty == true) ...[
                  DropdownButtonFormField<String>(
                    initialValue: _selectedTypeId,
                    decoration: const InputDecoration(
                      labelText: '分类',
                      prefixIcon: Icon(Icons.sell_outlined),
                    ),
                    items: [
                      for (final option in _postForm!.typeOptions)
                        DropdownMenuItem(
                          value: option.value,
                          child: Text(option.label),
                        ),
                    ],
                    onChanged: _submitting
                        ? null
                        : (value) => setState(() => _selectedTypeId = value),
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: _titleController,
                  enabled: !_submitting,
                  textInputAction: TextInputAction.next,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: '标题',
                    prefixIcon: Icon(Icons.title),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return '请输入标题';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _messageController,
                  enabled: !_submitting,
                  minLines: 10,
                  maxLines: 18,
                  textInputAction: TextInputAction.newline,
                  decoration: const InputDecoration(
                    labelText: '正文',
                    alignLabelWithHint: true,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return '请输入正文';
                    return null;
                  },
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Material(
                    color: Theme.of(context).colorScheme.errorContainer,
                    borderRadius: AppRadii.card,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        '主题发布失败\n$_error',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ),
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
                  label: Text(_submitting ? '发布中' : '发布'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
