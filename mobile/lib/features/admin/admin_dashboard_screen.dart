import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_service.dart';
import '../auth/login_screen.dart';
import '../home/home_style.dart';
import '../ordering/tray.dart' show money;
import 'admin_service.dart';

/// Lets an administrator see every user, shop and order, approve shops, and
/// deactivate or reactivate accounts. With [isPreview] it shows sample data and sends
/// nothing to the server.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, this.isPreview = false, this.client});
  final bool isPreview;

  /// HTTP client for tests; null uses a new client per request.
  final http.Client? client;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  List<AdminUser> _users = [];
  List<AdminShop> _shops = [];
  List<AdminOrder> _orders = [];
  bool _loading = false;
  String? _error;
  String? _role;
  String? _status;
  String? _approval;
  final _saving = <String>{};

  @override
  void initState() {
    super.initState();
    if (widget.isPreview) {
      _users = _sampleUsers();
      _shops = _sampleShops();
      _orders = _sampleOrders();
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final client = widget.client;
      final results = await Future.wait([
        AdminService.users(client: client),
        AdminService.shops(client: client),
        AdminService.orders(client: client),
      ]);
      if (!mounted) return;
      setState(() {
        _users = results[0] as List<AdminUser>;
        _shops = results[1] as List<AdminShop>;
        _orders = results[2] as List<AdminOrder>;
      });
    } on AdminException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setActive(AdminUser user, bool active) async {
    if (!active) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Deactivate ${user.name}?'),
          content: const Text(
            'They will not be able to sign in until you reactivate the account.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep active'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Deactivate'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    if (widget.isPreview) {
      setState(() => user.isActive = active);
      return;
    }
    setState(() => _saving.add(user.id));
    try {
      await AdminService.setActive(user.id, active, client: widget.client);
      if (mounted) setState(() => user.isActive = active);
    } on AdminException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _saving.remove(user.id));
    }
  }

  Future<void> _setApproval(AdminShop shop, String status) async {
    if (status == 'rejected') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Reject ${shop.name}?'),
          content: const Text(
            'Students will not see this shop or be able to order from it. You can approve it later.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Reject shop'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    if (widget.isPreview) {
      setState(() => shop.approval = status);
      return;
    }
    setState(() => _saving.add(shop.id));
    try {
      await AdminService.setApproval(shop.id, status, client: widget.client);
      if (mounted) setState(() => shop.approval = status);
    } on AdminException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _saving.remove(shop.id));
    }
  }

  void _signOut() {
    if (widget.isPreview) {
      Navigator.pop(context);
      return;
    }
    AuthService.signOut();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  /// Shops waiting for a decision.
  int get _waiting => _shops.where((s) => s.approval == 'pending').length;

  @override
  Widget build(BuildContext context) => Theme(
    data: HomeStyle.theme,
    child: DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'MealMate',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              Text(
                'Admin',
                style: TextStyle(fontSize: 11, color: HomeStyle.muted),
              ),
            ],
          ),
          actions: [
            if (!widget.isPreview)
              IconButton(
                tooltip: 'Refresh',
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh, size: 20),
              ),
            IconButton(
              tooltip: widget.isPreview ? 'Exit preview' : 'Sign out',
              onPressed: _signOut,
              icon: const Icon(Icons.logout, size: 20),
            ),
          ],
          bottom: TabBar(
            indicatorColor: HomeStyle.orange,
            labelColor: Colors.white,
            unselectedLabelColor: HomeStyle.muted,
            tabs: [
              const Tab(text: 'Users'),
              Tab(text: _waiting == 0 ? 'Shops' : 'Shops ($_waiting)'),
              const Tab(text: 'Orders'),
            ],
          ),
        ),
        body: Column(
          children: [
            if (widget.isPreview)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Preview · Sample data',
                  style: TextStyle(fontSize: 11, color: HomeStyle.muted),
                ),
              ),
            _summary(),
            Expanded(
              child: _error != null
                  ? _message(_error!, retry: true)
                  : _loading && _users.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      children: [_usersTab(), _shopsTab(), _ordersTab()],
                    ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _summary() {
    final pending = _orders.where((o) => o.status == 'pending').length;
    final stats = {
      'Users': _users.length,
      'Shops': _shops.length,
      'Orders': _orders.length,
      'Pending': pending,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          for (final entry in stats.entries)
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: _panel(),
                child: Column(
                  children: [
                    Text(
                      '${entry.value}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      child: Text(
                        entry.key,
                        style: const TextStyle(
                          fontSize: 11,
                          color: HomeStyle.muted,
                        ),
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

  Widget _usersTab() {
    final users = _users.where((u) => _role == null || u.role == _role);
    final selfId = AuthService.user?['id'];
    return _list(
      filters: _chips(
        {
          null: 'All',
          'student': 'Students',
          'shop_owner': 'Owners',
          'admin': 'Admins',
        },
        _role,
        (role) => setState(() => _role = role),
      ),
      empty: 'No users to show.',
      children: [
        for (final user in users)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            decoration: _panel(),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.email,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: HomeStyle.muted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        user.isActive
                            ? user.roleLabel
                            : '${user.roleLabel} · Deactivated',
                        style: TextStyle(
                          fontSize: 11,
                          color: user.isActive
                              ? HomeStyle.orange
                              : Colors.redAccent,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: user.isActive,
                  activeThumbColor: HomeStyle.green,
                  onChanged: user.id == selfId || _saving.contains(user.id)
                      ? null
                      : (active) => _setActive(user, active),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _shopsTab() => _list(
    filters: _chips(
      {
        null: 'All',
        'pending': 'Pending',
        'approved': 'Approved',
        'rejected': 'Rejected',
      },
      _approval,
      (approval) => setState(() => _approval = approval),
    ),
    empty: 'No shops to show.',
    children: [
      for (final shop in _shops.where(
        (s) => _approval == null || s.approval == _approval,
      ))
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: _panel(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      shop.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.circle,
                    size: 8,
                    color: shop.isOpen ? HomeStyle.green : HomeStyle.muted,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    shop.isOpen ? 'Open' : 'Closed',
                    style: const TextStyle(
                      fontSize: 11,
                      color: HomeStyle.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                [
                  shop.ownerName ?? 'No owner',
                  if (shop.location.isNotEmpty) shop.location,
                ].join(' · '),
                style: const TextStyle(fontSize: 11, color: HomeStyle.muted),
              ),
              const SizedBox(height: 8),
              Text(
                '${shop.orderCount} ${shop.orderCount == 1 ? 'order' : 'orders'}',
                style: const TextStyle(fontSize: 12, color: HomeStyle.orange),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      switch (shop.approval) {
                        'pending' => 'Waiting for approval',
                        'rejected' => 'Rejected',
                        _ => 'Approved',
                      },
                      style: TextStyle(
                        fontSize: 11,
                        color: switch (shop.approval) {
                          'pending' => HomeStyle.orange,
                          'rejected' => Colors.redAccent,
                          _ => HomeStyle.green,
                        },
                      ),
                    ),
                  ),
                  if (shop.approval != 'rejected')
                    TextButton(
                      onPressed: _saving.contains(shop.id)
                          ? null
                          : () => _setApproval(shop, 'rejected'),
                      child: const Text('Reject'),
                    ),
                  if (shop.approval != 'approved')
                    FilledButton(
                      onPressed: _saving.contains(shop.id)
                          ? null
                          : () => _setApproval(shop, 'approved'),
                      child: const Text('Approve'),
                    ),
                ],
              ),
            ],
          ),
        ),
    ],
  );

  Widget _ordersTab() {
    final orders = _orders.where((o) => _status == null || o.status == _status);
    return _list(
      filters: _chips(
        {
          null: 'All',
          'pending': 'Pending',
          'accepted': 'Accepted',
          'preparing': 'Preparing',
          'ready': 'Ready',
          'collected': 'Collected',
          'cancelled': 'Cancelled',
        },
        _status,
        (status) => setState(() => _status = status),
      ),
      empty: 'No orders to show.',
      children: [
        for (final order in orders)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: _panel(),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '#${order.shortId}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: HomeStyle.muted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        order.shopName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${order.studentName} · ${_date(order.createdAt)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: HomeStyle.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'LKR ${money(order.total)}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '• ${order.status[0].toUpperCase()}${order.status.substring(1)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: switch (order.status) {
                          'pending' => HomeStyle.orange,
                          'accepted' ||
                          'preparing' ||
                          'ready' => HomeStyle.green,
                          _ => HomeStyle.muted,
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// A scrollable tab with optional [filters] and a pull-to-refresh.
  Widget _list({
    Widget? filters,
    required String empty,
    required List<Widget> children,
  }) {
    final list = ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        ?filters,
        if (children.isEmpty) _message(empty) else ...children,
      ],
    );
    return widget.isPreview
        ? list
        : RefreshIndicator(onRefresh: _load, child: list);
  }

  Widget _chips(
    Map<String?, String> options,
    String? selected,
    ValueChanged<String?> onSelected,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option in options.entries)
          ChoiceChip(
            label: Text(option.value, style: const TextStyle(fontSize: 12)),
            selected: selected == option.key,
            onSelected: (_) => onSelected(option.key),
          ),
      ],
    ),
  );

  Widget _message(String text, {bool retry = false}) => Padding(
    padding: const EdgeInsets.all(32),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: HomeStyle.muted),
        ),
        if (retry) TextButton(onPressed: _load, child: const Text('Retry')),
      ],
    ),
  );

  BoxDecoration _panel() => BoxDecoration(
    color: HomeStyle.surface,
    border: Border.all(color: HomeStyle.border),
    borderRadius: BorderRadius.circular(12),
  );

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} '
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

