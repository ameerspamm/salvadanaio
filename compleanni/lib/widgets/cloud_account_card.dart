import 'package:flutter/material.dart';

import '../services/cloud_service.dart';

/// Credenziali inserite nel dialogo di accesso con email.
class CredenzialiEmail {
  const CredenzialiEmail({
    required this.email,
    required this.password,
    required this.registra,
  });

  final String email;
  final String password;
  final bool registra;
}

/// Mostra il dialogo per accedere o registrarsi con email e password.
Future<CredenzialiEmail?> mostraDialogoCredenziali(BuildContext context) {
  return showDialog<CredenzialiEmail>(
    context: context,
    builder: (context) => const _DialogoCredenziali(),
  );
}

/// Scheda per l'accesso facoltativo e il backup nel cloud.
class CloudAccountCard extends StatelessWidget {
  const CloudAccountCard({
    super.key,
    required this.utente,
    required this.occupato,
    required this.onGoogle,
    required this.onEmail,
    required this.onEsci,
    required this.onSincronizza,
  });

  final CloudUtente? utente;
  final bool occupato;
  final VoidCallback onGoogle;
  final VoidCallback onEmail;
  final VoidCallback onEsci;
  final VoidCallback onSincronizza;

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: schema.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: schema.outlineVariant),
      ),
      child: utente == null
          ? _nonConnesso(context, schema)
          : _connesso(context, schema, utente!),
    );
  }

  Widget _nonConnesso(BuildContext context, ColorScheme schema) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: schema.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.cloud_outlined,
                size: 21,
                color: schema.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Salva i compleanni nel cloud',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Facoltativo: accedi per ritrovarli su altri dispositivi.',
                    style: TextStyle(
                      color: schema.onSurfaceVariant,
                      fontSize: 12.5,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            FilledButton.icon(
              onPressed: occupato ? null : onGoogle,
              icon: const Icon(Icons.login, size: 18),
              label: const Text('Accedi con Google'),
            ),
            OutlinedButton.icon(
              onPressed: occupato ? null : onEmail,
              icon: const Icon(Icons.mail_outline, size: 18),
              label: const Text('Accedi con email'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _connesso(
    BuildContext context,
    ColorScheme schema,
    CloudUtente account,
  ) {
    return Row(
      children: <Widget>[
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: schema.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.cloud_done_outlined,
            size: 21,
            color: schema.onPrimaryContainer,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Cloud attivo',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                account.email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: schema.onSurfaceVariant,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Sincronizza ora',
          onPressed: occupato ? null : onSincronizza,
          icon: const Icon(Icons.sync),
        ),
        TextButton(
          onPressed: occupato ? null : onEsci,
          child: const Text('Esci'),
        ),
      ],
    );
  }
}

class _DialogoCredenziali extends StatefulWidget {
  const _DialogoCredenziali();

  @override
  State<_DialogoCredenziali> createState() => _DialogoCredenzialiState();
}

class _DialogoCredenzialiState extends State<_DialogoCredenziali> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _registrazione = false;
  bool _mostraPassword = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _invia() {
    if (_formKey.currentState?.validate() != true) {
      return;
    }
    Navigator.of(context).pop(
      CredenzialiEmail(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        registra: _registrazione,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const Icon(Icons.cloud_outlined),
      title: Text(
        _registrazione ? 'Registrati con email' : 'Accedi con email',
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const <String>[AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.mail_outline),
                ),
                validator: (valore) {
                  final email = (valore ?? '').trim();
                  final valida = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                      .hasMatch(email);
                  if (!valida) {
                    return 'Inserisci un indirizzo email valido.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passwordController,
                obscureText: !_mostraPassword,
                autofillHints: <String>[
                  _registrazione
                      ? AutofillHints.newPassword
                      : AutofillHints.password,
                ],
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _invia(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  helperText: _registrazione
                      ? 'Almeno 8 caratteri.'
                      : null,
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: _mostraPassword
                        ? 'Nascondi password'
                        : 'Mostra password',
                    onPressed: () => setState(
                      () => _mostraPassword = !_mostraPassword,
                    ),
                    icon: Icon(
                      _mostraPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
                validator: (valore) {
                  final password = valore ?? '';
                  if (_registrazione) {
                    if (password.length < 8) {
                      return 'Usa almeno 8 caratteri.';
                    }
                  } else if (password.isEmpty) {
                    return 'Inserisci la password.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () =>
                      setState(() => _registrazione = !_registrazione),
                  child: Text(
                    _registrazione
                        ? 'Hai già un account? Accedi'
                        : 'Non hai un account? Registrati',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annulla'),
        ),
        FilledButton(
          onPressed: _invia,
          child: Text(_registrazione ? 'Registrati' : 'Accedi'),
        ),
      ],
    );
  }
}
