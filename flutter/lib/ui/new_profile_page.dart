import 'package:flutter/material.dart';

import '../state/mending_scope.dart';
import 'theme.dart';

class NewProfilePage extends StatefulWidget {
  const NewProfilePage({super.key});

  @override
  State<NewProfilePage> createState() => _NewProfilePageState();
}

class _NewProfilePageState extends State<NewProfilePage> {
  final _name = TextEditingController();
  var _hip = false;
  var _abs = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final model = MendingScope.of(context);
    await model.addProfile(
      name: _name.text,
      hipCircuit: _hip,
      absOfSteel: _abs,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    final name = _name.text.trim();
    return Scaffold(
      appBar: AppBar(title: const Text('New profile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          TextField(
            key: const Key('profile-name'),
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            style: TextStyle(color: ink),
            decoration: const InputDecoration(labelText: 'Name'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          CheckboxListTile(
            key: const Key('starter-hip'),
            contentPadding: EdgeInsets.zero,
            title: Text('Hip circuit', style: TextStyle(color: ink)),
            value: _hip,
            onChanged: (value) => setState(() => _hip = value ?? false),
          ),
          CheckboxListTile(
            key: const Key('starter-abs'),
            contentPadding: EdgeInsets.zero,
            title: Text('Abs of steel', style: TextStyle(color: ink)),
            value: _abs,
            onChanged: (value) => setState(() => _abs = value ?? false),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('save-profile'),
            onPressed: name.isEmpty ? null : _save,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
