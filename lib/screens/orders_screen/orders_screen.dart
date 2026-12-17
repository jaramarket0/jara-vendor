import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:jara_vendor/screens/orders_screen/controller/orders_controller.dart';
import 'package:jara_vendor/screens/orders_screen/models/accepted_order.dart';
import 'package:jara_vendor/screens/orders_screen/widgets/status_chip.dart';
import 'package:jara_vendor/screens/orders_screen/models/models.dart';
import 'package:jara_vendor/screens/orders_screen/models/vendor_order_item.dart';
import '../../widgets/status_bar.dart';

// A getter, not a cached global: always the one shared instance.
OrdersController get controller => OrdersController.to;

/// Standing notice on every history card. Kept as a constant so the wording
/// is changed in one place rather than edited into the widget tree.
const String _qualityNotice =
    'Dear vendor, ensure that the ingredients are of good quality, '
    'otherwise you will be blacklisted.';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  Future<void> _refresh() =>
      Future.wait([controller.fetchOrders(), controller.fetchAcceptedOrders()]);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this)
      ..addListener(_onTabChanged);
    // The dashboard rebuilds this screen each time its tab is opened, so
    // this keeps the lists current; the controller only ever loaded once.
    _refresh();
  }

  /// Active work moves on server-side (accepted elsewhere, timed out,
  /// completed by QA), so re-check it whenever the vendor looks at it.
  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    if (_tabController.index == 0) {
      controller.fetchOrders();
    } else {
      controller.fetchAcceptedOrders();
    }
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_onTabChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: SafeArea(
        child: Column(
            children: [
              const StatusBar(),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Image.asset('assets/logo.png', height: 32),
                    IconButton(
                      icon: SvgPicture.asset('assets/notification.svg'),
                      // const Icon(
                      //   Icons.notifications_outlined,
                      //   color: Colors.grey,
                      //   size: 28,
                      // ),
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
              Container(
                height: 35,
                margin: const EdgeInsets.symmetric(horizontal: 20),
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.all(Radius.circular(10)),
                  color: Color(0xffD9D9D9),
                ),
                child: TabBar(
                  dividerColor: Colors.grey.shade50,
                  indicator: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: const Color(0xffF19A0D),
                  ),
                  controller: _tabController,
                  // Three, not two. "History" used to hold live work and
                  // finished work together, so a job in progress was
                  // indistinguishable from one closed last week.
                  tabs: const [
                    Tab(text: 'Available'),
                    Tab(text: 'Active'),
                    Tab(text: 'Completed'),
                  ],
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.grey,
                  indicatorColor: Colors.white,
                  indicatorSize:
                      TabBarIndicatorSize.tab, // 👈 Ensures full tab width
                  // indicatorPadding: EdgeInsets.symmetric(horizontal: 20),
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    Obx(() {
                      return controller.isLoadingOrders.value &&
                              controller.availableData.isEmpty
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: Colors.amber,
                              ),
                            )
                          : controller.availableData.isEmpty
                          ? _emptyState(
                              'You currently do not have any order yet')
                          : _refreshable(_buildOrdersList());
                    }),
                    Obx(() {
                      return controller.isloadingAccpted.value &&
                              controller.acceptedData.isEmpty
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: Colors.amber,
                              ),
                            )
                          : controller.activeOrders.isEmpty
                          ? _emptyState("You have no orders in progress.")
                          : _refreshable(_buildAcceptedList(
                              controller.activeOrders, 'active_list'));
                    }),
                    Obx(() {
                      return controller.isloadingAccpted.value &&
                              controller.acceptedData.isEmpty
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: Colors.amber,
                              ),
                            )
                          : controller.completedOrders.isEmpty
                          ? _emptyState('Nothing completed yet.')
                          : _refreshable(_buildAcceptedList(
                              controller.completedOrders, 'completed_list'));
                    }),
                  ],
                ),
              ),
            ],
          ),
      ),
    );
  }

  /// Pull-to-refresh for one tab. Empty states have to scroll too, or there
  /// is nothing to pull on.
  Widget _refreshable(Widget child) =>
      RefreshIndicator(color: Colors.amber, onRefresh: _refresh, child: child);

  Widget _emptyState(String text) => _refreshable(
        ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 120),
            Center(child: Text(text)),
            const SizedBox(height: 12),
            Center(
              child: TextButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Refresh'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xffF19A0D),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _buildOrdersList() {
    return ListView.builder(
      key: const ValueKey('orders_list'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: controller.availableData.length,
      itemBuilder: (context, index) {
        Data dataAvaialable = controller.availableData[index];
        return _buildOrderCardAvailable(false, dataAvaialable);
      },
    );
  }

  /// "Accepted 17 Dec, 6:05 PM" under a card's top row; nothing if unknown.
  Widget _orderTimeLine(String label, DateTime? when, {Widget? trailing}) {
    if (when == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          Icon(Icons.access_time_rounded, size: 13, color: Colors.grey.shade600),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              '$label ${formatOrderTime(when)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing],
        ],
      ),
    );
  }

  /// Accepted work, newest first, under a heading per day (Today,
  /// Yesterday, then dates) so a long Completed list can be scanned by when.
  Widget _buildAcceptedList(List<AcceptedData> orders, String key) {
    DateTime? when(AcceptedData o) =>
        o.vendorAt ?? parseServerTime(o.orderDate);
    final sorted = [...orders]..sort((a, b) {
        final ta = when(a), tb = when(b);
        if (ta == null && tb == null) return 0;
        if (ta == null) return 1;
        if (tb == null) return -1;
        return tb.compareTo(ta);
      });

    // Flatten into headings and cards for one lazy list.
    final rows = <Object>[];
    String? lastDay;
    for (final o in sorted) {
      final t = when(o);
      final day = t == null ? 'Earlier' : orderDayLabel(t);
      if (day != lastDay) {
        rows.add(day);
        lastDay = day;
      }
      rows.add(o);
    }

    return ListView.builder(
      key: ValueKey(key),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final row = rows[index];
        if (row is String) {
          return Padding(
            padding: EdgeInsets.only(bottom: 10, top: index == 0 ? 0 : 6),
            child: Text(
              row,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade700,
              ),
            ),
          );
        }
        return _buildOrderCardHistory(true, row as AcceptedData);
      },
    );
  }

  /// The buyer's own note / voice note for the whole order.
  Widget _buildCustomerMessage(String? remarks, String? audioUrl) {
    final hasText = remarks != null && remarks.trim().isNotEmpty;
    final hasAudio = audioUrl != null && audioUrl.trim().isNotEmpty;
    if (!hasText && !hasAudio) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E7),
        border: Border.all(color: const Color(0xFFFFE0A3)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.sticky_note_2_outlined,
                  size: 15, color: Color(0xFFB07400)),
              SizedBox(width: 6),
              Text('Note from customer',
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB07400))),
            ],
          ),
          if (hasText) ...[
            const SizedBox(height: 5),
            Text(remarks.trim(),
                style: const TextStyle(
                    fontSize: 12.5, height: 1.35, color: Color(0xFF5C4300))),
          ],
          if (hasAudio) ...[
            const SizedBox(height: 6),
            _VoiceNotePlayer(url: audioUrl),
          ],
        ],
      ),
    );
  }

  Widget _buildOrderCardAvailable(bool isCompleted, Data dataAvaialable) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13), // Changed from withOpacity(0.05)
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Container(
                  width: 35,
                  height: 35,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.person,
                    color: Colors.grey.shade500,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                // These rows size to their data, so anything variable-length
                // has to be able to shrink or a long value overflows the card.
                Expanded(
                  child: Text(
                    dataAvaialable.displayCustomer,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Mont',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // The ID is long too (ORD-XXXXXXXXXXXX); let it give way.
                Flexible(
                  child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Order ID:',
                      style: TextStyle(
                        fontSize: 10,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w500,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                      dataAvaialable.displayOrderId,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w500,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    ),
                  ],
                  ),
                ),
              ],
            ),
          ),

          _orderTimeLine('Ordered', parseServerTime(dataAvaialable.orderDate)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              // crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Line total, not the unit price -- a food item can be
                    // e.g. 3 cups at N1,000, and the shopper needs the N3,000.
                    Text(
                      '₦${_lineTotal(dataAvaialable)}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w800,
                        color: Color(0xffFA254C),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _qtyBreakdown(dataAvaialable),
                      style: const TextStyle(
                        fontSize: 11,
                        fontFamily: 'Inter',
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      spacing: 3,
                      children: [
                        Text(
                          dataAvaialable.displayName.length > 7
                              ? "${dataAvaialable.displayName.substring(0, 6)}..."
                              : dataAvaialable.displayName,
                          style: const TextStyle(
                            fontSize: 12,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w800,
                            //fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Flexible(
                          child: Text(
                            dataAvaialable.unit ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontFamily: 'Inter',
                              //sfontWeight: FontWeight.w800,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      spacing: 3,
                      children: [
                        SvgPicture.asset('assets/location.svg'),
                        Text(
                          'Drop-off',
                          style: TextStyle(
                            fontSize: 9,
                            fontFamily: 'Mont',
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      dropOffLabel(dataAvaialable.marketName),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 57,
                  height: 29,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pushNamed(
                        context,
                        '/job-completed',
                        arguments: dataAvaialable,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      backgroundColor: const Color(0xffE83C00),
                    ),
                    child: const Text(
                      'view',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 10,
                        fontWeight: FontWeight.w400,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          _buildCustomerMessage(
              dataAvaialable.orderRemarks, dataAvaialable.orderAudio),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildOrderCardHistory(bool isCompleted, AcceptedData dataHistory) {
    // Data dataHistory;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13), // Changed from withOpacity(0.05)
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Container(
                  width: 35,
                  height: 35,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.person,
                    color: Colors.grey.shade500,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                // These rows size to their data, so anything variable-length
                // has to be able to shrink or a long value overflows the card.
                Expanded(
                  child: Text(
                    dataHistory.displayCustomer,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Mont',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // The ID is long too (ORD-XXXXXXXXXXXX); let it give way.
                Flexible(
                  child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Order ID:',
                      style: TextStyle(
                        fontSize: 10,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w500,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                      dataHistory.displayOrderId,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w500,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    ),
                  ],
                  ),
                ),
              ],
            ),
          ),

          _orderTimeLine(
            'Accepted',
            dataHistory.vendorAt ?? parseServerTime(dataHistory.orderDate),
            // Only work still being fulfilled has a clock running.
            trailing: OrdersController.isFinished(dataHistory.status)
                ? null
                : _DeliveryCountdown(due: deliveryDueAt(dataHistory)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              // crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '₦${dataHistory.price}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w800,
                        color: Color(0xffFA254C),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      spacing: 3,
                      children: [
                        Text(
                          dataHistory.displayName.length > 7
                              ? "${dataHistory.displayName.substring(0, 6)}..."
                              : dataHistory.displayName,
                          style: const TextStyle(
                            fontSize: 12,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w800,
                            //fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Flexible(
                          child: Text(
                            dataHistory.unit ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontFamily: 'Inter',
                              //sfontWeight: FontWeight.w800,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      spacing: 3,
                      children: [
                        SvgPicture.asset('assets/location.svg'),
                        Text(
                          'Drop-off',
                          style: TextStyle(
                            fontSize: 9,
                            fontFamily: 'Mont',
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      dropOffLabel(dataHistory.marketName),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 5,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 5,
                    children: [
                      Text('Message'),
                      Text(
                        _qualityNotice,
                        style: TextStyle(
                          fontSize: 10,
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w500,
                          color: Color(0xFFC62828),
                        ),
                      ),
                    ],
                  ),
                ),

                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Order Cost'),
                    Text(
                      "₦${dataHistory.price ?? '0.00'}",
                      style: const TextStyle(
                        fontSize: 20,
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 4),
                    StatusChip(dataHistory.status),
                    // Only unfinished work gets a way back in. The job
                    // screen is where a vendor accepts, shops and closes
                    // an order; without this the only route to it was the
                    // one-time push after accepting, so closing the app
                    // stranded the job.
                    if (!OrdersController.isFinished(dataHistory.status)) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 29,
                        child: ElevatedButton(
                          onPressed: () => Navigator.pushNamed(
                            context,
                            '/job-completed',
                            arguments: dataHistory,
                          ),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            backgroundColor: const Color(0xffE83C00),
                            // The app theme's minimumSize is infinitely wide
                            // (full-width buttons). Here the button has no
                            // width limit, so that crashed every Active card.
                            minimumSize: const Size(0, 29),
                          ),
                          child: const Text(
                            'Continue',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Money formatting shared by the order cards.
String _money(num v) => v
    .toStringAsFixed(2)
    .replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');

/// What the shopper actually has to buy: quantity x unit price. The backend
/// sends `amount` as the line total, but fall back to qty x price if it's
/// missing so the card never shows a bare unit price.
String _lineTotal(dynamic item) {
  final amount = double.tryParse('${item.amount ?? ''}') ?? 0;
  if (amount > 0) return _money(amount);
  final unit = double.tryParse('${item.price ?? ''}') ?? 0;
  final qty = (item.quantity ?? 1) as int;
  return _money(unit * qty);
}

/// e.g. "3 cup x N1,000.00"
String _qtyBreakdown(dynamic item) {
  final unit = double.tryParse('${item.price ?? ''}') ?? 0;
  final qty = (item.quantity ?? 1) as int;
  final unitLabel = (item.unit ?? '').toString().trim();
  final measure = unitLabel.isEmpty ? '$qty' : '$qty $unitLabel';
  return '$measure × ₦${_money(unit)}';
}

/// Small play/pause control for the buyer's recorded note.
class _VoiceNotePlayer extends StatefulWidget {
  final String url;
  const _VoiceNotePlayer({required this.url});

  @override
  State<_VoiceNotePlayer> createState() => _VoiceNotePlayerState();
}

class _VoiceNotePlayerState extends State<_VoiceNotePlayer> {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playing = false);
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    try {
      if (_playing) {
        await _player.pause();
        if (mounted) setState(() => _playing = false);
      } else {
        await _player.play(UrlSource(widget.url));
        if (mounted) setState(() => _playing = true);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not play the voice note.')),
        );
        setState(() => _playing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: _toggle,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFB07400),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_playing ? Icons.pause : Icons.play_arrow,
                size: 15, color: Colors.white),
            const SizedBox(width: 5),
            Text(_playing ? 'Playing…' : 'Play voice note',
                style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white)),
          ],
        ),
      ),
    );
  }
}


/// Live "16:42 left" badge for an order still being fulfilled. Ticks once a
/// second from the delivery deadline, so every Active card shows the time
/// actually remaining without opening the job.
class _DeliveryCountdown extends StatefulWidget {
  final DateTime? due;
  const _DeliveryCountdown({required this.due});

  @override
  State<_DeliveryCountdown> createState() => _DeliveryCountdownState();
}

class _DeliveryCountdownState extends State<_DeliveryCountdown> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final due = widget.due;
    if (due == null) return const SizedBox.shrink();
    final left = due.difference(DateTime.now());
    final over = left.inSeconds <= 0;
    final colour = over
        ? const Color(0xFFC62828)
        : left.inMinutes < 5
            ? const Color(0xFFB07400)
            : const Color(0xFF1B7F3B);
    final mm = left.inMinutes.toString().padLeft(2, '0');
    final ss = (left.inSeconds % 60).toString().padLeft(2, '0');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: colour.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colour.withValues(alpha: .35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_outlined, size: 12, color: colour),
          const SizedBox(width: 3),
          Text(
            over ? 'Time up' : '$mm:$ss left',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: colour,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
