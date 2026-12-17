import 'package:audioplayers/audioplayers.dart';
import 'package:circular_countdown_timer/circular_countdown_timer.dart';
import 'package:circular_countdown_timer/countdown_text_format.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:jara_vendor/screens/orders_screen/models/vendor_order_item.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:jara_vendor/screens/job_completed/controller/job_completed_controller.dart';
import 'package:jara_vendor/screens/orders_screen/models/models.dart';
import 'package:jara_vendor/screens/success_screen/success_screen.dart';
import 'package:jara_vendor/utils/storage.dart';
import 'package:jara_vendor/widgets/custom_paint.dart';
import '../../widgets/status_bar.dart';

JobCompletedController controller = Get.put(JobCompletedController());

class JobCompletedScreen extends StatefulWidget {
  const JobCompletedScreen({super.key});

  @override
  State<JobCompletedScreen> createState() => _JobCompletedScreenState();
}

class _JobCompletedScreenState extends State<JobCompletedScreen> {
  final AudioPlayer _tickPlayer = AudioPlayer();
  int? _lastTickSecond;

  @override
  void dispose() {
    _tickPlayer.dispose();
    super.dispose();
  }

  int _parseTimeToSeconds(String time) {
    if (time.contains(":")) {
      // Format is likely MM:SS or HH:MM:SS
      final parts = time.split(":").map((e) => int.tryParse(e) ?? 0).toList();
      if (parts.length == 2) {
        return parts[0] * 60 + parts[1]; // MM:SS
      } else if (parts.length == 3) {
        return parts[0] * 3600 + parts[1] * 60 + parts[2]; // HH:MM:SS
      }
    } else {
      // Assume it's just seconds
      return int.tryParse(time) ?? 0;
    }
    return 0;
  }

