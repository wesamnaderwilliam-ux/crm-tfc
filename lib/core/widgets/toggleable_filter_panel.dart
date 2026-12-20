import 'package:flutter/material.dart';

class ToggleableFilterPanel extends StatefulWidget {
  final String title;
  final Widget filterContent;
  final VoidCallback? onApplyFilter;
  final VoidCallback? onResetFilter;
  final int activeFilterCount;

  const ToggleableFilterPanel({
    super.key,
    this.title = "خيارات التصفية والبحث 🔍",
    required this.filterContent,
    this.onApplyFilter,
    this.onResetFilter,
    this.activeFilterCount = 0,
  });

  @override
  State<ToggleableFilterPanel> createState() => _ToggleableFilterPanelState();
}

class _ToggleableFilterPanelState extends State<ToggleableFilterPanel> {
  bool _isExpanded = false;

  void _togglePanel() {
    setState(() {
      _isExpanded = !_isExpanded;
    });
  }

  void _handleApply() {
    if (widget.onApplyFilter != null) {
      widget.onApplyFilter!();
    }
    setState(() {
      _isExpanded = false; // Auto hide after filtering
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _isExpanded
              ? const Color(0xFF14B8A6).withValues(alpha: 0.55)
              : Colors.white.withValues(alpha: 0.10),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header Trigger Button (Comfortable 44px touch target)
          InkWell(
            onTap: _togglePanel,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Row(
                textDirection: TextDirection.rtl,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF14B8A6).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.tune_rounded,
                      color: Color(0xFF14B8A6),
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    widget.title,
                    style: const TextStyle(
                      color: Color(0xFFF1F5F9),
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (widget.activeFilterCount > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF14B8A6),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        "${widget.activeFilterCount} نشط",
                        style: const TextStyle(
                          color: Color(0xFF042F2E),
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  AnimatedRotation(
                    turns: _isExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: Colors.white70,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Collapsible Panel
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Divider(color: Colors.white12, height: 14),
                  widget.filterContent,
                  const SizedBox(height: 10),
                  Row(
                    textDirection: TextDirection.rtl,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _handleApply,
                        icon: const Icon(Icons.check_circle_rounded, size: 16, color: Color(0xFF042F2E)),
                        label: const Text(
                          "تطبيق التصفية",
                          style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF042F2E), fontSize: 13),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF14B8A6),
                          foregroundColor: const Color(0xFF042F2E),
                          elevation: 0,
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (widget.onResetFilter != null)
                        TextButton.icon(
                          onPressed: widget.onResetFilter,
                          icon: const Icon(Icons.refresh_rounded, size: 14, color: Colors.white70),
                          label: const Text("إعادة ضبط", style: TextStyle(color: Colors.white70, fontSize: 12)),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            crossFadeState: _isExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 200),
          ),
        ],
      ),
    );
  }
}
