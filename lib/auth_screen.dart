import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthScreen extends StatefulWidget {
  final VoidCallback? onSignUp;

  AuthScreen({this.onSignUp});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;

  final _formKey = GlobalKey<FormState>();
  bool _isLogin = true;
  bool _obscure = true;

  String _nom = '';
  String _email = '';
  String _password = '';
  final TextEditingController _nomController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final FocusNode _nomFocus = FocusNode();

  // Popup handled by AuthWrapper in main.dart (to avoid duplicate dialogs)

  void _submit() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    try {
      if (_isLogin) {
        await _auth.signInWithEmailAndPassword(
          email: _email,
          password: _password,
        );
        // success popup is displayed by the AuthWrapper after auth state changes
      } else {
        if (widget.onSignUp != null) widget.onSignUp!();
        UserCredential cred = await _auth.createUserWithEmailAndPassword(
          email: _email,
          password: _password,
        );

        await _firestore.collection('users').doc(cred.user!.uid).set({
          'nom': _nom,
          'email': _email,
          'date_creation': Timestamp.now(),
        });

        // AuthWrapper will show the success popup after the user appears in authStateChanges
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _forgotPasswordFlow() async {
    final TextEditingController dlgEmail = TextEditingController();

    if (_emailController.text.isNotEmpty) {
      dlgEmail.text = _emailController.text;
    }

    final email = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mot de passe oublié'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              "Entrez votre email pour recevoir un lien de réinitialisation.",
            ),
            const SizedBox(height: 15),
            TextField(
              controller: dlgEmail,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Votre email',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, dlgEmail.text.trim()),
            child: const Text('Envoyer'),
          ),
        ],
      ),
    );

    if (email == null || email.isEmpty) return;

    try {
      await _auth.sendPasswordResetEmail(email: email);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Email de réinitialisation envoyé ! Vérifiez vos spams.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur : ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _nomFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nomController.dispose();
    _emailController.dispose();
    _nomFocus.dispose();
    super.dispose();
  }

  String _formatNom(String input) {
    final lettersOnly = input.replaceAll(RegExp('[^A-Za-zèé]'), '');
    if (lettersOnly.isEmpty) return '';

    String first = lettersOnly.substring(0, 1);
    if (first == 'è' || first == 'é') {
      first = 'E';
    } else {
      first = first.toUpperCase();
    }

    final rest = lettersOnly.length > 1
        ? lettersOnly.substring(1).toLowerCase()
        : '';
    return first + rest;
  }

  void _onNomChanged(String val) {
    final formatted = _formatNom(val);
    if (formatted != _nomController.text) {
      _nomController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Positioned(
            top: -120,
            right: -100,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 500),
              height: 280,
              width: 280,
              decoration: BoxDecoration(
                color: Colors.blue.shade400,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(_isLogin ? 180 : 120),
                ),
              ),
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 80),
                  Text(
                    _isLogin ? "Connexion" : "Inscription",
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isLogin
                        ? "Heureux de vous revoir !"
                        : "Créez votre compte en quelques secondes",
                    style: TextStyle(fontSize: 15, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 40),

                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        if (!_isLogin)
                          _champ(
                            label: "Nom",
                            icon: Icons.person_outline,
                            iconColor: Colors.blue,
                            controller: _nomController,
                            focusNode: _nomFocus,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp('[A-Za-zèé]'),
                              ),
                            ],
                            onChanged: _onNomChanged,
                            onSaved: (v) => _nom = _nomController.text,
                          ),

                        _champ(
                          label: "Adresse email",
                          icon: Icons.email_outlined,
                          iconColor: Colors.blue,
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Email requis';
                            if (!v.contains('@') || !v.contains('.')) {
                              return 'Adresse email invalide';
                            }
                            return null;
                          },
                          onSaved: (v) => _email = _emailController.text,
                        ),

                        _champ(
                          label: "Mot de passe",
                          icon: Icons.lock_outline,
                          iconColor: Colors.blue,
                          obscure: _obscure,
                          suffix: IconButton(
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                              color: Colors.blue,
                            ),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                          validator: (v) => (v == null || v.length < 6)
                              ? '6 caractères min.'
                              : null,
                          onSaved: (v) => _password = v!,
                        ),

                        if (_isLogin)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _forgotPasswordFlow,
                              child: const Text(
                                'Mot de passe oublié ?',
                                style: TextStyle(color: Colors.blue),
                              ),
                            ),
                          ),

                        const SizedBox(height: 25),

                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: Text(
                              _isLogin ? "SE CONNECTER" : "S'INSCRIRE",
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 30),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text("Nouveau ici ? "),
                            GestureDetector(
                              onTap: () => setState(() => _isLogin = !_isLogin),
                              child: Text(
                                _isLogin ? "Créer un compte" : "Se connecter",
                                style: const TextStyle(
                                  color: Colors.blue,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _champ({
    required String label,
    required IconData icon,
    required Color iconColor,
    bool obscure = false,
    Widget? suffix,
    FormFieldSetter<String>? onSaved,
    TextEditingController? controller,
    FocusNode? focusNode,
    List<TextInputFormatter>? inputFormatters,
    ValueChanged<String>? onChanged,
    FormFieldValidator<String>? validator,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        focusNode: focusNode,
        inputFormatters: inputFormatters,
        onChanged: onChanged,
        obscureText: obscure,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: iconColor),
          suffixIcon: suffix,
          filled: true,
          fillColor: Colors.grey.shade100,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
        ),
        validator:
            validator ??
            (v) => (v == null || v.isEmpty) ? 'Champ requis' : null,
        onSaved: onSaved,
      ),
    );
  }
}

void showGeneralPage({
  required BuildContext context,
  required Widget Function(BuildContext, Animation<double>, Animation<double>)
  pageBuilder,
}) {
  Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder(
      opaque: false,
      pageBuilder: pageBuilder,
      transitionsBuilder: (context, anim, secondaryAnim, child) {
        return FadeTransition(opacity: anim, child: child);
      },
    ),
  );
}
