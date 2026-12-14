import 'package:flutter/material.dart';

/// A status, coloured by what it means.
///
/// Every status previously rendered as the same uncoloured text beside one
/// of only two icons, so "pending", "received" and "completed" were
/// indistinguishable at a glance -- which on a list of jobs is the one
/// thing a vendor needs to see.
///
/// Colours group by meaning rather than giving each status its own hue:
/// waiting is amber, in-progress is blue, done is green, and anything that
/// ended badly is red. A status we do not recognise falls back to grey and
/// is shown verbatim, rather than silently reading as "done".
class StatusChip extends StatelessWidget {
  final String? status;
  const StatusChip(this.status, {super.key});

  static const _amber = Color(0xFFB07400);
  static const _blue = Color(0xFF1565C0);
  static const _green = Color(0xFF1B7F3B);
  static const _red = Color(0xFFC62828);
  static const _grey = Color(0xFF6B6B6B);

  static ({Color colour, IconData icon, String label}) styleFor(String? raw) {
    switch ((raw ?? '').toLowerCase().trim()) {
      case 'pending':
        return (colour: _amber, icon: Icons.schedule_rounded, label: 'Pending');
      case 'accepted':
        return (colour: _blue, icon: Icons.assignment_turned_in_outlined,
                label: 'Accepted');
      case 'processing':
      case 'shopping':
        return (colour: _blue, icon: Icons.autorenew_rounded,
                label: 'Processing');
      case 'delivered':
        return (colour: _green, icon: Icons.local_shipping_outlined,
                label: 'Delivered');
      case 'received':
        return (colour: _green, icon: Icons.inventory_2_outlined,
                label: 'Received');
      case 'completed':
        return (colour: _green, icon: Icons.check_circle_outline,
                label: 'Completed');
      case 'rejected':
        return (colour: _red, icon: Icons.cancel_outlined, label: 'Rejected');
      case 'cancelled':
        return (colour: _red, icon: Icons.block_outlined, label: 'Cancelled');
      case '':
        return (colour: _grey, icon: Icons.help_outline, label: 'Unknown');
      default:
        return (colour: _grey, icon: Icons.help_outline, label: raw!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = styleFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: s.colour.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: s.colour.withValues(alpha: .35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(s.icon, size: 13, color: s.colour),
          const SizedBox(width: 4),
          Text(
            s.label,
            style: TextStyle(
              fontSize: 11,
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w600,
              color: s.colour,
            ),
          ),
        ],
      ),
    );
  }
}