  Color _fillColor = Colors.green;
  bool _timerPrepared = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_timerPrepared) return;
    _timerPrepared = true;
    final item = ModalRoute.of(context)?.settings.arguments;
    if (item is! VendorOrderItem) return;
    // A job the vendor already accepted resumes its countdown where it
    // really is; anything else starts from a full, idle timer.
    final inProgress = item.isAccepted.value && !item.isCompleted.value;
    if (controller.prepareTimer(item) && inProgress) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) controller.countDownController.start();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // super.build(context); // Don't forget this!
    final data = ModalRoute.of(context)!.settings.arguments;
    // VendorOrderItem, not Data: an ACCEPTED order arrives here as
    // AcceptedData when a vendor reopens a job they are part-way
    // through. Casting to Data threw, which is why there was no route
    // back into a running order at all.
    final myData = data as VendorOrderItem;
    // The customer's own note. Most orders have none, and a heading over
    // placeholder prose reads as a real instruction from the customer -- the
    // one thing a vendor must not be given wrongly.
    // Older customer apps sent "This is a sample order" when the customer
    // wrote nothing; that's not a real instruction, so treat it as empty.
    final rawRemarks = (myData.orderRemarks ?? '').trim();
    final remarks =
        rawRemarks.toLowerCase() == 'this is a sample order' ? '' : rawRemarks;
    final double size = MediaQuery.of(context).size.width * 0.5;

    return Scaffold(
      backgroundColor: const Color(0xffF4F4F4),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const StatusBar(),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                        },
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      const Text(
                        'Job Details',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            //   const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                width: double.infinity,
                height: 600,
                decoration: const BoxDecoration(
                  //color: Coors,
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                  color: Colors.white,
                ),
                // Adding the image thumbnail pushes total content past the
                // fixed 600px height on smaller screens -- scroll instead of
                // overflowing.
                child: SingleChildScrollView(
                  child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: (myData.imageUrl != null && myData.imageUrl!.isNotEmpty)
                            ? Image.network(
                                myData.imageUrl!,
                                width: double.infinity,
                                height: 160,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    _imagePlaceholder(),
                              )
                            : _imagePlaceholder(),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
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
                          const SizedBox(width: 8),
                          // Name and the long ORD-... reference share the
                          // width and truncate rather than overflow.
                          Expanded(
                            child: Text(
                              myData.displayCustomer,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Order ID: ${myData.displayOrderId}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _OrderTimes(
                      ordered: parseServerTime(myData.orderDate),
                      accepted: myData.vendorAt,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Row(
                        spacing: 20,
                        children: [
                          Expanded(
                            child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '₦${myData.price}',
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
                                  Flexible(
                                    child: Text(
                                      myData.displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontFamily: 'Inter',
                                        fontWeight: FontWeight.w800,
                                        //fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    myData.unit ?? '',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontFamily: 'Inter',
                                      //sfontWeight: FontWeight.w800,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            ),
                          ),
                          // const SizedBox(width: 8),
                          // const Spacer(),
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
                                dropOffLabel(myData.marketName),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontFamily: 'Mont',
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Row(
                        spacing: 10,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Message',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    remarks.isNotEmpty
                                        ? remarks
                                        : 'No special instructions from the '
                                            'customer. Shop the items as listed.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: remarks.isNotEmpty
                                          ? Colors.grey.shade600
                                          : Colors.grey.shade400,
                                      fontStyle: remarks.isNotEmpty
                                          ? FontStyle.normal
                                          : FontStyle.italic,
                                      height: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          //Spacer(),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Order Cost',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '₦${myData.price ?? '0.00'}',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 32),
                    // Padding(
                    //   padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    //   child: Column(
                    //     children: [
                    //       _buildCompletedStep('Shopping'),
                    //       _buildCompletedStep('Start delivery'),
                    //       _buildCompletedStep('Delivered'),
                    //     ],
                    //   ),
                    // ),
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        // Dotted circle behind (manually drawn with CustomPaint)
                        CustomPaint(
                          size: Size(size, size),
                          painter: DottedCirclePainter(
                            dotCount: 60,
                            color: Colors.grey[300]!,
                            strokeWidth: 4,
                          ),
                        ),

                        // Countdown Timer (fills up as it moves)
                        Obx(
                          () => CircularCountDownTimer(
                            // New key when the window changes, so the timer
                            // re-reads where it should start from.
                            key: ValueKey(
                              '${controller.remainingSeconds.value}'
                              '-${controller.elapsedSeconds.value}',
                            ),
                            duration: controller.remainingSeconds.value,
                            initialDuration: controller.elapsedSeconds.value,
                            controller: controller.countDownController,
                            width: size,
                            height: size,
                            ringColor: Colors.transparent,
                            fillColor: _fillColor,
                            backgroundColor: Colors.white,
                            strokeWidth: 3,
                            strokeCap: StrokeCap.round,
                            textStyle: TextStyle(
                              fontSize: 33.0,
                              color: _fillColor,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                            textFormat: CountdownTextFormat.HH_MM_SS,
                            isReverse: true,
                            isReverseAnimation: false,
                            isTimerTextShown: true,
                            autoStart: false,
                            onStart: () {
                              debugPrint('Countdown Started');
                              myData.isStarted.value = true;
                              myData.isCompleted.value = false;
                            },
                            onComplete: () {
                              debugPrint('Countdown Ended');
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                setState(() {
                                  myData.isStarted.value = false;
                                  myData.isCompleted.value = true;
                                });
                              });
                            },
                            onChange: (String timeStamp) {
                              if (!myData.isStarted.value) return;
                              int totalSecondsLeft = _parseTimeToSeconds(
                                timeStamp,
                              );
                              // onChange fires on every animation frame
                              // (~60/sec), not once per second -- without this
                              // guard the tick sound is re-triggered dozens of
                              // times a second, which is what caused the
                              // overlapping/inconsistent beeping and the UI
                              // jank that looked like a hang.
                              if (_lastTickSecond == totalSecondsLeft) return;
                              _lastTickSecond = totalSecondsLeft;
                              _tickPlayer.play(
                                AssetSource('timer_tick.wav'),
                                volume: 0.6,
                              );
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                setState(() {
                                  if (totalSecondsLeft <= 50 &&
                                      _fillColor != Colors.red) {
                                    _fillColor = Colors.red;
                                  } else if (totalSecondsLeft <= 80 &&
                                      totalSecondsLeft > 50 &&
                                      _fillColor != Colors.amber) {
                                    _fillColor = Colors.amber;
                                  } else if (myData.isCompleted.value &&
                                      _fillColor != Colors.grey.shade500) {
                                    _fillColor = Colors.grey.shade500;
                                  }
                                });
                              });
                              debugPrint('Countdown Changed $totalSecondsLeft');
                            },
                            timeFormatterFunction:
                                (defaultFormatterFunction, duration) {
                                  return myData.isRejected.value
                                      ? 'Rejected'
                                      : duration.inSeconds == 0
                                      ? 'Cancelled'
                                      : Function.apply(
                                          defaultFormatterFunction,
                                          [duration],
                                        );
                                },
                          ),
                        ),
                      ],
                    ),

                    //
                    //
                    // const Spacer(),
                    const SizedBox(height: 20),
                    Row(
                      spacing: 10,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 90,
                          child: Obx(() {
                            final accepted = myData.isAccepted.value ||
                                myData.isStarted.value;
                            return myData.isRejected.value
                                ? const SizedBox.shrink()
                                : ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      backgroundColor:
                                          const Color(0xffE83C00),
                                    ),
                                    onPressed: accepted
                                        ? () async {
                                            // Same button that said Accept a
                                            // moment ago -- a second tap must
                                            // not hand the order over.
                                            final sure = await showDialog<bool>(
                                              context: context,
                                              builder: (dialogContext) =>
                                                  AlertDialog(
                                                backgroundColor: Colors.white,
                                                title: const Text(
                                                  'Mark as delivered?',
                                                ),
                                                content: const Text(
                                                  'Only do this once you have '
                                                  'dropped the items off at '
                                                  'the store.',
                                                ),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () =>
                                                        Navigator.of(
                                                          dialogContext,
                                                        ).pop(false),
                                                    child: const Text(
                                                      'Cancel',
                                                      style: TextStyle(
                                                        color: Colors.black,
                                                      ),
                                                    ),
                                                  ),
                                                  TextButton(
                                                    onPressed: () =>
                                                        Navigator.of(
                                                          dialogContext,
                                                        ).pop(true),
                                                    child: const Text(
                                                      'Delivered',
                                                      style: TextStyle(
                                                        color: Colors.green,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                            if (sure != true || !mounted) {
                                              return;
                                            }
                                            final delivered = await controller
                                                .deliverOrder(
                                                  (myData.itemId ?? 0)
                                                      .toString(),
                                                );
                                            if (!delivered || !mounted) return;
                                            controller.countDownController
                                                .pause();
                                            Navigator.of(
                                              context,
                                            ).pushReplacement(
                                              CupertinoPageRoute(
                                                builder: (context) =>
                                                    SuccessScreen(
                                                      dataHistory: myData,
                                                    ),
                                              ),
                                            );
                                          }
                                        : () {
                                            showDialog(
                                              context: context,
                                              builder: (BuildContext context) {
                                                return AlertDialog(
                                                  backgroundColor: Colors.white,
                                                  title: const Text(
                                                    'Accept Order',
                                                  ),
                                                  content: const Text(
                                                    'Are you sure you want to accept this order?',
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () =>
                                                          Navigator.of(
                                                            context,
                                                          ).pop(),
                                                      child: const Text(
                                                        'Cancel',
                                                        style: TextStyle(
                                                          color: Colors.black,
                                                        ),
                                                      ),
                                                    ),
                                                    TextButton(
                                                      onPressed: () async {
                                                        var vendorId =
                                                            await dataBase
                                                                .getUserId();
                                                        if (!mounted) return;
                                                        controller.acceptOrder(
                                                          (myData.itemId ?? 0)
                                                              .toString(),
                                                          int.tryParse(vendorId) ?? 0,
                                                          myData,
                                                        );
                                                        Navigator.of(
                                                          context,
                                                        ).pop();
                                                      },
                                                      child: const Text(
                                                        'Accept',
                                                        style: TextStyle(
                                                          color: Colors.green,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                );
                                              },
                                            );
                                          },
                                    child: Text(
                                      accepted ? 'Deliver' : 'Accept',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontFamily: 'Mont',
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  );
                          }),
                        ),
                        if (!myData.isAccepted.value)
                          SizedBox(
                            width: 90,
                            child: Obx(() {
                              return myData.isRejected.value
                                  ? const SizedBox.shrink()
                                  : ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                        backgroundColor:
                                            myData.isCompleted.value
                                            ? Colors.grey
                                            : const Color(0xffE83C00),
                                      ),
                                      onPressed: () {
                                        showDialog(
                                          context: context,
                                          builder: (BuildContext context) {
                                            return AlertDialog(
                                              backgroundColor: Colors.white,
                                              title: const Text('Reject Order'),
                                              content: const Text(
                                                'Are you sure you want to reject this order?',
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () => Navigator.of(
                                                    context,
                                                  ).pop(),
                                                  child: const Text(
                                                    'Cancel',
                                                    style: TextStyle(
                                                      color: Colors.black,
                                                    ),
                                                  ),
                                                ),
                                                TextButton(
                                                  onPressed: () async {
                                                    // Add your reject logic here
                                                    var vendorId =
                                                        await dataBase
                                                            .getUserId();
                                                    if (!mounted)
                                                      return; // Ensure widget is still in the tree
                                                    controller.rejectOrder(
                                                      (myData.itemId ?? 0)
                                                          .toString(),
                                                      int.tryParse(vendorId) ?? 0,
                                                      myData,
                                                    );

                                                    setState(() {});
                                                    Navigator.of(context).pop();
                                                  },
                                                  child: const Text(
                                                    'Reject',
                                                    style: TextStyle(
                                                      color: Colors.red,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            );
                                          },
                                        );
                                      },
                                      child: const Text(
                                        'Reject',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontFamily: 'Mont',
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    );
                            }),
                          ),
                      ],
                    ),
                  ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      width: double.infinity,
      height: 160,
      color: Colors.grey.shade200,
      child: Icon(Icons.image_outlined, color: Colors.grey.shade400, size: 40),
    );
  }

  Widget _buildCompletedStep(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFFF9800),
            ),
            child: const Icon(Icons.check, color: Colors.white, size: 16),
          ),
          const SizedBox(width: 16),
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}


/// When the order was placed and, once taken, when this vendor accepted it.
class _OrderTimes extends StatelessWidget {
  final DateTime? ordered;
  final DateTime? accepted;
  const _OrderTimes({required this.ordered, required this.accepted});

  Widget _line(String label, DateTime t) => Row(
        children: [
          Icon(Icons.access_time_rounded, size: 14, color: Colors.grey.shade600),
          const SizedBox(width: 6),
          Text(
            '$label: ',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
          Flexible(
            child: Text(
              formatOrderDayTime(t),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF424242),
              ),
            ),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    if (ordered == null && accepted == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (ordered != null) _line('Ordered', ordered!),
          if (ordered != null && accepted != null) const SizedBox(height: 4),
          if (accepted != null) _line('Accepted', accepted!),
        ],
      ),
    );
  }
}