List<AdminUser> _sampleUsers() => [
  for (final (id, name, email, role, active) in const [
    ('u1', 'Nimal Perera', 'nimal@std.sab.ac.lk', 'student', true),
    ('u2', 'Ayesha Fernando', 'ayesha@std.sab.ac.lk', 'student', true),
    ('u3', 'Kasun Silva', 'kasun@std.sab.ac.lk', 'student', false),
    ('u4', 'Shan Food Cabin', 'shan@example.com', 'shop_owner', true),
    ('u5', 'Eat Art', 'eatart@example.com', 'shop_owner', true),
    ('u6', 'MealMate Admin', 'admin@example.com', 'admin', true),
  ])
    AdminUser(id: id, name: name, email: email, role: role, isActive: active),
];

List<AdminShop> _sampleShops() => [
  AdminShop(
    id: 's1',
    name: 'Shan Food Cabin',
    location: 'Y junction',
    isOpen: true,
    orderCount: 42,
    ownerName: 'Shan Food Cabin',
  ),
  AdminShop(
    id: 's2',
    name: 'Eat Art',
    location: 'Main canteen',
    isOpen: true,
    orderCount: 18,
    ownerName: 'Eat Art',
  ),
  AdminShop(
    id: 's3',
    name: 'Royal Box',
    location: 'Library road',
    isOpen: false,
    orderCount: 7,
  ),
  AdminShop(
    id: 's4',
    name: 'Juice Corner',
    location: 'Sports ground',
    isOpen: true,
    orderCount: 0,
    ownerName: 'Ruwan Jayasinghe',
    approval: 'pending',
  ),
];

List<AdminOrder> _sampleOrders() {
  final now = DateTime.now();
  return [
    for (final (i, status, total, shop, student) in const [
      (0, 'pending', 860, 'Shan Food Cabin', 'Nimal Perera'),
      (1, 'accepted', 480, 'Eat Art', 'Ayesha Fernando'),
      (2, 'accepted', 1150, 'Shan Food Cabin', 'Ayesha Fernando'),
      (3, 'cancelled', 400, 'Royal Box', 'Nimal Perera'),
    ])
      AdminOrder(
        id: 'a0c1e${i}9f-0000-4000-8000-00000000000$i',
        status: status,
        total: total,
        createdAt: now.subtract(Duration(minutes: 12 + i * 25)),
        shopName: shop,
        studentName: student,
      ),
  ];
}
