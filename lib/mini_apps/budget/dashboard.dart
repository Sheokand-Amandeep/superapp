import 'package:material_ui/material_ui.dart';
import 'services/upi_payment_service.dart';

class Dashboard extends StatefulWidget {
  final VoidCallback? onGoHome;

  const Dashboard({super.key, this.onGoHome});

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _upiIdCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();

  String? _generatedUri;
  bool _isLaunching = false;

  @override
  void dispose() {
    _upiIdCtrl.dispose();
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _generateUriPreview() {
    if (_upiIdCtrl.text.trim().isNotEmpty && _amountCtrl.text.trim().isNotEmpty) {
      final amt = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
      if (amt > 0) {
        setState(() {
          _generatedUri = UpiPaymentService.buildUpiUri(
            upiId: _upiIdCtrl.text.trim(),
            payeeName: _nameCtrl.text.trim(),
            amount: amt,
            note: _noteCtrl.text.trim(),
          );
        });
        return;
      }
    }
    setState(() => _generatedUri = null);
  }

  Future<void> _handlePayment() async {
    if (!_formKey.currentState!.validate()) return;

    final upiId = _upiIdCtrl.text.trim();
    final payeeName = _nameCtrl.text.trim();
    final amount = double.parse(_amountCtrl.text.trim());
    final note = _noteCtrl.text.trim();

    final upiUri = UpiPaymentService.buildUpiUri(
      upiId: upiId,
      payeeName: payeeName,
      amount: amount,
      note: note.isNotEmpty ? note : null,
    );

    setState(() {
      _generatedUri = upiUri;
      _isLaunching = true;
    });

    try {
      await UpiPaymentService.launchCredPay(upiUri);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Payment Error: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLaunching = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: widget.onGoHome != null
            ? IconButton(
                icon: const Icon(Icons.home),
                tooltip: 'Main Hub',
                onPressed: widget.onGoHome,
              )
            : null,
        title: const Text('Budget • CRED Pay'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          onChanged: _generateUriPreview,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      theme.colorScheme.primaryContainer,
                      theme.colorScheme.surfaceContainerHighest,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.credit_card,
                      size: 38,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'CRED Direct Pay',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Direct and reliable UPI payment via CRED app',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.grey.shade400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // UPI ID (VPA) Field
              TextFormField(
                controller: _upiIdCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Receiver UPI ID (VPA) *',
                  hintText: 'e.g. merchant@okhdfcbank or 9876543210@paytm',
                  prefixIcon: Icon(Icons.alternate_email),
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final val = v?.trim() ?? '';
                  if (val.isEmpty) return 'Enter receiver UPI ID';
                  if (!val.contains('@')) return 'Invalid UPI format (must contain @)';
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Payee Name Field
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Payee / Merchant Name (Optional)',
                  hintText: 'e.g. Amit Kumar / Store',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),

              // Amount Field
              TextFormField(
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Amount (INR) *',
                  hintText: 'e.g. 1.00',
                  prefixIcon: Icon(Icons.currency_rupee),
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final val = double.tryParse(v?.trim() ?? '');
                  if (val == null || val <= 0) {
                    return 'Enter a valid amount (> 0)';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Transaction Note / Remarks Field
              TextFormField(
                controller: _noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Payment Note / Remarks (Optional)',
                  hintText: 'e.g. Testing, Dinner, Rent',
                  prefixIcon: Icon(Icons.note_alt_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),

              // Generated URI Preview
              if (_generatedUri != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Standard NPCI UPI URI Preview:',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _generatedUri!,
                        style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],

              // Pay Now Action Button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _isLaunching ? null : _handlePayment,
                  icon: _isLaunching
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.payment),
                  label: Text(
                    _isLaunching ? 'Opening CRED…' : 'Pay with CRED',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white24),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
