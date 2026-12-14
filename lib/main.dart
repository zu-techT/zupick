import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/theme.dart';
import 'screens/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Z.bg,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const ZupickApp());
}

class ZupickApp extends StatelessWidget {
  const ZupickApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'zupick · Auto Accept',
      debugShowCheckedModeBanner: false,
      theme: Z.theme(),
      home: const SplashScreen(),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        // Keep the layout stable on devices with very large system fonts.
        final scale = media.textScaler.scale(1.0).clamp(0.92, 1.22).toDouble();
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(scale)),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
