part of '../home_screen.dart';

class _CalzWeekStrip extends StatelessWidget {
  const _CalzWeekStrip({
    required this.weekDays,
    required this.selectedDayIndex,
    required this.onSelectDay,
  });

  final List<Map<String, dynamic>> weekDays;
  final int selectedDayIndex;
  final ValueChanged<int> onSelectDay;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 76),
      child: Row(
        children: List.generate(weekDays.length, (index) {
          final item = weekDays[index];
          final isSelected = index == selectedDayIndex;
          final isToday = item['isToday'] == true;

          if (isSelected) {
            return Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isToday
                        ? const Color(0xFFFF6A1B)
                        : const Color(0xFFEBEAE5),
                    width: isToday ? 2.0 : 1.5,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0E000000),
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        item['day'] as String,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isToday
                              ? const Color(0xFFFF6A1B)
                              : const Color(0xFFB0BEC5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        item['num'] as String,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: isToday
                              ? const Color(0xFFFF6A1B)
                              : const Color(0xFF111111),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: isToday
                            ? const Color(0xFFFF6A1B)
                            : const Color(0xFFFFC107),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return Expanded(
            child: GestureDetector(
              onTap: () => onSelectDay(index),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        item['day'] as String,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isToday
                              ? FontWeight.bold
                              : FontWeight.w600,
                          color: isToday
                              ? const Color(0xFFFF6A1B)
                              : const Color(0xFFC4C4C4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        item['num'] as String,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: isToday
                              ? FontWeight.w900
                              : FontWeight.w700,
                          color: isToday
                              ? const Color(0xFFFF6A1B)
                              : const Color(0xFFB0BEC5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (isToday)
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFFFF6A1B),
                          shape: BoxShape.circle,
                        ),
                      )
                    else
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          item['target'] as String,
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFFD0D0D0),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
