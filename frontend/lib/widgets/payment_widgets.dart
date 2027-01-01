import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/marketplace_models.dart';
import '../services/api_service.dart';
import '../state/marketplace_controller.dart';

/// Parses free-form INR strings such as `"Rs. 499"`, `"₹1,200"`, or `"499.50"`.
double parseInrAmount(String raw) {
  final cleaned = raw.replaceAll(',', '').trim();
  if (cleaned.isEmpty) return 0.0;
  final match = RegExp(r'\d+(?:\.\d+)?').firstMatch(cleaned);
  if (match == null) return 0.0;
  return double.tryParse(match.group(0)!) ?? 0.0;
}

/// Formats a numeric amount cleanly in INR (e.g. `₹499`, `₹475.50`).
String formatInr(double value) {
  if (value == value.roundToDouble()) {
    return '₹${value.round()}';
  }
  return '₹${value.toStringAsFixed(2)}';
}

String _paymentMethodLabel(String? method, {required bool isAmbulance}) {
  switch ((method ?? '').toLowerCase()) {
    case 'upi':
      return 'UPI';
    case 'card':
      return 'Card';
    case 'cod':
      return isAmbulance ? 'Pay After Arrival' : 'Pay on Delivery';
    default:
      return '';
  }
}

/// Reusable payment chip shown on Patient `My Orders` and Provider `Orders`.
class PaymentStatusBadge extends StatelessWidget {
  const PaymentStatusBadge({super.key, required this.order});

  final OrderItem order;

  @override
  Widget build(BuildContext context) {
    final status = order.paymentStatus.toLowerCase();
    final isAmbulance = order.type.toLowerCase() == 'ambulance';
    final methodLabel = _paymentMethodLabel(
      order.paymentMethod,
      isAmbulance: isAmbulance,
    );

    late final Color bg;
    late final Color border;
    late final Color fg;
    late final IconData icon;
    late final String label;
    String? refId;

    switch (status) {
      case 'paid':
        bg = const Color(0xFFECFDF5);
        border = const Color(0xFFA7F3D0);
        fg = const Color(0xFF047857);
        icon = Icons.check_circle_rounded;
        label = methodLabel.isNotEmpty ? 'Paid ($methodLabel)' : 'Paid';
        refId = order.transactionId;
      case 'cod_pending':
        bg = const Color(0xFFFFFBEB);
        border = const Color(0xFFFDE68A);
        fg = const Color(0xFFB45309);
        icon = Icons.payments_outlined;
        label = isAmbulance ? 'Pay After Arrival' : 'Pay on Delivery';
        refId = order.transactionId;
      case 'refunded':
        bg = const Color(0xFFF5F3FF);
        border = const Color(0xFFDDD6FE);
        fg = const Color(0xFF6D28D9);
        icon = Icons.replay_rounded;
        label = 'Refunded';
        refId = order.refundId;
      case 'failed':
        bg = const Color(0xFFFEF2F2);
        border = const Color(0xFFFECACA);
        fg = const Color(0xFFB91C1C);
        icon = Icons.error_outline_rounded;
        label = 'Payment Failed';
      case 'pending_verification':
        bg = const Color(0xFFFFFBEB);
        border = const Color(0xFFFDE68A);
        fg = const Color(0xFFB45309);
        icon = Icons.hourglass_top_rounded;
        label = 'Pending Verification';
      case 'cancelled':
        bg = const Color(0xFFF1F5F9);
        border = const Color(0xFFCBD5E1);
        fg = const Color(0xFF475569);
        icon = Icons.cancel_outlined;
        label = 'Payment Cancelled';
      default:
        bg = const Color(0xFFF8FAFC);
        border = const Color(0xFFE2E8F0);
        fg = const Color(0xFF64748B);
        icon = Icons.schedule_rounded;
        label = 'Unpaid';
    }

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: fg),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        if (refId != null && refId.isNotEmpty)
          Text(
            refId,
            style: TextStyle(
              color: fg.withValues(alpha: 0.85),
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }
}

/// Convenience helper to open [SandboxCheckoutSheet] as a bottom sheet.
Future<OrderItem?> showSandboxCheckoutSheet(
  BuildContext context, {
  required OrderItem order,
  bool isPostOrder = false,
}) {
  return showModalBottomSheet<OrderItem>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => SandboxCheckoutSheet(
      order: order,
      isPostOrder: isPostOrder,
    ),
  );
}

/// MediTree Pay Sandbox checkout modal bottom sheet (Web + Android).
class SandboxCheckoutSheet extends StatefulWidget {
  const SandboxCheckoutSheet({
    super.key,
    required this.order,
    this.isPostOrder = false,
  });

  final OrderItem order;
  final bool isPostOrder;

  @override
  State<SandboxCheckoutSheet> createState() => _SandboxCheckoutSheetState();
}

