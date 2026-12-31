import 'dart:async';

import 'package:flutter/material.dart';

import '../home/home_style.dart';
import '../home/widgets/photo.dart';
import 'live_orders.dart';
import 'preview_orders.dart';
import 'student_api.dart';
import 'tray.dart' show money;

Color orderColor(OrderStatus status) => switch (status) {
  OrderStatus.rejected => Colors.redAccent,
  OrderStatus.cancelled => HomeStyle.muted,
  OrderStatus.confirmed => HomeStyle.green,
  OrderStatus.pending => HomeStyle.orange,
};

class OrderPageShell extends StatelessWidget {
  const OrderPageShell({
    super.key,
    required this.title,
    required this.child,
    this.onNavigate,
  });
  final String title;
  final Widget child;
  final ValueChanged<int>? onNavigate;
  @override
  Widget build(BuildContext context) => Theme(
    data: HomeStyle.theme,
    child: Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Column(
          children: [
            const Text(
              'MealMate',
              style: TextStyle(color: HomeStyle.orange, fontSize: 11),
            ),
            Text(title, style: const TextStyle(fontSize: 16)),
          ],
        ),
        actions: const [
          Center(
            child: Text(
              'SUSL',
              style: TextStyle(color: HomeStyle.orange, fontSize: 10),
            ),
          ),
          SizedBox(width: 20),
        ],
      ),
      body: child,
      bottomNavigationBar: onNavigate == null
          ? null
          : BottomNavigationBar(
              currentIndex: 2,
              onTap: onNavigate,
              type: BottomNavigationBarType.fixed,
              selectedItemColor: HomeStyle.orange,
              unselectedItemColor: HomeStyle.muted,
              backgroundColor: HomeStyle.surface,
              selectedFontSize: 10,
              unselectedFontSize: 10,
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.storefront_outlined),
                  label: 'Home',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.restaurant_menu),
                  label: 'Explore',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.receipt_long_outlined),
                  label: 'Orders',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.person_outline),
                  label: 'Profile',
                ),
              ],
            ),
    ),
  );
}

Widget orderPanel(Widget child) => Container(
  margin: const EdgeInsets.only(bottom: 18),
  padding: const EdgeInsets.all(18),
  decoration: BoxDecoration(
    color: HomeStyle.surface,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: HomeStyle.border),
  ),
  child: child,
);

