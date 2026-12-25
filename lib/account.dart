import 'catalog_view.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'domain.dart';

String digits(String s) => s.replaceAll(RegExp(r'[ ()-]'), '');
DocumentReference<Map<String, dynamic>> account(String uid) =>
    FirebaseFirestore.instance.collection('users').doc(uid);

String authMessage(String code) => switch (code) {
      'email-already-in-use' =>
        'Этот email уже зарегистрирован. Войдите в аккаунт.',
      'invalid-email' => 'Проверьте адрес почты.',
      'weak-password' => 'Выберите более сложный пароль.',
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' =>
        'Проверьте почту и пароль.',
      'too-many-requests' => 'Слишком много попыток. Попробуйте позднее.',
      'operation-not-allowed' =>
        'Включите Email/Password в Firebase Authentication.',
      'network-request-failed' =>
        'Нет соединения. Проверьте сеть или запустите эмуляторы Firebase.',
      _ => 'Ошибка Firebase ($code). Попробуйте снова.',
    };

class SignIn extends StatefulWidget {
  const SignIn({super.key});
  @override
  State<SignIn> createState() => _SignInState();
}

class _SignInState extends State<SignIn> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController(), password = TextEditingController();
  bool register = false, busy = false, hidden = true;
  String error = '';
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final auth = FirebaseAuth.instance;
      if (register) {
        await auth.createUserWithEmailAndPassword(
            email: email.text.trim(), password: password.text);
      } else {
        await auth.signInWithEmailAndPassword(
            email: email.text.trim(), password: password.text);
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => error = authMessage(e.code));
    } catch (_) {
      if (mounted)
        setState(() => error = 'Не удалось подключиться к Firebase.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: GatePanel(
            child: Form(
                key: form,
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Brand(),
                      const SizedBox(height: 32),
                      Text(register ? 'Регистрация' : 'Вход в аккаунт',
                          style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 24),
                      TextFormField(
                          controller: email,
                          textInputAction: TextInputAction.next,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                              labelText: 'Электронная почта',
                              prefixIcon: Icon(Icons.alternate_email)),
                          validator: (v) =>
                              RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                      .hasMatch(v?.trim() ?? '')
                                  ? null
                                  : 'Введите корректную почту'),
                      const SizedBox(height: 12),
                      TextFormField(
                          controller: password,
                          onFieldSubmitted: (_) {
                            if (!register) submit();
                          },
                          obscureText: hidden,
                          enableSuggestions: false,
                          autocorrect: false,
                          decoration: InputDecoration(
                              labelText: 'Пароль',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                  onPressed: () =>
                                      setState(() => hidden = !hidden),
                                  icon: Icon(hidden
                                      ? Icons.visibility
                                      : Icons.visibility_off))),
                          validator: (v) =>
                              (v ?? '').length < (register ? 8 : 1)
                                  ? (register
                                      ? 'Минимум 8 символов'
                                      : 'Введите пароль')
                                  : null),
                      if (register) ...[
                        const SizedBox(height: 12),
                        TextFormField(
                            onFieldSubmitted: (_) => submit(),
                            obscureText: true,
                            decoration: const InputDecoration(
                                labelText: 'Повторите пароль'),
                            validator: (v) => v == password.text
                                ? null
                                : 'Пароли не совпадают'),
                        const Padding(
                            padding: EdgeInsets.only(top: 12),
                            child: Text(
                                'На следующем шаге укажите имя и телефон для бронирования.')),
                      ],
                      if (error.isNotEmpty)
                        Text(error,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error)),
                      const SizedBox(height: 20),
                      FilledButton(
                          onPressed: busy ? null : submit,
                          style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 52)),
                          child: Text(busy
                              ? 'Подождите…'
                              : register
                                  ? 'Создать аккаунт'
                                  : 'Войти')),
                      TextButton(
                          onPressed: busy
                              ? null
                              : () {
                                  form.currentState!.reset();
                                  password.clear();
                                  setState(() {
                                    register = !register;
                                    error = '';
                                    hidden = true;
                                  });
                                },
                          child: Text(register
                              ? 'Уже есть аккаунт? Войти'
                              : 'Создать аккаунт')),
                      if (FirebaseAuth.instance.app.options.projectId ==
                          'demo-slotly')
                        const Text('Демо-режим · используйте тестовые данные',
                            style: TextStyle(color: muted, fontSize: 12),
                            textAlign: TextAlign.center),
                    ]))),
      );
}