class _SandboxCheckoutSheetState extends State<SandboxCheckoutSheet> {
  final TextEditingController _upiController = TextEditingController();
  late String _selectedMethod;
  bool _processing = false;
  String _processingLabel = 'Initiating payment...';
  String? _error;
  OrderItem? _receiptOrder;

  bool get _isAmbulance => widget.order.type.toLowerCase() == 'ambulance';

  double get _amountInr => parseInrAmount(widget.order.amount);

  double get _platformFee {
    if (widget.order.platformFee != null) return widget.order.platformFee!;
    if (_isAmbulance || _amountInr <= 0) return 0.0;
    return double.parse((_amountInr * 0.05).toStringAsFixed(2));
  }

  double get _providerPayout {
    if (widget.order.providerPayout != null) {
      return widget.order.providerPayout!;
    }
    return double.parse((_amountInr - _platformFee).toStringAsFixed(2));
  }

  @override
  void initState() {
    super.initState();
    _selectedMethod = _isAmbulance ? 'cod' : 'upi';
  }

  @override
  void dispose() {
    _upiController.dispose();
    super.dispose();
  }

  String? _payerRefForMethod() {
    switch (_selectedMethod) {
      case 'upi':
        final vpa = _upiController.text.trim();
        return vpa.isEmpty ? 'demo@oksbi' : vpa;
      case 'card':
        return '4242';
      default:
        return null;
    }
  }