class OrderSummary extends StatelessWidget {
  const OrderSummary({super.key, required this.order, this.images = true});
  final PreviewOrder order;
  final bool images;
  Widget amount(String name, num amount) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            name,
            style: const TextStyle(color: HomeStyle.muted, fontSize: 12),
          ),
        ),
        Text('LKR ${money(amount)}', style: const TextStyle(fontSize: 12)),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => orderPanel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'ORDER SUMMARY',
          style: TextStyle(color: HomeStyle.muted, fontSize: 11),
        ),
        const SizedBox(height: 16),
        for (final line in order.lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (images && line.image != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Photo(line.image!, width: 48, height: 48),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${line.quantity} × ${line.name}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (line.description.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          line.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: HomeStyle.muted,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'LKR ${money(line.total)}',
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
        const Divider(color: HomeStyle.border),
        amount('Subtotal', order.subtotal),
        if (order.packaging > 0) amount('Campus Packaging', order.packaging),
        const Divider(height: 28, color: HomeStyle.border),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Order total',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
            Text(
              'LKR ${money(order.total)}',
              style: const TextStyle(
                color: HomeStyle.orange,
                fontWeight: FontWeight.w700,
                fontSize: 21,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class OrderSuccessScreen extends StatelessWidget {
  const OrderSuccessScreen({super.key, required this.order, this.onNavigate});
  final PreviewOrder order;
  final ValueChanged<int>? onNavigate;
  @override
  Widget build(BuildContext context) => OrderPageShell(
    title: 'Order placed',
    onNavigate: onNavigate,
    child: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 12),
        const CircleAvatar(
          radius: 36,
          backgroundColor: Color(0xFF10251A),
          child: Icon(Icons.check, color: HomeStyle.green, size: 32),
        ),
        const SizedBox(height: 20),
        const Text(
          'Order Placed\nSuccessfully!',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 25, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        Text(
          order.isLive
              ? 'Your order was sent to ${order.shop}.\nYou will be notified when the shop responds.'
              : 'Preview only — no order was sent to a shop.\nFollow its sample progress below.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: HomeStyle.muted,
            fontSize: 12,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          '#${order.id}',
          textAlign: TextAlign.center,
          style: const TextStyle(color: HomeStyle.orange, fontSize: 12),
        ),
        const SizedBox(height: 6),
        Text(
          order.shop,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        const SizedBox(height: 6),
        Text(
          order.dateLabel,
          textAlign: TextAlign.center,
          style: const TextStyle(color: HomeStyle.muted, fontSize: 10),
        ),
        const SizedBox(height: 20),
        OrderSummary(order: order, images: false),
        Text(
          order.isLive
              ? 'Cash on Delivery · Pay when you receive your food'
              : 'Cash on Delivery · Preview, no payment taken',
          textAlign: TextAlign.center,
          style: const TextStyle(color: HomeStyle.muted, fontSize: 11),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => Navigator.pushReplacement(
            context,
            MaterialPageRoute<void>(
              builder: (_) =>
                  OrderDetailsScreen(order: order, onNavigate: onNavigate),
            ),
          ),
          child: const Text('Track My Order'),
        ),
        TextButton(
          onPressed: () {
            if (onNavigate != null) {
              onNavigate!(0);
            } else {
              Navigator.pop(context);
            }
          },
          child: const Text('Back to Home'),
        ),
      ],
    ),
  );
}

class OrderDetailsScreen extends StatefulWidget {
  const OrderDetailsScreen({super.key, required this.order, this.onNavigate});
  final PreviewOrder order;
  final ValueChanged<int>? onNavigate;
  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  PreviewOrder get order => widget.order.isLive
      ? LiveOrders.instance.latest(widget.order)
      : widget.order;
  ValueChanged<int>? get onNavigate => widget.onNavigate;
  bool _cancelling = false;
  bool _rating = false;
  Timer? _poll;

  /// Keeps a live order up to date while this page is open and the shop has
  /// not answered yet.
  @override
  void initState() {
    super.initState();
    if (!widget.order.isLive) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
    _poll = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _refresh() {
    if (mounted && order.status == OrderStatus.pending && !_cancelling) {
      LiveOrders.instance.load();
    }
  }

  void _go(BuildContext context, int index) {
    if (onNavigate != null) {
      onNavigate!(index);
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _rate(int stars) async {
    setState(() => _rating = true);
    String message;
    try {
      await LiveOrders.instance.rate(order, stars);
      message = 'Thanks for your rating.';
    } on StudentApiException catch (e) {
      message = e.message;
    }
    if (!mounted) return;
    setState(() => _rating = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _ratingPanel() => orderPanel(
    Column(
      children: [
        Text(
          order.rating == null ? 'How was your order?' : 'Your rating',
          style: const TextStyle(fontSize: 13),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                tooltip: i == 1 ? '1 star' : '$i stars',
                onPressed: _rating ? null : () => _rate(i),
                icon: Icon(
                  i <= (order.rating ?? 0) ? Icons.star : Icons.star_border,
                  color: HomeStyle.orange,
                ),
              ),
          ],
        ),
      ],
    ),
  );

  Future<void> _cancel() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(order.isLive ? 'Cancel order?' : 'Cancel preview order?'),
        content: Text(
          order.isLive
              ? 'The shop will no longer receive this order.'
              : 'This only updates the local preview.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep order'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel order'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    if (!order.isLive) {
      PreviewOrders.instance.cancel(order);
      return;
    }
    setState(() => _cancelling = true);
    try {
      await LiveOrders.instance.cancel(order);
    } on StudentApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: order.isLive ? LiveOrders.instance : PreviewOrders.instance,
    builder: (context, _) => OrderPageShell(
      title: 'Order details',
      onNavigate: onNavigate,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '#${order.id}',
                  style: const TextStyle(color: HomeStyle.muted, fontSize: 11),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: orderColor(order.status).withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '• ${order.label}',
                  style: TextStyle(
                    color: orderColor(order.status),
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            order.shop,
            style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            order.dateLabel,
            style: const TextStyle(color: HomeStyle.muted, fontSize: 11),
          ),
          const SizedBox(height: 8),
          if (!order.isLive)
            const Text(
              'Preview · Sample order only',
              style: TextStyle(color: HomeStyle.muted, fontSize: 10),
            )
          else if (order.pickupTime != null && !order.closed)
            Text(
              'Ready around ${TimeOfDay.fromDateTime(order.pickupTime!).format(context)}',
              style: const TextStyle(color: HomeStyle.orange, fontSize: 12),
            ),
          const SizedBox(height: 20),
          if (order.closed)
            orderPanel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        order.status == OrderStatus.rejected
                            ? Icons.cancel_outlined
                            : Icons.block,
                        color: orderColor(order.status),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Order ${order.status.name}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Order closed',
                              style: TextStyle(
                                fontSize: 11,
                                color: orderColor(order.status),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    order.status == OrderStatus.rejected
                        ? 'The shop did not accept this order. It will not be prepared. You can place a new order from another shop.'
                        : 'This order is no longer active and will not be prepared. No collection is needed.',
                    style: const TextStyle(
                      color: HomeStyle.muted,
                      fontSize: 12,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            )
          else
            orderPanel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ORDER STATUS',
                    style: TextStyle(color: HomeStyle.muted, fontSize: 11),
                  ),
                  const SizedBox(height: 18),
                  for (var i = 0; i < 2; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            i < order.status.index
                                ? Icons.check_circle
                                : i == order.status.index
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: i < order.status.index
                                ? HomeStyle.green
                                : i == order.status.index
                                ? HomeStyle.orange
                                : HomeStyle.muted,
                            size: 22,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ['Pending', 'Confirmed'][i],
                                  style: TextStyle(
                                    color: i == order.status.index
                                        ? HomeStyle.orange
                                        : Colors.white,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  [
                                    'Order sent to the shop',
                                    'The shop accepted your order',
                                  ][i],
                                  style: const TextStyle(
                                    color: HomeStyle.muted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (i == order.status.index)
                            const Text(
                              'Current',
                              style: TextStyle(
                                color: HomeStyle.orange,
                                fontSize: 10,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          if (order.canRate) _ratingPanel(),
          OrderSummary(order: order),
          orderPanel(
            Row(
              children: [
                const Icon(
                  Icons.payments_outlined,
                  size: 20,
                  color: HomeStyle.muted,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Cash on Delivery',
                        style: TextStyle(fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        order.closed
                            ? 'No payment is due for this order.'
                            : 'Pay at the shop when collecting your food.',
                        style: const TextStyle(
                          fontSize: 11,
                          color: HomeStyle.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (order.closed)
            FilledButton(
              onPressed: () => _go(context, 1),
              child: Text(
                order.status == OrderStatus.rejected
                    ? 'Explore Shops'
                    : 'Browse Menu',
              ),
            ),
          if (!order.isLive && order.status == OrderStatus.pending)
            OutlinedButton(
              onPressed: () => PreviewOrders.instance.accept(order),
              child: const Text('Preview next status'),
            ),
          if (order.status == OrderStatus.pending)
            TextButton(
              onPressed: _cancelling ? null : _cancel,
              child: Text(
                order.isLive ? 'Cancel order' : 'Cancel preview order',
              ),
            ),
          TextButton(
            onPressed: () => _go(context, 2),
            child: const Text('Back to Orders'),
          ),
        ],
      ),
    ),
  );
}
