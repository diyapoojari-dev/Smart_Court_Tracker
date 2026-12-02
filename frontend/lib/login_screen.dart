
import 'dart:async';

import 'package:flutter/material.dart';
import 'main.dart';
import 'db.dart';
import 'api_service.dart';
import 'notification_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  String? role;
  bool chooseAccountType = true;
  bool isSignUp = false;
  bool hidePassword = true;
  bool isLoading = false;
  String? error;

  final invitationCode = TextEditingController();
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();

  void selectRole(String value) {
    setState(() {
      role = value;
      chooseAccountType = false;
      error = null;
      email.clear();
      password.clear();
      name.clear();
      invitationCode.clear();
    });
  }

  Future<void> authenticate() async {
    final chosenRole = role;

    if (chosenRole == null || isLoading) return;

    if (isSignUp) {
      if (name.text.trim().isEmpty ||
          email.text.trim().isEmpty ||
          password.text.length < 10) {
        setState(() {
          error =
              'Enter your name, email, and a password with at least 10 characters.';
        });
        return;
      }
    } else if (email.text.trim().isEmpty ||
        password.text.isEmpty) {
      setState(() => error = 'Enter your email and password.');
      return;
    }

    setState(() {
      isLoading = true;
      error = null;
    });

    try {
      final user = await authenticateWithApi(
        email: email.text,
        password: password.text,
        role: chosenRole,
        signUp: isSignUp,
        name: name.text,
        invitationCode: invitationCode.text,
      );

      currentUser = user;

      await loadCasesFor(user);

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const Shell(),
        ),
      );

      // Register this signed-in user's device for FCM.
      // This runs separately so Firebase does not block login.
      unawaited(
        NotificationService.registerSignedInDevice(),
      );
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => error = e.message);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error =
              'Could not complete sign-in. Check that the FastAPI backend is running. Details: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    invitationCode.dispose();
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLawyer = role == 'lawyer';

    return Scaffold(
      backgroundColor: cream,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF17233C),
                          Color(0xFF354665),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 54,
                          width: 54,
                          decoration: BoxDecoration(
                            color: const Color(0x33FFFFFF),
                            borderRadius: BorderRadius.circular(17),
                          ),
                          child: const Icon(
                            Icons.account_balance_outlined,
                            color: Color(0xFFE9CB88),
                            size: 30,
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'SMART COURT TRACKER',
                          style: TextStyle(
                            color: Color(0xFFE9CB88),
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.8,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          chooseAccountType
                              ? 'A clearer view of every case.'
                              : (isSignUp
                                  ? 'Create your account.'
                                  : 'Welcome back.'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 27,
                            height: 1.18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Case updates, hearing reminders, and plain-language legal guidance — in one place.',
                          style: TextStyle(
                            color: Color(0xFFD8DFEB),
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  if (chooseAccountType) ...[
                    const Text(
                      'First, choose your mode',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'We’ll personalise your workspace for the way you use the tracker.',
                      style: TextStyle(
                        color: muted,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _RoleCard(
                      icon: Icons.person_outline_rounded,
                      title: 'I’m a client / case user',
                      subtitle:
                          'Follow your cases and get hearing reminders.',
                      selected: false,
                      onTap: () => selectRole('user'),
                    ),
                    _RoleCard(
                      icon: Icons.gavel_rounded,
                      title: 'I’m a lawyer',
                      subtitle:
                          'Track client matters and review hearing changes.',
                      selected: false,
                      onTap: () => selectRole('lawyer'),
                    ),
                    const SizedBox(height: 14),
                    const Center(
                      child: Text(
                        'DEMO PROJECT · SAMPLE DATA ONLY',
                        style: TextStyle(
                          fontSize: 10,
                          letterSpacing: 1.2,
                          color: muted,
                        ),
                      ),
                    ),
                  ] else ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        IconButton(
                          tooltip: 'Change account type',
                          onPressed: () {
                            setState(() {
                              chooseAccountType = true;
                              error = null;
                            });
                          },
                          icon: const Icon(Icons.arrow_back),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white,
                          ),
                        ),
                        Text(
                          isLawyer
                              ? 'Lawyer workspace'
                              : 'Client workspace',
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            color: ink,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE9E4D8),
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Text(
                            isLawyer ? 'LAWYER' : 'CLIENT',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _ModeTab(
                                  label: 'Sign in',
                                  selected: !isSignUp,
                                  onTap: () {
                                    setState(() {
                                      isSignUp = false;
                                      error = null;
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _ModeTab(
                                  label: 'Create account',
                                  selected: isSignUp,
                                  onTap: () {
                                    setState(() {
                                      isSignUp = true;
                                      error = null;
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),

                          if (isSignUp) ...[
                            const _FieldLabel('Full name'),
                            const SizedBox(height: 6),
                            TextField(
                              controller: name,
                              textCapitalization:
                                  TextCapitalization.words,
                              decoration: const InputDecoration(
                                hintText: 'Your name',
                                prefixIcon:
                                    Icon(Icons.person_outline),
                              ),
                            ),
                            const SizedBox(height: 14),
                            if (!isLawyer) ...[
                              const _FieldLabel('Invitation code (optional)'),
                              const SizedBox(height: 6),
                              TextField(
                                controller: invitationCode,
                                decoration: const InputDecoration(
                                  hintText: 'Paste code shared by your lawyer',
                                  prefixIcon: Icon(Icons.mark_email_read_outlined),
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],
                          ],

                          const _FieldLabel('Email address'),
                          const SizedBox(height: 6),
                          TextField(
                            controller: email,
                            keyboardType:
                                TextInputType.emailAddress,
                            autocorrect: false,
                            decoration: const InputDecoration(
                              hintText: 'you@example.com',
                              prefixIcon: Icon(Icons.mail_outline),
                            ),
                          ),
                          const SizedBox(height: 14),

                          const _FieldLabel('Password'),
                          const SizedBox(height: 6),
                          TextField(
                            controller: password,
                            obscureText: hidePassword,
                            decoration: InputDecoration(
                              hintText: isSignUp
                                  ? 'At least 10 characters'
                                  : 'Enter your password',
                              prefixIcon:
                                  const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                onPressed: () {
                                  setState(() {
                                    hidePassword = !hidePassword;
                                  });
                                },
                                icon: Icon(
                                  hidePassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                              ),
                            ),
                          ),

                          if (error != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              error!,
                              style: const TextStyle(
                                color: Color(0xFFB3261E),
                                height: 1.35,
                              ),
                            ),
                          ],

                          const SizedBox(height: 18),
                          FilledButton.icon(
                            onPressed:
                                isLoading ? null : authenticate,
                            icon: isLoading
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Icon(
                                    isSignUp
                                        ? Icons.person_add_alt_1
                                        : Icons.login,
                                  ),
                            label: Text(
                              isLoading
                                  ? 'Connecting…'
                                  : (isSignUp
                                      ? 'Create account'
                                      : 'Sign in'),
                            ),
                          ),

                          if (!isSignUp) ...[
                            const SizedBox(height: 18),
                            Container(
                              padding: const EdgeInsets.all(13),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF7F4ED),
                                borderRadius:
                                    BorderRadius.circular(14),
                              ),
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Try the demo',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: ink,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  SelectableText(
                                    isLawyer
                                        ? 'lawyer1@smartcourt.demo  ·  DemoPass!2026'
                                        : 'client1@smartcourt.demo  ·  DemoPass!2026',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: muted,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  OutlinedButton(
                                    onPressed: () {
                                      setState(() {
                                        email.text = isLawyer
                                            ? 'lawyer1@smartcourt.demo'
                                            : 'client1@smartcourt.demo';
                                        password.text =
                                            'DemoPass!2026';
                                        error = null;
                                      });
                                    },
                                    child: const Text(
                                      'Fill demo credentials',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),
                    const Text(
                      'Demo note: sign-in and case data are served by the FastAPI backend. Demo records are synthetic.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: muted,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected ? navy : line,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1EBDD),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(
                      icon,
                      color: navy,
                      size: 25,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            color: muted,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 15,
                    color: muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _ModeTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: selected
                ? navy
                : const Color(0xFFF5F3EE),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? Colors.white : muted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
      );
}
