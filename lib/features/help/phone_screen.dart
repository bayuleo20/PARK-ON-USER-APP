import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';

/// Ubah nomor HP yang dicatat di akun.
class PhoneScreen extends StatefulWidget {
  const PhoneScreen({super.key});

  @override
  State<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends State<PhoneScreen> {
  final _phone = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final phone = toE164(_phone.text);
    if (phone == null) return setState(() => _error = 'Nomor HP tidak valid. Contoh: 0812 3456 7890.');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Services.of(context).account.setPhone(phone);
      if (!mounted) return;
      showMessage(context, 'Nomor HP disimpan.');
      Navigator.pop(context);
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ubah nomor HP')),
        body: PageBody(
          children: [
            TextField(
              controller: _phone,
              autofocus: true,
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumber],
              style: const TextStyle(fontSize: 20),
              decoration: const InputDecoration(labelText: 'Nomor HP', hintText: '0812 3456 7890'),
              onSubmitted: (_) => _save(),
            ),
            if (_error != null) StatusBanner(tone: Tone.error, title: _error!),
            BusyButton(label: 'Simpan', busy: _busy, onPressed: _save),
          ],
        ),
      );
}