  Future<void> _submitPayment({bool simulateFailure = false}) async {
    if (_processing) return;
    setState(() {
      _processing = true;
      _processingLabel = 'Initiating payment...';
      _error = null;
    });

    final controller = MarketplaceScope.of(context);
    try {
      final initRes = await controller.initiateOrderPayment(
        widget.order.id,
        method: _selectedMethod,
      );
      if (!mounted) return;
      setState(() => _processingLabel = 'Verifying payment...');

      // Brief pause so the verification transition is clearly visible.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;

      final verified = await controller.verifyOrderPayment(
        widget.order.id,
        paymentOrderId: initRes.paymentOrderId,
        signature: initRes.signature,
        method: _selectedMethod,
        payerRef: _payerRefForMethod(),
        simulateFailure: simulateFailure,
      );

      try {
        await controller.loadMyOrders();
      } catch (_) {
        // Order list is already optimistically updated by controller.
      }

      if (!mounted) return;
      setState(() => _receiptOrder = verified);
    } on ApiException catch (e) {
      if (simulateFailure) {
        try {
          await controller.loadMyOrders();
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  String _formatTimestamp(String? raw) {
    final dt = raw != null ? DateTime.tryParse(raw)?.toLocal() : null;
    final target = dt ?? DateTime.now();
    final hh = target.hour.toString().padLeft(2, '0');
    final mm = target.minute.toString().padLeft(2, '0');
    return '${target.day}/${target.month}/${target.year} • $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: _receiptOrder != null
            ? _buildReceipt(_receiptOrder!)
            : _buildCheckoutForm(),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFE2ECE8),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.aquaLight,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFB3E6D6)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.verified_user_rounded,
                    size: 14,
                    color: AppColors.deepTeal,
                  ),
                  SizedBox(width: 5),
                  Text(
                    'MediTree Pay • Sandbox Mode',
                    style: TextStyle(
                      color: AppColors.deepEmerald,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            IconButton(
              onPressed: _processing
                  ? null
                  : () => Navigator.of(context).pop(_receiptOrder),
              icon: const Icon(Icons.close_rounded, color: AppColors.muted),
              tooltip: 'Close',
            ),
          ],
        ),
        const SizedBox(height: 2),
        const Text(
          'No real money is debited in sandbox mode.',
          style: TextStyle(
            color: AppColors.muted,
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildCheckoutForm() {
    final title = widget.order.serviceTitle.isNotEmpty
        ? widget.order.serviceTitle
        : widget.order.type;
    final codLabel = _isAmbulance
        ? 'Pay After Arrival'
        : 'Cash / Pay on Delivery';
    final payButtonLabel = _selectedMethod == 'cod'
        ? (_isAmbulance ? 'Confirm Pay After Arrival' : 'Confirm Pay on Delivery')
        : 'Pay ${formatInr(_amountInr)}';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(),
        const SizedBox(height: 14),
        if (_isAmbulance) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.health_and_safety_rounded,
                  size: 18,
                  color: Color(0xFF047857),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '0% Platform Fee • Emergency Priority',
                        style: TextStyle(
                          color: Color(0xFF047857),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        widget.isPostOrder
                            ? 'Your ambulance is already dispatched. Pay after arrival or pay online optionally.'
                            : 'Emergency dispatch is never blocked behind payment.',
                        style: const TextStyle(
                          color: Color(0xFF065F46),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.aquaMist,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2ECE8)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    formatInr(_amountInr),
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'In production, online funds route via RBI-regulated PA escrow -> Provider payout ${formatInr(_providerPayout)}, Platform fee ${formatInr(_platformFee)}',
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 11,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Select payment method',
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        _MethodOptionTile(
          key: const Key('checkout-method-upi'),
          selected: _selectedMethod == 'upi',
          icon: Icons.account_balance_wallet_rounded,
          title: 'UPI',
          subtitle: 'Instant sandbox UPI verification',
          onTap: _processing ? null : () => setState(() => _selectedMethod = 'upi'),
        ),
        if (_selectedMethod == 'upi') ...[
          const SizedBox(height: 8),
          TextField(
            key: const Key('checkout-upi-input'),
            controller: _upiController,
            enabled: !_processing,
            decoration: InputDecoration(
              labelText: 'UPI ID',
              hintText: 'demo@oksbi',
              prefixIcon: const Icon(Icons.alternate_email_rounded, size: 18),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE2ECE8)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE2ECE8)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: AppColors.deepTeal,
                  width: 1.5,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        _MethodOptionTile(
          key: const Key('checkout-method-card'),
          selected: _selectedMethod == 'card',
          icon: Icons.credit_card_rounded,
          title: 'Card',
          subtitle: 'Sandbox test card (only last 4 digits sent)',
          onTap: _processing ? null : () => setState(() => _selectedMethod = 'card'),
        ),
        if (_selectedMethod == 'card') ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2ECE8)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '4242 •••• •••• 4242',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      'Expiry: 12/28',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(width: 20),
                    Text(
                      'CVV: 424',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Spacer(),
                    Text(
                      'Display only',
                      style: TextStyle(
                        color: AppColors.subtle,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        _MethodOptionTile(
          key: const Key('checkout-method-cod'),
          selected: _selectedMethod == 'cod',
          icon: Icons.payments_outlined,
          title: codLabel,
          subtitle: _isAmbulance
              ? 'Default for emergency rides • No advance charge'
              : 'Pay directly when service/order arrives',
          onTap: _processing ? null : () => setState(() => _selectedMethod = 'cod'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 18,
                  color: Color(0xFFB91C1C),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: Color(0xFF991B1B),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        SizedBox(
          height: 50,
          child: FilledButton(
            key: const Key('checkout-pay-button'),
            onPressed: _processing ? null : () => _submitPayment(),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.deepTeal,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: _processing
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _processingLabel,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  )
                : Text(
                    payButtonLabel,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
        ),
        if (_isAmbulance && _selectedMethod == 'cod') ...[
          const SizedBox(height: 6),
          TextButton(
            key: const Key('checkout-switch-online-button'),
            onPressed: _processing
                ? null
                : () => setState(() => _selectedMethod = 'upi'),
            style: TextButton.styleFrom(foregroundColor: AppColors.deepTeal),
            child: const Text('Pay Online Now (Optional)'),
          ),
        ],
        Center(
          child: TextButton(
            key: const Key('checkout-simulate-failure'),
            onPressed: _processing
                ? null
                : () => _submitPayment(simulateFailure: true),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.muted,
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
              ),
            ),
            child: const Text('Simulate Failure'),
          ),
        ),
      ],
    );
  }

  Widget _buildReceipt(OrderItem order) {
    final isCod = order.paymentStatus == 'cod_pending';
    final methodLabel = _paymentMethodLabel(
      order.paymentMethod,
      isAmbulance: _isAmbulance,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(),
        const SizedBox(height: 18),
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: Color(0xFFECFDF5),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              size: 40,
              color: AppColors.emerald,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          isCod ? 'Payment Preference Confirmed' : 'Payment Successful',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          isCod
              ? (_isAmbulance
                  ? 'Pay after the ambulance arrives. No advance charged.'
                  : 'Please pay when your order/service arrives.')
              : 'Your sandbox receipt is saved in My Orders.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 12.5,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.aquaMist,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2ECE8)),
          ),
          child: Column(
            children: [
              _ReceiptRow(
                label: 'Transaction ID',
                value: order.transactionId ?? '—',
              ),
              const Divider(height: 16),
              _ReceiptRow(
                label: 'Method',
                value: methodLabel.isEmpty ? 'Sandbox' : methodLabel,
              ),
              const Divider(height: 16),
              _ReceiptRow(
                label: 'Amount',
                value: formatInr(parseInrAmount(order.amount)),
              ),
              const Divider(height: 16),
              _ReceiptRow(
                label: 'Timestamp',
                value: _formatTimestamp(order.paidAt),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 48,
          child: FilledButton(
            key: const Key('checkout-done-button'),
            onPressed: () => Navigator.of(context).pop(order),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.deepTeal,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: const Text(
              'Done',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}

class _MethodOptionTile extends StatelessWidget {
  const _MethodOptionTile({
    super.key,
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.aquaMist : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.deepTeal : const Color(0xFFE2ECE8),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? AppColors.deepTeal : AppColors.muted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 13.5,
                        fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                size: 20,
                color: selected ? AppColors.deepTeal : AppColors.subtle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
