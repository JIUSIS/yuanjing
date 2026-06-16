import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/profile_edit.dart';
import '../services/forum_repository.dart';
import '../widgets/surface_card.dart';
import 'login_screen.dart';

class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key, required this.repository});

  final ForumRepository repository;

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _formKey = GlobalKey<FormState>();
  final _controllers = <String, TextEditingController>{};
  final _selectValues = <String, String>{};

  ProfileEditFormInfo? _profileForm;
  bool _loading = true;
  bool _submitting = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadForm());
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadForm() async {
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

      final form = await widget.repository.prepareProfileEditForm();
      if (!mounted) return;
      _resetFieldState(form);
      setState(() {
        _profileForm = form;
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

  void _resetFieldState(ProfileEditFormInfo form) {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _controllers.clear();
    _selectValues.clear();

    for (final field in form.fields) {
      switch (field.type) {
        case ProfileEditFieldType.text:
          _controllers[field.name] = TextEditingController(text: field.value);
          break;
        case ProfileEditFieldType.select:
          _selectValues[field.name] = _initialSelectValue(field);
          break;
      }
    }
  }

  String _initialSelectValue(ProfileEditField field) {
    if (field.options.any((option) => option.value == field.value)) {
      return field.value;
    }
    return field.options.isEmpty ? '' : field.options.first.value;
  }

  Future<void> _submit() async {
    final form = _profileForm;
    if (form == null || _submitting) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    final values = <String, String>{};
    for (final field in form.fields) {
      switch (field.type) {
        case ProfileEditFieldType.text:
          values[field.name] = _controllers[field.name]?.text.trim() ?? '';
          break;
        case ProfileEditFieldType.select:
          values[field.name] = _selectValues[field.name] ?? field.value;
          break;
      }
    }

    try {
      final result = await widget.repository.submitProfileEdit(
        form: form,
        values: values,
      );
      if (!mounted) return;

      if (result.success) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(result.message ?? '资料已保存')),
          );
        Navigator.of(context).pop(true);
        return;
      }

      setState(() {
        _error = result.message ?? '资料保存失败';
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
        title: const Text('修改资料'),
        actions: [
          IconButton(
            tooltip: '保存',
            onPressed: _loading || _submitting ? null : _submit,
            icon: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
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

    if (_error != null && _profileForm == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ErrorBox(message: '资料表单加载失败\n$_error'),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _loadForm,
            icon: const Icon(Icons.refresh),
            label: const Text('重试'),
          ),
        ],
      );
    }

    final form = _profileForm;
    if (form == null) {
      return const Center(child: Text('没有可编辑资料'));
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
                    '基础资料',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: AppPalette.text,
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                ),
                const SizedBox(height: 16),
                for (final field in form.fields) ...[
                  _ProfileFieldEditor(
                    field: field,
                    enabled: !_submitting,
                    controller: _controllers[field.name],
                    selectedValue: _selectValues[field.name],
                    onSelected: (value) {
                      if (value == null) return;
                      setState(() => _selectValues[field.name] = value);
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                if (_error != null) ...[
                  _ErrorBox(message: '资料保存失败\n$_error'),
                  const SizedBox(height: 12),
                ],
                FilledButton.icon(
                  onPressed: _submitting ? null : _submit,
                  icon: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(_submitting ? '保存中' : '保存资料'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileFieldEditor extends StatelessWidget {
  const _ProfileFieldEditor({
    required this.field,
    required this.enabled,
    required this.controller,
    required this.selectedValue,
    required this.onSelected,
  });

  final ProfileEditField field;
  final bool enabled;
  final TextEditingController? controller;
  final String? selectedValue;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    switch (field.type) {
      case ProfileEditFieldType.text:
        return TextFormField(
          controller: controller,
          enabled: enabled,
          decoration: InputDecoration(
            labelText: field.label,
            helperText: field.help,
          ),
        );
      case ProfileEditFieldType.select:
        return DropdownButtonFormField<String>(
          initialValue: selectedValue,
          decoration: InputDecoration(
            labelText: field.label,
            helperText: field.help,
          ),
          items: [
            for (final option in field.options)
              DropdownMenuItem(
                value: option.value,
                child: Text(option.label),
              ),
          ],
          onChanged: enabled ? onSelected : null,
        );
    }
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
