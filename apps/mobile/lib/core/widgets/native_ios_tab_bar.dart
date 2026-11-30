import 'package:flutter/services.dart';
import 'package:flutter/cupertino.dart';

@immutable
class NativeTabBarItem {
  const NativeTabBarItem({
    required this.title,
    required this.icon,
    required this.selectedIcon,
  });

  final String title;
  final String icon;
  final String selectedIcon;

  Map<String, String> toMap() => {
    'title': title,
    'icon': icon,
    'selectedIcon': selectedIcon,
  };
}

/// A UIKit UITabBar hosted inside Flutter. Flutter remains responsible for
/// page navigation; UIKit owns the native tab bar presentation and touch input.
class NativeIosTabBar extends StatefulWidget {
  const NativeIosTabBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    required this.isDark,
    required this.tintColor,
  });

  final List<NativeTabBarItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool isDark;
  final Color tintColor;

  @override
  State<NativeIosTabBar> createState() => _NativeIosTabBarState();
}

class _NativeIosTabBarState extends State<NativeIosTabBar> {
  MethodChannel? _channel;

  @override
  void didUpdateWidget(covariant NativeIosTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _channel?.invokeMethod<void>('setSelectedIndex', widget.currentIndex);
    }
  }

  void _onPlatformViewCreated(int viewId) {
    final channel = MethodChannel('com.mahfazti/native_tab_bar/$viewId');
    _channel = channel;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'onTabSelected' && call.arguments is int) {
        widget.onTap(call.arguments as int);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 85,
      child: UiKitView(
        viewType: 'com.mahfazti/native_tab_bar',
        creationParams: {
          'items': widget.items.map((item) => item.toMap()).toList(),
          'selectedIndex': widget.currentIndex,
          'isDark': widget.isDark,
          'tintColor': widget.tintColor.toARGB32(),
        },
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: _onPlatformViewCreated,
      ),
    );
  }
}