class Profile extends StatefulWidget {
  final User user;
  final Map<String, dynamic> data;
  final VoidCallback? close;
  const Profile(this.user, this.data, {super.key, this.close});
  @override
  State<Profile> createState() => _ProfileState();
}

class _ProfileState extends State<Profile> {
  final form = GlobalKey<FormState>();
  String name = '', phone = '', status = '';
  bool busy = false;
  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    form.currentState!.save();
    setState(() {
      busy = true;
      status = 'Сохранение…';
    });
    try {
      await account(widget.user.uid)
          .set({'name': name.trim(), 'phone': digits(phone)});
      if (mounted) {
        widget.close?.call();
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Профиль сохранён')));
      }
    } catch (_) {
      if (mounted)
        setState(() => status =
            'Ошибка сохранения. Проверьте подключение и правила Firestore.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Form(
      key: form,
      child: ListView(padding: const EdgeInsets.all(22), children: [
        Center(
            child: CircleAvatar(
                radius: 38,
                backgroundColor: pine,
                child: widget.data.isEmpty
                    ? const Icon(Icons.person_outline, color: lime, size: 40)
                    : Text(
                        widget.data['name']
                            .toString()
                            .characters
                            .first
                            .toUpperCase(),
                        style: const TextStyle(
                            color: lime,
                            fontSize: 33,
                            fontWeight: FontWeight.bold)))),
        const SizedBox(height: 16),
        Text(widget.data.isEmpty ? 'Заполните профиль' : 'Редактирование',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall),
        Text(widget.user.email ?? '', textAlign: TextAlign.center),
        const SizedBox(height: 24),
        const Text('Эти данные подставятся в форму бронирования.',
            textAlign: TextAlign.center, style: TextStyle(color: muted)),
        const SizedBox(height: 20),
        TextFormField(
            initialValue: widget.data['name'],
            maxLength: 80,
            decoration: const InputDecoration(labelText: 'Имя'),
            validator: (v) => nameOk(v ?? '') ? null : 'Введите имя',
            onSaved: (v) => name = v!),
        TextFormField(
            initialValue: widget.data['phone'],
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
                labelText: 'Телефон', hintText: '+7 700 000 00 00'),
            validator: (v) => phoneOk(v ?? '') ? null : 'Проверьте номер',
            onSaved: (v) => phone = v!),
        const SizedBox(height: 16),
        FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
            onPressed: busy ? null : save,
            child: const Text('Сохранить профиль')),
        Text(status, textAlign: TextAlign.center),
        if (widget.close != null)
          TextButton(
              onPressed: busy ? null : widget.close,
              child: const Text('Отмена'))
        else
          TextButton.icon(
              onPressed: busy ? null : () => FirebaseAuth.instance.signOut(),
              icon: const Icon(Icons.logout),
              label: const Text('Выйти из аккаунта')),
      ]));
}

class GatePanel extends StatelessWidget {
  const GatePanel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final hero = Container(
        height: wide ? null : 154,
        decoration: const BoxDecoration(
            color: pine,
            image: DecorationImage(
                image: AssetImage('assets/studio.jpg'),
                fit: BoxFit.cover,
                alignment: Alignment(.58, 0))),
        child: Container(
            decoration: const BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                  Color(0x08112d25),
                  Color(0x20112d25),
                  Color(0xf5112d25)
                ])),
            padding: EdgeInsets.all(wide ? 36 : 18),
            alignment: Alignment.bottomLeft,
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('ФИТНЕС-КЛУБ  /  АЛМАТЫ',
                      style: TextStyle(
                          color: lime,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.7)),
                  const SizedBox(height: 10),
                  Text(wide ? 'Ваш зал.\nВаше время.' : 'Ваш зал. Ваше время.',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: wide ? 46 : 23,
                          fontWeight: FontWeight.w800,
                          height: 1.08,
                          letterSpacing: -.8))
                ])));
    final fields =
        Padding(padding: EdgeInsets.all(wide ? 42 : 20), child: child);
    return SafeArea(
        child: Center(
            child: SingleChildScrollView(
                padding: EdgeInsets.all(wide ? 32 : 12),
                child: Container(
                    constraints: BoxConstraints(maxWidth: wide ? 1010 : 480),
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: const [
                          BoxShadow(
                              color: Color(0x1017352b),
                              blurRadius: 36,
                              offset: Offset(0, 14))
                        ]),
                    child: wide
                        ? IntrinsicHeight(
                            child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                Expanded(child: hero),
                                Expanded(
                                    child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                            minHeight: 540),
                                        child: Center(child: fields)))
                              ]))
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [hero, fields])))));
  }
}
