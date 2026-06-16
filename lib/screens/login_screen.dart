import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/auth_session.dart';
import '../services/forum_repository.dart';
import '../widgets/surface_card.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.repository});

  final ForumRepository repository;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _answerController = TextEditingController();

  String _loginField = 'username';
  String _questionId = '0';
  bool _remember = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _answerController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final result = await widget.repository.login(
        username: _usernameController.text.trim(),
        password: _passwordController.text,
        loginField: _loginField,
        questionId: _questionId,
        answer: _answerController.text.trim(),
        remember: _remember,
      );
      if (!mounted) return;

      if (result.success && result.session != null) {
        Navigator.of(context).pop<AuthSession>(result.session);
        return;
      }

      setState(() {
        _error = result.message ?? '登录失败';
        _submitting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('登录远景论坛')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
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
                        '登录远景论坛',
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  color: AppPalette.text,
                                ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '登录态只保存在本次 App 运行内存中',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: AppPalette.textMuted,
                          ),
                    ),
                    const SizedBox(height: 16),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'username',
                          icon: Icon(Icons.person_outline),
                          label: Text('用户名'),
                        ),
                        ButtonSegment(
                          value: 'email',
                          icon: Icon(Icons.alternate_email),
                          label: Text('邮箱'),
                        ),
                      ],
                      selected: {_loginField},
                      onSelectionChanged: _submitting
                          ? null
                          : (value) =>
                              setState(() => _loginField = value.first),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _usernameController,
                      enabled: !_submitting,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: _loginField == 'email' ? '邮箱' : '用户名',
                        prefixIcon: const Icon(Icons.account_circle_outlined),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return '请输入账号';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _passwordController,
                      enabled: !_submitting,
                      obscureText: true,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: '密码',
                        prefixIcon: Icon(Icons.lock_outline),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) return '请输入密码';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _questionId,
                      decoration: const InputDecoration(
                        labelText: '安全提问',
                        prefixIcon: Icon(Icons.help_outline),
                      ),
                      items: const [
                        DropdownMenuItem(value: '0', child: Text('未设置请忽略')),
                        DropdownMenuItem(value: '1', child: Text('母亲的名字')),
                        DropdownMenuItem(value: '2', child: Text('爷爷的名字')),
                        DropdownMenuItem(value: '3', child: Text('父亲出生的城市')),
                        DropdownMenuItem(value: '4', child: Text('一位老师的名字')),
                        DropdownMenuItem(value: '5', child: Text('个人计算机型号')),
                        DropdownMenuItem(value: '6', child: Text('最喜欢的餐馆名称')),
                        DropdownMenuItem(
                          value: '7',
                          child: Text('驾驶执照最后四位数字'),
                        ),
                      ],
                      onChanged: _submitting
                          ? null
                          : (value) => setState(() {
                                _questionId = value ?? '0';
                                if (_questionId == '0') {
                                  _answerController.clear();
                                }
                              }),
                    ),
                    if (_questionId != '0') ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _answerController,
                        enabled: !_submitting,
                        decoration: const InputDecoration(
                          labelText: '安全提问答案',
                          prefixIcon: Icon(Icons.edit_note_outlined),
                        ),
                        validator: (value) {
                          if (_questionId != '0' &&
                              (value == null || value.trim().isEmpty)) {
                            return '请输入安全提问答案';
                          }
                          return null;
                        },
                      ),
                    ],
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _remember,
                      title: const Text('自动登录 Cookie'),
                      subtitle: const Text('仅保存在本次 App 运行内存中'),
                      onChanged: _submitting
                          ? null
                          : (value) => setState(() => _remember = value),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Material(
                        color: Theme.of(context).colorScheme.errorContainer,
                        borderRadius: AppRadii.card,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            _error!,
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onErrorContainer,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _submitting ? null : _submit,
                      icon: _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.login),
                      label: Text(_submitting ? '登录中' : '登录'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
